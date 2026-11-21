<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use RuntimeException;

/** Database-backed per-login throttling; generic failure response at API boundary. */
final class LoginThrottle
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function check(string $login): void
    {
        $stmt = $this->database->prepare('SELECT blocked_until > clock_timestamp() FROM login_throttles WHERE login_key = :key');
        $stmt->execute(['key' => self::key($login)]);
        $blocked = $stmt->fetchColumn();
        if ($blocked === true || $blocked === 't' || $blocked === '1') {
            throw new RuntimeException('Login temporarily unavailable');
        }
    }

    public function failure(string $login): void
    {
        $stmt = $this->database->prepare(
            "INSERT INTO login_throttles (login_key, failures, blocked_until)
             VALUES (:key, 1, NULL)
             ON CONFLICT (login_key) DO UPDATE SET
             failures = login_throttles.failures + 1,
             blocked_until = CASE WHEN login_throttles.failures + 1 >= 5
                 THEN clock_timestamp() + interval '15 minutes' ELSE NULL END,
             updated_at = clock_timestamp()"
        );
        $stmt->execute(['key' => self::key($login)]);
    }

    public function success(string $login): void
    {
        $stmt = $this->database->prepare('DELETE FROM login_throttles WHERE login_key = :key');
        $stmt->execute(['key' => self::key($login)]);
    }

    private static function key(string $login): string
    {
        return hash('sha256', strtolower(trim($login)));
    }
}
