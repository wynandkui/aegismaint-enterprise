<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/AuditContextSigner.php';
require __DIR__ . '/../../src/Security/AuditedTransaction.php';
use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;
$password = getenv('AEGISMAINT_A11_ADMIN_PASSWORD');
$secret = getenv('AEGISMAINT_A11_SIGNING_SECRET');
if (!$password || !$secret) {
    fwrite(STDERR, "Missing synthetic credentials\n");
    exit(2);
}
try {
    $db = new PDO('pgsql:host=127.0.0.1;dbname=aegismaint_a11', 'aegismaint_a11_admin_test', $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
    $tx = new AuditedTransaction($db, new AuditContextSigner($secret, 'a11-php-test'));
    $sql = 'SELECT public.fn_a11_admin_set_property_assignment(?,?,?,?)';
    $run = static function (PDO $pdo, int $tenant, int $property, int $employee, bool $enabled) use ($sql): int {
        $stmt = $pdo->prepare($sql);
        $stmt->execute([$tenant,$property,$employee,$enabled ? 'true' : 'false']);
        return (int)$stmt->fetchColumn();
    };
    $passes = 0;
    $id = $tx->execute('employee:2', 1, 'a11-admin-grant', fn(PDO $pdo)=>$run($pdo, 1, 1, 3, true));
    if ($id < 1) {
        throw new RuntimeException('Grant returned no ID');
    }
    echo "PASS: Tenant administrator granted property access (assignment $id)\n";
    $passes++;
    $revoked = $tx->execute('employee:2', 1, 'a11-admin-revoke', fn(PDO $pdo)=>$run($pdo, 1, 1, 3, false));
    if ($revoked !== $id) {
        throw new RuntimeException('Revoke assignment mismatch');
    }
    echo "PASS: Tenant administrator revoked property access\n";
    $passes++;
    foreach (
        [
        ['Manager cannot administer','employee:1',1,1,3,true],
        ['Signed tenant mismatch','employee:2',2,1,3,true],
        ['Cross-tenant property denied','employee:2',1,999,3,true],
        ['Self-assignment denied','employee:2',1,1,2,true],
        ] as [$label,$actor,$tenant,$property,$employee,$enabled]
    ) {
        try {
            $tx->execute($actor, $tenant, 'a11-admin-negative-' . ($passes + 1), fn(PDO $pdo)=>$run($pdo, $tenant, $property, $employee, $enabled));
            throw new RuntimeException("FAIL: $label accepted");
        } catch (PDOException $e) {
            echo "PASS: $label [{$e->getCode()}]\n";
            $passes++;
        }
    }
    if ($passes !== 6) {
        throw new RuntimeException("Unexpected count $passes");
    }
    echo "RESULT: 6/6 PASS\n";
} catch (Throwable $e) {
    fwrite(STDERR, 'FAIL: ' . $e->getMessage() . "\n");
    exit(1);
}
