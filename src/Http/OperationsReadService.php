<?php

declare(strict_types=1);

namespace AegisMaint\Http;

use AegisMaint\Security\EmployeeSessionManager;
use AegisMaint\Security\PropertyAuthorizer;
use AegisMaint\Security\TenantAuthorizer;
use PDO;
use RuntimeException;
use Throwable;

/** Read-only tenant/property/employee-scoped operations; no unrestricted fallback. */
final class OperationsReadService
{
    public function __construct(
        private readonly PDO $database,
        private readonly EmployeeSessionManager $sessions,
        private readonly PropertyAuthorizer $properties,
        private readonly TenantAuthorizer $tenants
    ) {
    }

    /** @return array<int,array<string,mixed>> */
    public function list(string $token, int $tenantId, int $propertyId, string $resource): array
    {
        if ($tenantId < 1 || $propertyId < 1 || !in_array($resource, ['assets', 'work-orders'], true)) {
            throw new RuntimeException('Invalid operations scope');
        }
        $this->database->beginTransaction();
        try {
            $identity = $this->sessions->verify($token);
            // Locks prevent concurrent removal of authorization before the read completes.
            $this->properties->requirePermission($identity, $tenantId, $propertyId, 'asset.read');
            if ($resource === 'work-orders') {
                $this->tenants->requirePermission($identity, $tenantId, 'work_order.read', true);
                // Technicians can see only currently assigned work orders. This also
                // avoids treating property assignment as blanket work-order access.
                $sql = 'SELECT w.id,w.number,w.title,w.status,w.created_at FROM public.work_orders w
                    WHERE w.tenant_id=:tenant AND w.property_id=:property
                    AND (EXISTS (SELECT 1 FROM public.employee_tenant_memberships m
                        WHERE m.employee_id=:employee AND m.tenant_id=w.tenant_id
                        AND m.enabled=true AND m.role_name IN (\'supervisor\',\'manager\',\'tenant_admin\'))
                        OR EXISTS (SELECT 1 FROM public.work_order_assignments a
                        WHERE a.work_order_id=w.id AND a.tenant_id=w.tenant_id
                        AND a.property_id=w.property_id AND a.employee_id=:assigned_employee
                        AND a.revoked_at IS NULL))
                    ORDER BY w.created_at DESC,w.id DESC LIMIT 100';
            } else {
                $sql = 'SELECT a.id,a.asset_code,a.name,a.status,a.location_id FROM public.assets a
                    WHERE a.tenant_id=:tenant AND a.property_id=:property
                    ORDER BY a.asset_code,a.id LIMIT 100';
            }
            $statement = $this->database->prepare($sql);
            $params = ['tenant' => $tenantId, 'property' => $propertyId];
            if ($resource === 'work-orders') {
                $params['employee'] = $identity->employeeId;
                $params['assigned_employee'] = $identity->employeeId;
            }
            $statement->execute($params);
            $rows = $statement->fetchAll(PDO::FETCH_ASSOC);
            if (!is_array($rows)) {
                throw new RuntimeException('Read unavailable');
            }
            $this->database->commit();
            return $rows;
        } catch (Throwable $exception) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $exception;
        }
    }
}
