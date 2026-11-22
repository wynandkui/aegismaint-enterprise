<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use DomainException;
use RuntimeException;

// Legacy integration harnesses load this class directly without Composer autoloading.
require_once __DIR__ . '/InvalidSessionException.php';

/** Server-side opaque sessions, absolute/idle expiry, atomic rotation and epoch invalidation. */
final class EmployeeSessionManager
{
    public function __construct(
        private readonly PDO $database,
        private readonly int $lifetimeSeconds = 1800,
        private readonly int $idleSeconds = 900
    ) {
        if ($lifetimeSeconds < 1 || $lifetimeSeconds > 86400 || $idleSeconds < 1 || $idleSeconds > $lifetimeSeconds) {
            throw new RuntimeException('Invalid session lifetime');
        }
    }

    /** @return array{token:string,csrf:string} */
    public function create(VerifiedIdentity $identity): array
    {
        $token = bin2hex(random_bytes(32));
        $csrf = bin2hex(random_bytes(32));
        $statement = $this->database->prepare(
            "INSERT INTO employee_sessions (employee_id, token_hash, csrf_hash, expires_at, session_epoch)
             SELECT id, :token, :csrf, clock_timestamp() + (:lifetime * interval '1 second'), session_epoch
             FROM employee_accounts WHERE id = :employee AND enabled = true"
        );
        $statement->execute([
            'employee' => $identity->employeeId,
            'token' => hash('sha256', $token),
            'csrf' => hash('sha256', $csrf),
            'lifetime' => $this->lifetimeSeconds,
        ]);
        if ($statement->rowCount() !== 1) {
            throw new RuntimeException('Invalid employee');
        }
        return ['token' => $token, 'csrf' => $csrf];
    }

    public function verify(string $token, ?string $csrf = null): VerifiedIdentity
    {
        self::validateToken($token);
        if ($csrf !== null && !preg_match('/^[a-f0-9]{64}$/D', $csrf)) {
            throw new DomainException('Invalid CSRF token');
        }
        // Atomic touch prevents a session from being accepted after idle expiry or revocation.
        $statement = $this->database->prepare(
            "UPDATE employee_sessions s SET last_seen_at = clock_timestamp()
             FROM employee_accounts a
             WHERE s.token_hash = :hash AND a.id = s.employee_id
             AND a.enabled = true AND a.session_epoch = s.session_epoch
             AND s.revoked_at IS NULL AND s.expires_at > clock_timestamp()
             AND s.last_seen_at > clock_timestamp() - (:idle * interval '1 second')
             RETURNING s.employee_id, s.csrf_hash"
        );
        $statement->execute(['hash' => hash('sha256', $token), 'idle' => $this->idleSeconds]);
        $session = $statement->fetch(PDO::FETCH_ASSOC);
        if (!is_array($session)) {
            throw new InvalidSessionException('Invalid session');
        }
        if ($csrf !== null && !hash_equals($session['csrf_hash'], hash('sha256', $csrf))) {
            throw new DomainException('Invalid CSRF token');
        }
        return VerifiedIdentity::fromVerifiedPassword((int) $session['employee_id'], true);
    }

    /** @return array{token:string,csrf:string} */
    public function rotate(string $token, string $csrf): array
    {
        self::validateToken($token);
        if (!preg_match('/^[a-f0-9]{64}$/D', $csrf)) {
            throw new DomainException('Invalid CSRF token');
        }
        $replacement = ['token' => bin2hex(random_bytes(32)), 'csrf' => bin2hex(random_bytes(32))];
        $statement = $this->database->prepare(
            "UPDATE employee_sessions s SET token_hash = :new_token, csrf_hash = :new_csrf,
                last_seen_at = clock_timestamp()
             FROM employee_accounts a
             WHERE s.token_hash = :old_token AND a.id = s.employee_id
             AND a.enabled = true AND a.session_epoch = s.session_epoch
             AND s.revoked_at IS NULL AND s.expires_at > clock_timestamp()
             AND s.last_seen_at > clock_timestamp() - (:idle * interval '1 second')
             AND s.csrf_hash = :old_csrf RETURNING s.employee_id"
        );
        $statement->execute([
            'new_token' => hash('sha256', $replacement['token']),
            'new_csrf' => hash('sha256', $replacement['csrf']),
            'old_token' => hash('sha256', $token),
            'old_csrf' => hash('sha256', $csrf),
            'idle' => $this->idleSeconds,
        ]);
        if ($statement->rowCount() !== 1) {
            throw new InvalidSessionException('Invalid session');
        }
        return $replacement;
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

    private static function validateToken(string $token): void
    {
        if (!preg_match('/^[a-f0-9]{64}$/D', $token)) {
            throw new InvalidSessionException('Invalid session');
        }
    }
}
