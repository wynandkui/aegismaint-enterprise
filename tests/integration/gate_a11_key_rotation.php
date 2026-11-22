<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/AuditContextSigner.php';
require __DIR__ . '/../../src/Security/AuditedTransaction.php';
use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;
$old = getenv('AEGISMAINT_A11_SIGNING_SECRET');
$new = getenv('AEGISMAINT_A11_ROTATED_SECRET');
$password = getenv('AEGISMAINT_A11_DB_PASSWORD');
if (!$old || !$new || !$password || strlen($new) < 32) {
    fwrite(STDERR, "Missing synthetic credentials\n");
    exit(2);
}
try {
    $db = new PDO('pgsql:host=127.0.0.1;dbname=aegismaint_a11', 'aegismaint_a11_test', $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
    $oldTx = new AuditedTransaction($db, new AuditContextSigner($old, 'a11-php-test'));
    $newTx = new AuditedTransaction($db, new AuditContextSigner($new, 'a11-rotation-test'));
    $run = static function (AuditedTransaction $tx, string $request): void {
        $tx->execute('employee:1', 1, $request, static function (PDO $pdo): void {
             $pdo->query("SELECT set_config('aegismaint.transfer_employee_id','1',true)");
             $pdo->query("SELECT set_config('aegismaint.transfer_reason','A11 signing key rotation test',true)");
             $pdo->exec('UPDATE assets SET location_id=CASE WHEN location_id=1 THEN 2 ELSE 1 END WHERE id=1 AND tenant_id=1 AND property_id=1');
        });
    };
    if (($argv[1] ?? '') === 'overlap') {
        $run($oldTx, 'a11-key-old-overlap');
        echo "PASS: Old active signing key accepted during overlap\n";
        $run($newTx, 'a11-key-new-overlap');
        echo "PASS: Rotated active signing key accepted during overlap\n";
        exit(0);
    }
    if (($argv[1] ?? '') !== 'revoked') {
        throw new RuntimeException('Phase required');
    }
    try {
        $run($oldTx, 'a11-key-old-revoked');
        throw new RuntimeException('Revoked old key was accepted');
    } catch (PDOException $e) {
        if ($e->getCode() !== '42501') {
            throw $e;
        }echo "PASS: Revoked old signing key denied [42501]\n";
    }
    $run($newTx, 'a11-key-new-after-revoke');
    echo "PASS: Rotated signing key remains valid after old key revoked\n";
    echo "RESULT: 2/2 POST-REVOCATION PASS\n";
} catch (Throwable $e) {
    fwrite(STDERR, "FAIL: " . $e->getMessage() . "\n");
    exit(1);
}
