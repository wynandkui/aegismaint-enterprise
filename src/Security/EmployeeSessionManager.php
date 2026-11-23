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
        $statement = $this->database->prepare(
            'SELECT employee_id FROM public.fn_verify_employee_session(:token, :csrf, :idle)'
        );
        $statement->execute(['token' => $token, 'csrf' => $csrf, 'idle' => $this->idleSeconds]);
        $session = $statement->fetch(PDO::FETCH_ASSOC);
        if (!is_array($session)) {
            if ($csrf !== null) {
                $check = $this->database->prepare(
                    'SELECT employee_id FROM public.fn_verify_employee_session(:token, NULL, :idle)'
                );
                $check->execute(['token' => $token, 'idle' => $this->idleSeconds]);
                if ($check->fetch(PDO::FETCH_ASSOC) !== false) {
                    throw new DomainException('Invalid CSRF token');
                }
            }
            throw new InvalidSessionException('Invalid session');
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
            'SELECT public.fn_rotate_employee_session(:old_token, :old_csrf, :new_token, :new_csrf, :idle)'
        );
        $statement->execute([
            'new_token' => $replacement['token'],
            'new_csrf' => $replacement['csrf'],
            'old_token' => $token,
            'old_csrf' => $csrf,
            'idle' => $this->idleSeconds,
        ]);
        if (!in_array($statement->fetchColumn(), [true, 't', '1', 1], true)) {
            throw new InvalidSessionException('Invalid session');
        }
        return $replacement;
    }

    public function revoke(string $token): void
    {
        if (!preg_match('/^[a-f0-9]{64}$/D', $token)) {
            return;
        }
        $statement = $this->database->prepare('SELECT public.fn_revoke_employee_session(:token)');
        $statement->execute(['token' => $token]);
    }

    private static function validateToken(string $token): void
    {
        if (!preg_match('/^[a-f0-9]{64}$/D', $token)) {
            throw new InvalidSessionException('Invalid session');
        }
    }
}
