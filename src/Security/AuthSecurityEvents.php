<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;

/** Append-only operational security events; never log credentials or tokens. */
final class AuthSecurityEvents
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function record(string $event, ?string $login = null, ?int $employeeId = null): void
    {
        $statement = $this->database->prepare(
            'INSERT INTO auth_security_events (event_type, login_key, employee_id) VALUES (:event, :login, :employee)'
        );
        $statement->execute([
            'event' => $event,
            'login' => $login === null ? null : hash('sha256', strtolower(trim($login))),
            'employee' => $employeeId,
        ]);
    }
}
