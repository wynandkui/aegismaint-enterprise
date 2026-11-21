<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use RuntimeException;

/** Opaque token sessions. Tokens are only returned once; DB stores SHA-256 digests. */
final class EmployeeSessionManager
{
    public function __construct(private readonly PDO $database, private readonly int $lifetimeSeconds = 1800)
    {
        if ($lifetimeSeconds < 1 || $lifetimeSeconds > 86400) {
            throw new RuntimeException('Invalid session lifetime');
        }
    }

    /** @return array{token:string,csrf:string} */
    public function create(VerifiedIdentity $identity): array
    {
        $token = bin2hex(random_bytes(32));
        $csrf = bin2hex(random_bytes(32));
        $statement = $this->database->prepare(
            "INSERT INTO employee_sessions (employee_id, token_hash, csrf_hash, expires_at)
             VALUES (:employee, :token, :csrf, clock_timestamp() + (:lifetime * interval '1 second'))"
        );
        $statement->execute([
            'employee' => $identity->employeeId,
            'token' => hash('sha256', $token),
            'csrf' => hash('sha256', $csrf),
            'lifetime' => $this->lifetimeSeconds,
        ]);
        return ['token' => $token, 'csrf' => $csrf];
    }

    public function verify(string $token, ?string $csrf = null): VerifiedIdentity
    {
        if (!preg_match('/^[a-f0-9]{64}$/D', $token)) {
            throw new RuntimeException('Invalid session');
        }
        if ($csrf !== null && !preg_match('/^[a-f0-9]{64}$/D', $csrf)) {
            throw new RuntimeException('Invalid CSRF token');
        }
        $statement = $this->database->prepare(
            'SELECT s.employee_id, s.csrf_hash FROM employee_sessions s
             JOIN employee_accounts a ON a.id = s.employee_id
             WHERE s.token_hash = :hash AND s.revoked_at IS NULL
             AND s.expires_at > clock_timestamp() AND a.enabled = true'
        );
        $statement->execute(['hash' => hash('sha256', $token)]);
        $session = $statement->fetch(PDO::FETCH_ASSOC);
        if (!is_array($session)) {
            throw new RuntimeException('Invalid session');
        }
        if ($csrf !== null && !hash_equals($session['csrf_hash'], hash('sha256', $csrf))) {
            throw new RuntimeException('Invalid CSRF token');
        }
        return VerifiedIdentity::fromVerifiedPassword((int) $session['employee_id'], true);
    }

    public function revoke(string $token): void
    {
        if (!preg_match('/^[a-f0-9]{64}$/D', $token)) {
            return;
        }
        $statement = $this->database->prepare(
            'UPDATE employee_sessions SET revoked_at = clock_timestamp()
             WHERE token_hash = :hash AND revoked_at IS NULL'
        );
        $statement->execute(['hash' => hash('sha256', $token)]);
    }
}
