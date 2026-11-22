<?php

declare(strict_types=1);

foreach (['AuditContextSigner', 'AuditedTransaction', 'VerifiedIdentity', 'EmployeeAuthenticator', 'EmployeeSessionManager', 'LoginThrottle', 'EmployeeLoginService'] as $class) {
    require __DIR__ . '/../../src/Security/' . $class . '.php';
}

use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;
use AegisMaint\Security\EmployeeAuthenticator;
use AegisMaint\Security\EmployeeSessionManager;
use AegisMaint\Security\LoginThrottle;
use AegisMaint\Security\EmployeeLoginService;

$db = new PDO('pgsql:host=127.0.0.1;port=55442;dbname=aegismaint_gate', 'postgres', 'synthetic_audit_test_only', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$secret = 'synthetic-gate7-signing-secret-32-bytes-minimum';
$db->prepare("INSERT INTO audit_signing_keys (key_name, secret) VALUES ('gate7', convert_to(:secret, 'UTF8'))")
    ->execute(['secret' => $secret]);
$bootstrap = new AuditedTransaction($db, new AuditContextSigner($secret, 'gate7'));
$bootstrap->execute('system:fixture', 1, 'gate7-setup', static function (PDO $db): void {
    $db->exec("INSERT INTO tenants (code, name) VALUES ('gate7', 'Gate 7')");
    $hash = $db->quote(password_hash('synthetic-test-password', PASSWORD_DEFAULT));
    $db->exec("INSERT INTO employee_accounts (login_name, password_hash) VALUES ('gate7.employee', $hash)");
});
$sessionManager = new EmployeeSessionManager($db, 1800);
$service = new EmployeeLoginService(new EmployeeAuthenticator($db), new LoginThrottle($db), $sessionManager);
for ($i = 0; $i < 5; $i++) {
    try {
        $service->login('gate7.employee', 'incorrect');
        throw new RuntimeException('Wrong password accepted');
    } catch (RuntimeException $e) {
        if ($e->getMessage() !== 'Invalid credentials') {
            throw $e;
        }
    }
}
try {
    $service->login('gate7.employee', 'synthetic-test-password');
    throw new RuntimeException('Throttle bypassed');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Login temporarily unavailable') {
        throw $e;
    }
}
echo "PASS five failed logins enforce throttle even for correct password\n";
$db->exec('DELETE FROM login_throttles');
$session = $service->login('gate7.employee', 'synthetic-test-password');
if (strlen($session['token']) !== 64 || strlen($session['csrf']) !== 64) {
    throw new RuntimeException('Session token length invalid');
}
if ($sessionManager->verify($session['token'], $session['csrf'])->employeeId !== 1) {
    throw new RuntimeException('Session identity mismatch');
}
if ((int) $db->query("SELECT count(*) FROM employee_sessions WHERE token_hash='" . $session['token'] . "'")->fetchColumn() !== 0) {
    throw new RuntimeException('Raw bearer token stored in DB');
}
echo "PASS valid login, hashed bearer storage and session verification\n";
try {
    $sessionManager->verify($session['token'], str_repeat('0', 64));
    throw new RuntimeException('CSRF mismatch accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid CSRF token') {
        throw $e;
    }
}
echo "PASS invalid CSRF token rejected\n";
$db->exec("UPDATE employee_sessions SET expires_at = clock_timestamp() - interval '1 second'");
try {
    $sessionManager->verify($session['token']);
    throw new RuntimeException('Expired session accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
echo "PASS expired session rejected\n";
$session = $service->login('gate7.employee', 'synthetic-test-password');
$sessionManager->revoke($session['token']);
try {
    $sessionManager->verify($session['token']);
    throw new RuntimeException('Revoked session accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
echo "PASS revoked session rejected\n";
