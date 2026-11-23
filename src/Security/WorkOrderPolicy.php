<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use DomainException;
use RuntimeException;

/** Database-backed, property-scoped authorization inside an active transaction. */
final class WorkOrderPolicy
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function requirePermission(int $employeeId, int $tenantId, int $propertyId, string $action): void
    {
        if (!$this->database->inTransaction() || $employeeId < 1 || $tenantId < 1 || $propertyId < 1) {
            throw new DomainException('Work order authorization denied');
        }
        $statement = $this->database->prepare(
            'SELECT public.fn_vs01_property_permission(:employee,:tenant,:property,:action)'
        );
        $statement->execute([
            'employee' => $employeeId,
            'tenant' => $tenantId,
            'property' => $propertyId,
            'action' => $action,
        ]);
        if (!in_array($statement->fetchColumn(), [true, 't', '1', 1], true)) {
            throw new DomainException('Work order authorization denied');
        }
    }
}
