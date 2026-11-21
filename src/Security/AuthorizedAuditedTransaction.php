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
        $this->authorizer->requirePermission($identity, $tenantId, $permission);
        return $this->transaction->execute('employee:' . $identity->employeeId, $tenantId, $requestId, $work);
    }
}
