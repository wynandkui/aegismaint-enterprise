<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use RuntimeException;

/** Property-scoped authorization for trusted asset operations. */
final class PropertyAuthorizer
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function requirePermission(
        VerifiedIdentity $identity,
        int $tenantId,
        int $propertyId,
        string $permission
    ): void {
        if ($tenantId < 1 || $propertyId < 1 || !in_array($permission, ['asset.read', 'asset.transfer'], true)) {
            throw new RuntimeException('Property permission denied');
        }
        if (!$this->database->inTransaction()) {
            throw new RuntimeException('Property authorization requires an active transaction');
        }
        $statement = $this->database->prepare(
            'SELECT public.fn_get_locked_property_permission(:employee, :tenant, :property, :permission)'
        );
        $statement->execute([
            'employee' => $identity->employeeId,
            'tenant' => $tenantId,
            'property' => $propertyId,
            'permission' => $permission,
        ]);
        if (!in_array($statement->fetchColumn(), [true, 't', '1', 1], true)) {
            throw new RuntimeException('Property permission denied');
        }
    }
}
