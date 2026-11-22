<?php

declare(strict_types=1);

foreach (['AuditContextSigner', 'AuditedTransaction', 'VerifiedIdentity', 'EmployeeAuthenticator', 'EmployeeSessionManager'] as $class) {
    require __DIR__ . '/../../src/Security/' . $class . '.php';
}

use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;
use AegisMaint\Security\EmployeeAuthenticator;
use AegisMaint\Security\EmployeeSessionManager;

$db = new PDO('pgsql:host=127.0.0.1;port=55448;dbname=aegismaint_gate', 'postgres', 'synthetic_audit_test_only', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$secret = 'synthetic-gate10-signing-secret-32bytes';
$db->prepare("INSERT INTO audit_signing_keys (key_name, secret) VALUES ('gate10', convert_to(:secret, 'UTF8'))")->execute(['secret' => $secret]);
$tx = new AuditedTransaction($db, new AuditContextSigner($secret, 'gate10'));
$tx->execute('system:fixture', 1, 'gate10-setup', static function (PDO $db): void {
    $db->exec("INSERT INTO tenants (code,name) VALUES ('gate10','Gate 10')");
    $stmt = $db->prepare('INSERT INTO employee_accounts (login_name,password_hash) VALUES (:login,:hash)');
    $stmt->execute(['login' => 'gate10.employee', 'hash' => password_hash('synthetic-password', PASSWORD_DEFAULT)]);
    $db->exec("INSERT INTO employee_tenant_memberships (employee_id,tenant_id,role_name) VALUES (1,1,'supervisor')");
});
$identity = (new EmployeeAuthenticator($db))->authenticate('gate10.employee', 'synthetic-password');
$sessions = new EmployeeSessionManager($db, 1800, 900);
$original = $sessions->create($identity);
if ($sessions->verify($original['token'], $original['csrf'])->employeeId !== 1) {
    throw new RuntimeException('Initial session failed');
}
$rotated = $sessions->rotate($original['token'], $original['csrf']);
try {
    $sessions->verify($original['token']);
    throw new RuntimeException('Old token accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
$sessions->verify($rotated['token'], $rotated['csrf']);
echo "PASS atomic rotation rejects old bearer token\n";
try {
    $sessions->rotate($original['token'], $original['csrf']);
    throw new RuntimeException('Replay succeeded');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
echo "PASS rotation replay denied\n";
$db->exec("UPDATE employee_sessions SET last_seen_at=clock_timestamp()-interval '16 minutes'");
try {
    $sessions->verify($rotated['token']);
    throw new RuntimeException('Idle session accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
echo "PASS idle timeout enforced\n";
$active = $sessions->create($identity);
$tx->execute('system:fixture', 1, 'gate10-revoke', static function (PDO $db): void {
    $db->exec("UPDATE employee_tenant_memberships SET role_name='manager' WHERE employee_id=1 AND tenant_id=1");
});
try {
    $sessions->verify($active['token']);
    throw new RuntimeException('Revoked privilege session accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
echo "PASS membership privilege change invalidates sessions\n";
$active = $sessions->create($identity);
$tx->execute('system:fixture', 1, 'gate10-membership-insert', static function (PDO $db): void {
    $db->exec("INSERT INTO employee_tenant_memberships (employee_id,tenant_id,role_name) VALUES (1,1,'viewer') ON CONFLICT (employee_id,tenant_id) DO UPDATE SET role_name='viewer'");
});
try {
    $sessions->verify($active['token']);
    throw new RuntimeException('Membership edit session accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
echo "PASS membership grant/edit invalidates sessions\n";
$active = $sessions->create($identity);
$tx->execute('system:fixture', 1, 'gate10-password', static function (PDO $db): void {
    $stmt = $db->prepare('UPDATE employee_accounts SET password_hash=:hash WHERE id=1');
    $stmt->execute(['hash' => password_hash('synthetic-new-password', PASSWORD_DEFAULT)]);
});
try {
    $sessions->verify($active['token']);
    throw new RuntimeException('Password-changed session accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
echo "PASS password change invalidates sessions\n";
$active = $sessions->create($identity);
$sessions->revoke($active['token']);
try {
    $sessions->rotate($active['token'], $active['csrf']);
    throw new RuntimeException('Revoked session rotated');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
echo "PASS revoked session cannot rotate\n";
