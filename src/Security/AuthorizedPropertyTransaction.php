<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;

/** Ensures property authorization and signed work share one transaction. */
final class AuthorizedPropertyTransaction
{
    public function __construct(
        private readonly PropertyAuthorizer $authorizer,
        private readonly AuditedTransaction $transaction
    ) {
    }

    public function execute(
        VerifiedIdentity $identity,
        int $tenantId,
        int $propertyId,
        string $permission,
        string $requestId,
        callable $work
    ): mixed {
        return $this->transaction->execute(
            'employee:' . $identity->employeeId,
            $tenantId,
            $requestId,
            function (PDO $database) use ($identity, $tenantId, $propertyId, $permission, $work): mixed {
                $this->authorizer->requirePermission($identity, $tenantId, $propertyId, $permission);
                return $work($database);
            }
        );
    }
}
