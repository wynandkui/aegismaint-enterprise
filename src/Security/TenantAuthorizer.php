<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use RuntimeException;

/** Centralized, fail-closed tenant permission lookup for foundation operations. */
final class TenantAuthorizer
{
    private const PERMISSIONS = [
        'viewer' => ['work_order.read'],
        'technician' => ['work_order.read', 'work_order.update_assigned'],
        'supervisor' => ['work_order.read', 'work_order.update_assigned', 'work_order.create', 'asset.transfer'],
        'manager' => ['work_order.read', 'work_order.update_assigned', 'work_order.create', 'work_order.approve', 'asset.transfer'],
        'tenant_admin' => ['work_order.read', 'work_order.update_assigned', 'work_order.create', 'work_order.approve', 'asset.transfer'],
    ];

    public function __construct(private readonly PDO $database)
    {
    }

    public function requirePermission(VerifiedIdentity $identity, int $tenantId, string $permission, bool $lock = false): void
    {
        if ($tenantId < 1 || $permission === '') {
            throw new RuntimeException('Permission denied');
        }
        if ($lock && !$this->database->inTransaction()) {
            throw new RuntimeException('Authorization lock requires an active transaction');
        }
        if ($lock) {
            $statement = $this->database->prepare('SELECT public.fn_get_locked_membership_role(:employee, :tenant)');
        } else {
            $statement = $this->database->prepare(
                'SELECT role_name FROM employee_tenant_memberships WHERE employee_id = :employee AND tenant_id = :tenant AND enabled = true'
            );
        }
        $statement->execute(['employee' => $identity->employeeId, 'tenant' => $tenantId]);
        $role = $statement->fetchColumn();
        if (!is_string($role) || !in_array($permission, self::PERMISSIONS[$role] ?? [], true)) {
            throw new RuntimeException('Permission denied');
        }
    }
}
