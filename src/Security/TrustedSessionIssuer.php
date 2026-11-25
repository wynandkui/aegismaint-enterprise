<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use RuntimeException;

/**
 * Isolated issuer core. Instantiate ONLY inside the separate mTLS-protected
 * authentication service using its dedicated issuer database credential.
 * Never expose issue() directly to an untrusted HTTP route.
 */
final class TrustedSessionIssuer
{
    public function __construct(
        private readonly PDO $database,
        private readonly int $lifetimeSeconds = 1800
    ) {
        if ($lifetimeSeconds < 1 || $lifetimeSeconds > 86400) {
            throw new RuntimeException('Invalid issuer session lifetime');
        }
    }

    /** @return array{token:string,csrf:string} */
    public function issue(string $login, string $password): array
    {
        if ($login === '' || $password === '') {
            throw new RuntimeException('Invalid credentials');
        }
        // Password verification is performed inside the issuer process, not
        // accepted as an asserted employee ID from a caller.
        $statement = $this->database->prepare(
            'SELECT id, password_hash FROM employee_accounts WHERE login_name = :login AND enabled = true'
        );
        $statement->execute(['login' => $login]);
        $account = $statement->fetch(PDO::FETCH_ASSOC);
        if (
            !is_array($account)
            || !is_string($account['password_hash'] ?? null)
            || !password_verify($password, $account['password_hash'])
        ) {
            throw new RuntimeException('Invalid credentials');
        }

        $token = bin2hex(random_bytes(32));
        $csrf = bin2hex(random_bytes(32));
        $insert = $this->database->prepare(
            "INSERT INTO employee_sessions (employee_id, token_hash, csrf_hash, expires_at, session_epoch)
             SELECT id, :token, :csrf, clock_timestamp() + (:lifetime * interval '1 second'), session_epoch
             FROM employee_accounts WHERE id = :employee AND enabled = true AND password_hash = :verified_hash
             "
        );
        $insert->execute([
            'employee' => (int) $account['id'],
            'verified_hash' => $account['password_hash'],
            'token' => hash('sha256', $token),
            'csrf' => hash('sha256', $csrf),
            'lifetime' => $this->lifetimeSeconds,
        ]);
        if ($insert->rowCount() !== 1) {
            throw new RuntimeException('Invalid credentials');
        }
        return ['token' => $token, 'csrf' => $csrf];
    }
}
