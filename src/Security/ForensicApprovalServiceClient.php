<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;
use PDO;

/** Experimental A11 function-only PostgreSQL client; NOT production-enabled. */
final class ForensicApprovalServiceClient
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function approve(string $sessionToken, string $csrfToken, string $caseId, string $duty): void
    {
        // A session/CSRF hash is a replayable bearer-equivalent credential.
        // No approval submission until the DB interface uses non-replayable proof.
        throw new DomainException('Approval service disabled pending credential redesign');
    }

}
