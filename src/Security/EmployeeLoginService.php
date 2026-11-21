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
        private readonly EmployeeSessionManager $sessions,
        private readonly ?AuthSecurityEvents $events = null
    ) {
    }

    /** @return array{token:string,csrf:string} */
    public function login(string $login, string $password): array
    {
        try {
            $this->throttle->check($login);
        } catch (RuntimeException $error) {
            $this->events?->record('login_blocked', $login);
            throw $error;
        }
        try {
            $identity = $this->authenticator->authenticate($login, $password);
        } catch (RuntimeException $error) {
            $this->throttle->failure($login);
            $this->events?->record('login_failure', $login);
            throw new RuntimeException('Invalid credentials');
        }
        $this->throttle->success($login);
        $tokens = $this->sessions->create($identity);
        $this->events?->record('login_success', $login, $identity->employeeId);
        return $tokens;
    }
}
