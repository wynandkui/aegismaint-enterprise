<?php

declare(strict_types=1);

foreach (['AuditContextSigner', 'AuditedTransaction', 'VerifiedIdentity', 'EmployeeAuthenticator', 'TenantAuthorizer', 'AuthorizedAuditedTransaction'] as $class) {
    require __DIR__ . '/../../src/Security/' . $class . '.php';
}

use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;
use AegisMaint\Security\AuthorizedAuditedTransaction;
use AegisMaint\Security\EmployeeAuthenticator;
use AegisMaint\Security\TenantAuthorizer;

$dsn = 'pgsql:host=127.0.0.1;port=55441;dbname=aegismaint_gate';
$owner = new PDO($dsn, 'postgres', 'synthetic_audit_test_only', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$secret = 'synthetic-gate6-signing-key-32-bytes-minimum';
$owner->prepare('INSERT INTO audit_signing_keys (key_name, secret) VALUES (:key, convert_to(:secret, \'UTF8\'))')
    ->execute(['key' => 'gate6', 'secret' => $secret]);
$bootstrap = new AuditedTransaction($owner, new AuditContextSigner($secret, 'gate6'));
$bootstrap->execute('system:fixture', 1, 'gate6-setup', static function (PDO $db): void {
    $db->exec("INSERT INTO tenants (code, name) VALUES ('gate6', 'Gate 6')");
    $hash = $db->quote(password_hash('synthetic-password', PASSWORD_DEFAULT));
    $db->exec("INSERT INTO employee_accounts (login_name, password_hash) VALUES ('gate6.employee', $hash)");
    $db->exec("INSERT INTO employee_tenant_memberships (employee_id, tenant_id, role_name) VALUES (1, 1, 'supervisor')");
});
$events = $owner->query("SELECT entity_table, coalesce(before_data::text, '') || coalesce(after_data::text, '') AS payload FROM audit_events WHERE entity_table IN ('employee_accounts','employee_tenant_memberships')")->fetchAll(PDO::FETCH_ASSOC);
if (count($events) !== 2) {
    throw new RuntimeException('Expected two identity audit events');
}
foreach ($events as $event) {
    if (str_contains($event['payload'], 'password_hash') || str_contains($event['payload'], '$2y$')) {
        throw new RuntimeException('Password hash leaked into audit');
    }
}
echo "PASS identity and membership changes audited without password hashes\n";
try {
    $owner->exec("UPDATE employee_tenant_memberships SET role_name='tenant_admin' WHERE employee_id=1");
    throw new RuntimeException('Unsigned role escalation succeeded');
} catch (PDOException) {
    echo "PASS unsigned role escalation rejected\n";
}
$owner->exec("CREATE ROLE aegismaint_gate6_runtime LOGIN PASSWORD 'synthetic-runtime-gate6' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS");
$owner->exec('GRANT CONNECT ON DATABASE aegismaint_gate TO aegismaint_gate6_runtime');
$owner->exec('GRANT USAGE ON SCHEMA public TO aegismaint_gate6_runtime');
$owner->exec('GRANT SELECT ON employee_accounts, employee_tenant_memberships TO aegismaint_gate6_runtime');
$owner->exec('GRANT SELECT, INSERT, UPDATE ON tenants, properties TO aegismaint_gate6_runtime');
$owner->exec('GRANT EXECUTE ON FUNCTION fn_get_locked_membership_role(bigint, bigint) TO aegismaint_gate6_runtime');
$owner->exec('GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO aegismaint_gate6_runtime');
$runtime = new PDO($dsn, 'aegismaint_gate6_runtime', 'synthetic-runtime-gate6', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$identity = (new EmployeeAuthenticator($runtime))->authenticate('gate6.employee', 'synthetic-password');
$authorized = new AuthorizedAuditedTransaction(new TenantAuthorizer($runtime), new AuditedTransaction($runtime, new AuditContextSigner($secret, 'gate6')));
$authorized->execute($identity, 1, 'work_order.create', 'gate6-work', static function (PDO $db): void {
    $db->exec("INSERT INTO properties (tenant_id, code, name) VALUES (1, 'gate6', 'Gate 6 Property')");
});
if ((int) $owner->query("SELECT count(*) FROM audit_events WHERE entity_table='properties' AND actor_ref='employee:1'")->fetchColumn() !== 1) {
    throw new RuntimeException('Authenticated employee audit attribution missing');
}
echo "PASS transaction-scoped locked membership authorization and employee audit\n";
try {
    $runtime->exec("UPDATE employee_tenant_memberships SET role_name='tenant_admin' WHERE employee_id=1");
    throw new RuntimeException('Runtime role escalation succeeded');
} catch (PDOException) {
    echo "PASS runtime role escalation denied\n";
}
