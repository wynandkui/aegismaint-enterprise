<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use RuntimeException;

/** Password verifier; does not issue HTTP sessions or authentication tokens. */
final class EmployeeAuthenticator
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function authenticate(string $loginName, string $password): VerifiedIdentity
    {
        if ($loginName === '' || $password === '') {
            throw new RuntimeException('Invalid credentials');
        }
        $statement = $this->database->prepare(
            'SELECT id, password_hash FROM employee_accounts WHERE login_name = :login AND enabled = true'
        );
        $statement->execute(['login' => $loginName]);
        $record = $statement->fetch(PDO::FETCH_ASSOC);
        if (!is_array($record) || !password_verify($password, $record['password_hash'])) {
            throw new RuntimeException('Invalid credentials');
        }
        return VerifiedIdentity::fromVerifiedPassword((int) $record['id'], true);
    }
}
