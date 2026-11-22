<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/AuditContextSigner.php';
require __DIR__ . '/../../src/Security/AuditedTransaction.php';
use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;

$password = getenv('AEGISMAINT_A11_DB_PASSWORD');
$signingSecret = getenv('AEGISMAINT_A11_SIGNING_SECRET');
if (!$password || !$signingSecret) {
    fwrite(STDERR, "A11 synthetic credentials must be supplied via environment variables.\n");
    exit(2);
}
$db = new PDO('pgsql:host=127.0.0.1;port=5432;dbname=aegismaint_a11', 'aegismaint_a11_test', $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$tx = new AuditedTransaction($db, new AuditContextSigner($signingSecret, 'a11-php-test'));
$passed = 0;
function deny(string $label, callable $fn): void
{
    global $passed;
    try {
        $fn();
    } catch (PDOException $e) {
        echo "PASS: $label denied [{$e->getCode()}]\n";
        $passed++;
        return;
    }
    throw new RuntimeException("FAIL: $label unexpectedly succeeded");
}
function location(PDO $db): int
{
    return (int)$db->query('SELECT location_id FROM assets WHERE id=1')->fetchColumn();
}
function move(PDO $db): void
{
    $db->query("SELECT set_config('aegismaint.transfer_employee_id','1',true)");
    $db->query("SELECT set_config('aegismaint.transfer_reason','A11 scope test',true)");
    $db->exec('UPDATE assets SET location_id=2 WHERE id=1');
}
try {
    $before = location($db);
    if ($before !== 1) {
        throw new RuntimeException("Unexpected asset baseline: $before");
    }
    deny('Audit UPDATE', fn()=> $db->exec("UPDATE audit_events SET request_id='tampered' WHERE id=1"));
    deny('Audit DELETE', fn()=> $db->exec('DELETE FROM audit_events WHERE id=1'));
    deny('Audit INSERT', fn()=> $db->exec("INSERT INTO audit_events(entity_table,entity_id,operation,actor_ref,request_id) VALUES ('assets','1','UPDATE','fake','fake')"));
    deny('Signing key SELECT', fn()=> $db->query('SELECT secret FROM audit_signing_keys LIMIT 1')->fetchColumn());
    deny('Role creation', fn()=> $db->exec('CREATE ROLE a11_forbidden_role NOLOGIN'));
    deny('Property assignment UPDATE', fn()=> $db->exec('UPDATE employee_property_assignments SET enabled=false WHERE employee_id=1'));
    deny('Tenant scope mismatch', fn()=> $tx->execute('employee:1', 2, 'a11-cross-tenant-denial', fn(PDO $pdo)=>move($pdo)));
    deny('Forged signature', fn()=> $tx->execute('employee:1', 1, 'a11-signature-denial', function (PDO $pdo): void {
        $pdo->query("SELECT set_config('aegismaint.signature',repeat('0',64),true)");
        move($pdo);
    }));
    if (location($db) !== $before) {
        throw new RuntimeException('FAIL: Asset changed after denied operations');
    }
    echo "PASS: Asset unchanged after all denials\n";
    $passed++;
    if ($passed !== 9) {
        throw new RuntimeException("Expected 9 passes, got $passed");
    }
    echo "RESULT: 9/9 PASS\n";
} catch (Throwable $e) {
    fwrite(STDERR, "FAIL: " . $e->getMessage() . "\n");
    exit(1);
}
