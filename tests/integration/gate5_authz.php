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

$dsn = 'pgsql:host=127.0.0.1;port=55440;dbname=aegismaint_gate';
$options = [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION];
$owner = new PDO($dsn, 'postgres', 'synthetic_audit_test_only', $options);
$owner->exec("INSERT INTO audit_signing_keys (key_name, secret) VALUES ('gate5', convert_to('gate5-disposable-synthetic-32-byte-secret', 'UTF8'))");
$bootstrap = new AuditedTransaction($owner, new AuditContextSigner('gate5-disposable-synthetic-32-byte-secret', 'gate5'));
$bootstrap->execute('system:synthetic-fixture', 1, 'bootstrap', static function (PDO $db): void {
    $db->exec("INSERT INTO tenants (code, name) VALUES ('gate5', 'Gate 5 Test Tenant')");
});
$hash = password_hash('synthetic-test-password', PASSWORD_DEFAULT);
$stmt = $owner->prepare('INSERT INTO employee_accounts (login_name, password_hash) VALUES (:login, :hash) RETURNING id');
$stmt->execute(['login' => 'gate5.employee', 'hash' => $hash]);
$employeeId = (int) $stmt->fetchColumn();
$owner->exec("INSERT INTO employee_tenant_memberships (employee_id, tenant_id, role_name) VALUES ($employeeId, 1, 'supervisor')");
$owner->exec("CREATE ROLE aegismaint_gate5_runtime LOGIN PASSWORD 'synthetic_runtime_only' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS");
$owner->exec('GRANT CONNECT ON DATABASE aegismaint_gate TO aegismaint_gate5_runtime');
$owner->exec('GRANT USAGE ON SCHEMA public TO aegismaint_gate5_runtime');
$owner->exec('GRANT SELECT ON employee_accounts, employee_tenant_memberships TO aegismaint_gate5_runtime');
$owner->exec('GRANT SELECT, INSERT, UPDATE ON work_orders, properties, tenants TO aegismaint_gate5_runtime');
$owner->exec('GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO aegismaint_gate5_runtime');
$runtime = new PDO($dsn, 'aegismaint_gate5_runtime', 'synthetic_runtime_only', $options);
$authenticator = new EmployeeAuthenticator($runtime);
try {
    $authenticator->authenticate('gate5.employee', 'wrong-password');
    throw new RuntimeException('Wrong password accepted');
} catch (RuntimeException $error) {
    if ($error->getMessage() !== 'Invalid credentials') {
        throw $error;
    }
}
echo "PASS wrong password rejected\n";
$identity = $authenticator->authenticate('gate5.employee', 'synthetic-test-password');
$authorizer = new TenantAuthorizer($runtime);
foreach ([[2, 'work_order.create'], [1, 'work_order.create']] as [$tenantId, $permission]) {
    try {
        $authorizer->requirePermission($identity, $tenantId, $permission);
        if ($tenantId === 1) {
            continue;
        }
        throw new RuntimeException('Cross-tenant permission accepted');
    } catch (RuntimeException $error) {
        if ($tenantId === 1 || $error->getMessage() !== 'Permission denied') {
            throw $error;
        }
    }
}
echo "PASS unauthorized tenant rejected; authorized supervisor role resolved\n";
$authorized = new AuthorizedAuditedTransaction($authorizer, new AuditedTransaction($runtime, new AuditContextSigner('gate5-disposable-synthetic-32-byte-secret', 'gate5')));
$authorized->execute($identity, 1, 'work_order.create', 'gate5-authorized', static function (PDO $db): void {
    $db->exec("INSERT INTO properties (tenant_id, code, name) VALUES (1, 'main', 'Main')");
});
if ((int) $owner->query("SELECT count(*) FROM audit_events WHERE actor_ref='employee:$employeeId' AND entity_table='properties'")->fetchColumn() !== 1) {
    throw new RuntimeException('Audited employee attribution missing');
}
echo "PASS authenticated authorized employee write audited under restricted DB role\n";
try {
    $authorized->execute($identity, 2, 'work_order.create', 'gate5-forged-tenant', static function (PDO $db): void {
        $db->exec("INSERT INTO properties (tenant_id, code, name) VALUES (1, 'bad', 'Bad')");
    });
    throw new RuntimeException('Unauthorized operation succeeded');
} catch (RuntimeException $error) {
    if ($error->getMessage() !== 'Permission denied') {
        throw $error;
    }
}
echo "PASS unauthorized operation blocked before transaction\n";
try {
    $runtime->exec('UPDATE audit_events SET actor_ref = \'forged\'');
    throw new RuntimeException('Audit mutation succeeded');
} catch (PDOException) {
    echo "PASS restricted runtime cannot modify audit events\n";
}
