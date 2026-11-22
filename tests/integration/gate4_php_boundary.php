<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/AuditContextSigner.php';
require __DIR__ . '/../../src/Security/AuditedTransaction.php';

use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;

// Disposable database exposed to localhost only; synthetic test credentials.
$db = new PDO('pgsql:host=127.0.0.1;port=55439;dbname=aegismaint_gate', 'postgres', 'synthetic_audit_test_only', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$db->exec("INSERT INTO audit_signing_keys (key_name, secret) VALUES ('test-gateway', convert_to('synthetic-only-32-byte-key-for-gate4', 'UTF8'))");
$transaction = new AuditedTransaction($db, new AuditContextSigner('synthetic-only-32-byte-key-for-gate4', 'test-gateway'));
$tenant = $transaction->execute('verified-gateway-actor', 1, 'gate4-request', static function (PDO $pdo): int {
    return (int) $pdo->query("INSERT INTO tenants (code, name) VALUES ('gateway-tenant', 'Gateway Tenant') RETURNING id")->fetchColumn();
});
if ($tenant !== 1 || (int) $db->query("SELECT count(*) FROM audit_events WHERE actor_ref='verified-gateway-actor'")->fetchColumn() !== 1) {
    throw new RuntimeException('Signed transaction audit mismatch');
}
echo "PASS PHP transaction signed and audited by PostgreSQL\n";
try {
    $transaction->execute('verified-gateway-actor', 1, 'gate4-rollback', static function (PDO $pdo): void {
        $pdo->exec("UPDATE tenants SET name='Rolled Back' WHERE code='gateway-tenant'");
        throw new RuntimeException('Synthetic business failure');
    });
    throw new RuntimeException('Expected exception missing');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Synthetic business failure') {
        throw $e;
    }
}
if ((int) $db->query("SELECT count(*) FROM tenants WHERE code='gateway-tenant' AND name='Rolled Back'")->fetchColumn() !== 0) {
    throw new RuntimeException('Rollback failed');
}
echo "PASS PHP exception rolls back business and audit events\n";
try {
    $transaction->execute('verified-gateway-actor', 2, 'wrong-tenant', static function (PDO $pdo): void {
        $pdo->exec("UPDATE tenants SET name='Wrong Scope' WHERE code='gateway-tenant'");
    });
    throw new RuntimeException('Wrong tenant scope accepted');
} catch (PDOException) {
    echo "PASS signed tenant scope mismatch rejected\n";
}
