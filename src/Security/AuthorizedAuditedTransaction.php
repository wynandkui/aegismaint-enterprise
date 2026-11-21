<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;

/** Entry point for permission-checked audited business operations. */
final class AuthorizedAuditedTransaction
{
    public function __construct(
        private readonly TenantAuthorizer $authorizer,
        private readonly AuditedTransaction $transaction
    ) {
    }

    public function execute(
        VerifiedIdentity $identity,
        int $tenantId,
        string $permission,
        string $requestId,
        callable $work
    ): mixed {
        return $this->transaction->execute(
            'employee:' . $identity->employeeId,
            $tenantId,
            $requestId,
            function (PDO $database) use ($identity, $tenantId, $permission, $work): mixed {
                // FOR SHARE holds the membership row against concurrent revocation
                // until the business transaction commits or rolls back.
                $this->authorizer->requirePermission($identity, $tenantId, $permission, true);
                return $work($database);
            }
        );
    }
}
