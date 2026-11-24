<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use RuntimeException;
use Throwable;

/**
 * Trusted issuer boundary. All login attempts for the same account are serialized
 * by a transaction-scoped PostgreSQL advisory lock before checking throttle state.
 */
final class IssuerAuthenticationService
{
    public function __construct(private readonly PDO $database)
    {
    }

    /** @return array{token:string,csrf:string} */
    public function login(string $login, string $password): array
    {
        $key = hash('sha256', strtolower(trim($login)));
        $this->database->beginTransaction();
        try {
            $lock = $this->database->prepare('SELECT pg_advisory_xact_lock(hashtextextended(:key, 0))');
            $lock->execute(['key' => $key]);
            $throttle = new LoginThrottle($this->database);
            $events = new AuthSecurityEvents($this->database);
            try {
                $throttle->check($login);
            } catch (RuntimeException $error) {
                $events->record('login_blocked', $login);
                $this->database->commit();
                throw new RuntimeException('Login temporarily unavailable');
            }
            try {
                $tokens = (new TrustedSessionIssuer($this->database))->issue($login, $password);
            } catch (RuntimeException $error) {
                $throttle->failure($login);
                $events->record('login_failure', $login);
                $this->database->commit();
                throw new RuntimeException('Invalid credentials');
            }
            $throttle->success($login);
            $events->record('login_success', $login);
            $this->database->commit();
            return $tokens;
        } catch (Throwable $error) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $error;
        }
    }
}
