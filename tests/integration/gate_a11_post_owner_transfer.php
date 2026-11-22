<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/AuditContextSigner.php';
require __DIR__ . '/../../src/Security/AuditedTransaction.php';
use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;
$password = getenv('AEGISMAINT_A11_DB_PASSWORD');
$secret = getenv('AEGISMAINT_A11_SIGNING_SECRET');
if (!$password || !$secret) {
    fwrite(STDERR, "FAIL: Synthetic test credentials missing\n");
    exit(2);
}
try {
    $db = new PDO('pgsql:host=127.0.0.1;port=5432;dbname=aegismaint_a11', 'aegismaint_a11_test', $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
    $tx = new AuditedTransaction($db, new AuditContextSigner($secret, 'a11-php-test'));
    $location = (int)$db->query('SELECT location_id FROM assets WHERE id=1')->fetchColumn();
    if ($location !== 1) {
        throw new RuntimeException('Fixture asset 1 is not at location 1');
    }
    $result = $tx->execute('employee:1', 1, 'a11-post-owner-real-transfer', static function (PDO $pdo): int {
        $pdo->query("SELECT set_config('aegismaint.transfer_employee_id','1',true)");
        $pdo->query("SELECT set_config('aegismaint.transfer_reason','A11 post-owner positive transfer',true)");
        $q = $pdo->prepare('UPDATE assets SET location_id=2 WHERE id=1 AND tenant_id=1 AND property_id=1 AND location_id=1');
        $q->execute();
        return $q->rowCount();
    });
    if ($result !== 1) {
        throw new RuntimeException('Expected one changed row');
    }
    $new = (int)$db->query('SELECT location_id FROM assets WHERE id=1')->fetchColumn();
    if ($new !== 2) {
        throw new RuntimeException('Location not updated');
    }
    echo "PASS: Post-owner restricted signed transfer 1 -> 2\n";
    echo "PASS: Asset 1 location verified at 2\n";
} catch (Throwable $e) {
    fwrite(STDERR, "FAIL: " . $e->getMessage() . "\n");
    exit(1);
}
