<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use RuntimeException;

/** Password check, throttling and session issuance; no public route is wired yet. */
final class EmployeeLoginService
{
    public function __construct(
        private readonly EmployeeAuthenticator $authenticator,
        private readonly LoginThrottle $throttle,
        private readonly EmployeeSessionManager $sessions
    ) {
    }

    /** @return array{token:string,csrf:string} */
    public function login(string $login, string $password): array
    {
        $this->throttle->check($login);
        try {
            $identity = $this->authenticator->authenticate($login, $password);
        } catch (RuntimeException $error) {
            $this->throttle->failure($login);
            throw new RuntimeException('Invalid credentials');
        }
        $this->throttle->success($login);
        return $this->sessions->create($identity);
    }
}
