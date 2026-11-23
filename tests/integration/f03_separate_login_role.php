<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/TrustedSessionIssuer.php';
require_once __DIR__ . '/../../src/Security/LoginThrottle.php';
require_once __DIR__ . '/../../src/Security/AuthSecurityEvents.php';
require_once __DIR__ . '/../../src/Security/IssuerAuthenticationService.php';

use AegisMaint\Security\IssuerAuthenticationService;

$dbName = getenv('PGDATABASE');
if ($dbName !== 'aegismaint_all_migrations_ci') {
    throw new RuntimeException('Disposable CI database required');
}
$host = getenv('PGHOST') ?: '127.0.0.1';
$port = getenv('PGPORT') ?: '5432';
$dsn = "pgsql:host=$host;port=$port;dbname=$dbName";
$admin = new PDO($dsn, getenv('PGUSER') ?: 'postgres', getenv('PGPASSWORD') ?: '', [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
]);
$login = 'f03.separate-role@example.invalid';
$password = 'synthetic-password-for-ci-only';
$admin->beginTransaction();
try {
    $admin->exec("SET LOCAL session_replication_role = 'replica'");
    $stmt = $admin->prepare(
        'INSERT INTO employee_accounts (login_name, password_hash) VALUES (:login, :hash) RETURNING id'
    );
    $stmt->execute(['login' => $login, 'hash' => password_hash($password, PASSWORD_DEFAULT)]);
    $employee = (int) $stmt->fetchColumn();
    $admin->exec("SET LOCAL session_replication_role = 'origin'");
    $admin->commit();
} catch (Throwable $error) {
    $admin->rollBack();
    throw $error;
}
try {
    $issuer = new PDO($dsn, 'aegismaint_issuer_ci_login', 'f03_ci_isolated_password_only', [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    ]);
    $service = new IssuerAuthenticationService($issuer);
    for ($attempt = 0; $attempt < 5; $attempt++) {
        try {
            $service->login($login, 'incorrect-password');
            throw new LogicException('Incorrect password accepted');
        } catch (RuntimeException $error) {
            if ($error->getMessage() !== 'Invalid credentials') {
                throw $error;
            }
        }
    }
    try {
        $service->login($login, $password);
        throw new LogicException('Throttled account was allowed to log in');
    } catch (RuntimeException $error) {
        if ($error->getMessage() !== 'Login temporarily unavailable') {
            throw $error;
        }
    }
    $check = $admin->prepare('SELECT count(*) FROM auth_security_events WHERE login_key = :key');
    $check->execute(['key' => hash('sha256', $login)]);
    if ((int) $check->fetchColumn() !== 6) {
        throw new LogicException('Expected five failures and one blocked event');
    }
    // Reset only synthetic CI throttle state using the admin fixture connection.
    $admin->prepare('DELETE FROM login_throttles WHERE login_key = :key')
        ->execute(['key' => hash('sha256', $login)]);
    $tokens = $service->login($login, $password);
    if (preg_match('/^[a-f0-9]{64}$/D', $tokens['token']) !== 1) {
        throw new LogicException('Issuer token invalid');
    }
    $check = $admin->prepare('SELECT count(*) FROM employee_sessions WHERE employee_id = :employee');
    $check->execute(['employee' => $employee]);
    if ((int) $check->fetchColumn() !== 1) {
        throw new LogicException('Issuer did not persist one session');
    }
    // Issuer credentials must not be able to create or update employee accounts.
    try {
        $issuer->exec("UPDATE employee_accounts SET enabled = false WHERE false");
        throw new LogicException('Issuer could modify employee account');
    } catch (PDOException $error) {
        if ($error->getCode() !== '42501') {
            throw $error;
        }
    }
    echo "PASS: distinct PostgreSQL LOGIN role issued one session; throttled five failures; wrote security events; denied account UPDATE\n";
} finally {
    $admin->prepare('DELETE FROM employee_sessions WHERE employee_id = :id')->execute(['id' => $employee]);
    $admin->prepare('DELETE FROM auth_security_events WHERE employee_id = :id OR login_key = :key')
        ->execute(['id' => $employee, 'key' => hash('sha256', $login)]);
    $admin->prepare('DELETE FROM login_throttles WHERE login_key = :key')
        ->execute(['key' => hash('sha256', $login)]);
    $admin->beginTransaction();
    $admin->exec("SET LOCAL session_replication_role = 'replica'");
    $admin->prepare('DELETE FROM employee_accounts WHERE id = :id')->execute(['id' => $employee]);
    $admin->commit();
}
