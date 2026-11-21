<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use LogicException;

/** Identity created only after password verification against an enabled account. */
final class VerifiedIdentity
{
    private function __construct(public readonly int $employeeId)
    {
    }

    public static function fromVerifiedPassword(int $employeeId, bool $passwordVerified): self
    {
        if ($employeeId < 1 || !$passwordVerified) {
            throw new LogicException('Employee authentication required');
        }
        return new self($employeeId);
    }
}
