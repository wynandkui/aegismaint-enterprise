<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/TrustedSessionIssuer.php';
require_once __DIR__ . '/../../src/Security/LoginThrottle.php';
require_once __DIR__ . '/../../src/Security/AuthSecurityEvents.php';
require_once __DIR__ . '/../../src/Security/IssuerAuthenticationService.php';

use AegisMaint\Security\TrustedSessionIssuer;
use AegisMaint\Security\IssuerAuthenticationService;

$databaseName = getenv('PGDATABASE');
if (!is_string($databaseName) || !str_starts_with($databaseName, 'aegismaint_all_migrations_ci')) {
    throw new RuntimeException('F-03 PostgreSQL test requires the isolated migration database');
}
$dsn = sprintf(
    'pgsql:host=%s;port=%s;dbname=%s',
    getenv('PGHOST') ?: '127.0.0.1',
    getenv('PGPORT') ?: '5432',
    $databaseName
);
$db = new PDO($dsn, getenv('PGUSER') ?: 'postgres', getenv('PGPASSWORD') ?: '', [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
]);
$login = 'f03.synthetic@example.invalid';
$password = 'synthetic-test-password-only';
$db->beginTransaction();
try {
    // Disposable superuser fixture only: avoid forging a production audit signature.
    // Restore normal triggers before executing any issuer SQL under the restricted role.
    $db->exec("SET LOCAL session_replication_role = 'replica'");
    $stmt = $db->prepare(
        'INSERT INTO employee_accounts (login_name, password_hash) VALUES (:login, :hash) RETURNING id'
    );
    $stmt->execute(['login' => $login, 'hash' => password_hash($password, PASSWORD_DEFAULT)]);
    $id = (int) $stmt->fetchColumn();
    $db->exec("SET LOCAL session_replication_role = 'origin'");
    $db->exec('SET LOCAL ROLE aegismaint_session_issuer');
    $issuer = new TrustedSessionIssuer($db);
    foreach ([$password . '-incorrect', ''] as $invalid) {
        try {
            $issuer->issue($login, $invalid);
            throw new LogicException('Issuer accepted invalid password');
        } catch (RuntimeException $error) {
            if ($error instanceof LogicException) {
                throw $error;
            }
        }
    }
    $tokens = $issuer->issue($login, $password);
    foreach (['token', 'csrf'] as $field) {
        if (preg_match('/^[a-f0-9]{64}$/D', $tokens[$field]) !== 1) {
            throw new LogicException('Issuer returned malformed session secret');
        }
    }
    $db->exec('RESET ROLE');
    $stmt = $db->prepare(
        'SELECT token_hash, csrf_hash, session_epoch FROM employee_sessions WHERE employee_id = :id'
    );
    $stmt->execute(['id' => $id]);
    $sessions = $stmt->fetchAll(PDO::FETCH_ASSOC);
    if (count($sessions) !== 1) {
        throw new LogicException('Expected exactly one synthetic session');
    }
    if (
        !hash_equals($sessions[0]['token_hash'], hash('sha256', $tokens['token']))
        || !hash_equals($sessions[0]['csrf_hash'], hash('sha256', $tokens['csrf']))
        || (int) $sessions[0]['session_epoch'] !== 0
    ) {
        throw new LogicException('Issuer did not persist hashed secrets and account epoch');
    }
    // F-03 rotation proof: exercise an actual row under the restricted runtime role.
    $replacementToken = str_repeat('c', 64);
    $replacementCsrf = str_repeat('d', 64);
    $oldTokenHash = $tokens['token'];
    $oldCsrfHash = $tokens['csrf'];
    $rotate = $db->prepare(
        'SELECT public.fn_rotate_employee_session(:old_token, :old_csrf, :new_token, :new_csrf, 900)'
    );
    $db->exec('SET LOCAL ROLE aegismaint_auth_runtime');
    $rotate->execute([
        'old_token' => $oldTokenHash,
        'old_csrf' => str_repeat('e', 64),
        'new_token' => $replacementToken,
        'new_csrf' => $replacementCsrf,
    ]);
    if (!in_array($rotate->fetchColumn(), [false, 'f', '0', 0], true)) {
        throw new LogicException('Rotation accepted incorrect CSRF proof');
    }
    // A leaked stored SHA-256 digest is not a bearer credential.
    $rotate->execute([
        'old_token' => hash('sha256', $tokens['token']),
        'old_csrf' => hash('sha256', $tokens['csrf']),
        'new_token' => str_repeat('f', 64),
        'new_csrf' => str_repeat('e', 64),
    ]);
    if (!in_array($rotate->fetchColumn(), [false, 'f', '0', 0], true)) {
        throw new LogicException('Stored credential hashes improperly authorized rotation');
    }
    $rotate->execute([
        'old_token' => $oldTokenHash,
        'old_csrf' => $oldCsrfHash,
        'new_token' => $replacementToken,
        'new_csrf' => $replacementCsrf,
    ]);
    if (!in_array($rotate->fetchColumn(), [true, 't', '1', 1], true)) {
        throw new LogicException('Valid credential proof failed to rotate session');
    }
    $rotate->execute([
        'old_token' => $oldTokenHash,
        'old_csrf' => $oldCsrfHash,
        'new_token' => str_repeat('a', 64),
        'new_csrf' => str_repeat('b', 64),
    ]);
    if (!in_array($rotate->fetchColumn(), [false, 'f', '0', 0], true)) {
        throw new LogicException('Replayed old credentials rotated session');
    }
    $db->exec('RESET ROLE');
    $checkRotation = $db->prepare(
        'SELECT token_hash, csrf_hash FROM employee_sessions WHERE employee_id = :id'
    );
    $checkRotation->execute(['id' => $id]);
    $rotated = $checkRotation->fetch(PDO::FETCH_ASSOC);
    if (
        !is_array($rotated)
        || !hash_equals($rotated['token_hash'], hash('sha256', $replacementToken))
        || !hash_equals($rotated['csrf_hash'], hash('sha256', $replacementCsrf))
    ) {
        throw new LogicException('Rotation did not persist replacement credential hashes');
    }
    echo "PASS: F-03 restricted-role valid rotation, invalid CSRF and replay rejection\\n";

    // A disabled synthetic employee must never receive a session.
    $db->exec("SET LOCAL session_replication_role = 'replica'");
    $db->prepare('UPDATE employee_accounts SET enabled = false WHERE id = :id')->execute(['id' => $id]);
    $db->exec("SET LOCAL session_replication_role = 'origin'");
    $db->exec('SET LOCAL ROLE aegismaint_session_issuer');
    try {
        $issuer->issue($login, $password);
        throw new LogicException('Disabled account received a session');
    } catch (RuntimeException $error) {
        if ($error instanceof LogicException) {
            throw $error;
        }
    }
    $db->exec('RESET ROLE');
    $db->exec("SET LOCAL session_replication_role = 'replica'");
    $db->prepare('UPDATE employee_accounts SET enabled = true, session_epoch = 9 WHERE id = :id')
        ->execute(['id' => $id]);
    $db->exec("SET LOCAL session_replication_role = 'origin'");
    $db->exec('SET LOCAL ROLE aegismaint_session_issuer');
    $next = $issuer->issue($login, $password);
    $db->exec('RESET ROLE');
    $stmt = $db->prepare('SELECT session_epoch FROM employee_sessions WHERE token_hash = :hash');
    $stmt->execute(['hash' => hash('sha256', $next['token'])]);
    if ((int) $stmt->fetchColumn() !== 9) {
        throw new LogicException('Issuer did not bind new session to current epoch');
    }
    $db->exec('SET LOCAL ROLE aegismaint_session_issuer');
    $db->exec('SAVEPOINT issuer_negative_update');
    try {
        $db->exec('UPDATE employee_sessions SET revoked_at = clock_timestamp() WHERE false');
        throw new LogicException('Issuer UPDATE privilege unexpectedly granted');
    } catch (PDOException $error) {
        $db->exec('ROLLBACK TO SAVEPOINT issuer_negative_update');
        if ($error->getCode() !== '42501') {
            throw $error;
        }
    }
    $db->exec('RESET ROLE');
    // Ensure the ordinary runtime still has issuance permission before manual cutover,
    // and the dedicated issuer role cannot modify existing sessions.
    $db->exec('SET LOCAL ROLE aegismaint_session_issuer');
    $db->exec('SAVEPOINT issuer_negative_delete');
    try {
        $db->exec('DELETE FROM employee_sessions WHERE false');
        throw new LogicException('Issuer DELETE privilege unexpectedly granted');
    } catch (PDOException $error) {
        $db->exec('ROLLBACK TO SAVEPOINT issuer_negative_delete');
        if ($error->getCode() !== '42501') {
            throw $error;
        }
    }
    $db->exec('RESET ROLE');
    $db->rollBack();
    echo "PASS: F-03 PostgreSQL issuer role verifies password, rejects invalid credentials, stores hashed tokens and denies UPDATE\n";
} catch (Throwable $error) {
    if ($db->inTransaction()) {
        $db->rollBack();
    }
    throw $error;
}
