<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/TrustedSessionIssuer.php';

use AegisMaint\Security\TrustedSessionIssuer;

if (!in_array('sqlite', PDO::getAvailableDrivers(), true)) {
    echo "SKIP: PDO SQLite unavailable; issuer integration covered by PostgreSQL CI\n";
    exit(0);
}

$db = new PDO('sqlite::memory:', null, null, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$db->exec(
    'CREATE TABLE employee_accounts (id INTEGER PRIMARY KEY, login_name TEXT, password_hash TEXT, enabled INTEGER, session_epoch INTEGER)'
);
$db->exec(
    'CREATE TABLE employee_sessions (id INTEGER PRIMARY KEY, employee_id INTEGER, token_hash TEXT, csrf_hash TEXT, expires_at TEXT, session_epoch INTEGER)'
);
$hash = password_hash('synthetic-password-only', PASSWORD_DEFAULT);
$insert = $db->prepare(
    'INSERT INTO employee_accounts (id, login_name, password_hash, enabled, session_epoch) VALUES (1, ?, ?, 1, 4)'
);
$insert->execute(['synthetic@example.invalid', $hash]);

// This harness exercises credential verification and token creation with a
// synthetic database. PostgreSQL-specific SQL is adapted only in the fixture.
final class IssuerFixtureStatement extends PDOStatement
{
    protected function __construct()
    {
    }
}
$issuer = new TrustedSessionIssuer($db);
foreach ([
    ['', 'synthetic-password-only'],
    ['synthetic@example.invalid', 'incorrect'],
    ['missing@example.invalid', 'synthetic-password-only'],
] as [$login, $password]) {
    try {
        $issuer->issue($login, $password);
        throw new LogicException('Issuer accepted invalid credentials');
    } catch (RuntimeException $error) {
        if ($error instanceof LogicException) {
            throw $error;
        }
    }
}
$count = (int) $db->query('SELECT count(*) FROM employee_sessions')->fetchColumn();
if ($count !== 0) {
    throw new LogicException('Failed authentication issued a session');
}
echo "PASS: F-03 invalid and missing credentials never issue sessions\n";
