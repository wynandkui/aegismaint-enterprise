<?php

declare(strict_types=1);

namespace AegisMaint\Persistence;

use PDO;
use DomainException;
use RuntimeException;

/** All reads and writes are scoped by both tenant and property. */
final class WorkOrderRepository
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function assetExists(int $tenant, int $property, int $asset): bool
    {
        $statement = $this->database->prepare(
            'SELECT 1 FROM assets WHERE tenant_id=:tenant AND property_id=:property AND id=:asset'
        );
        $statement->execute(compact('tenant', 'property', 'asset'));
        return (bool) $statement->fetchColumn();
    }

    public function createRequest(int $tenant, int $property, int $asset, int $employee, string $title): int
    {
        $statement = $this->database->prepare(
            'INSERT INTO work_requests(tenant_id,property_id,asset_id,requested_by_employee_id,title)
             VALUES(:tenant,:property,:asset,:employee,:title) RETURNING id'
        );
        $statement->execute(compact('tenant', 'property', 'asset', 'employee', 'title'));
        return (int) $statement->fetchColumn();
    }

    public function createOrder(int $tenant, int $property, int $request, string $number, string $title): int
    {
        $statement = $this->database->prepare(
            'INSERT INTO work_orders(tenant_id,property_id,number,title)
             SELECT :tenant,:property,:number,:title FROM work_requests
             WHERE id=:request AND tenant_id=:tenant_scope AND property_id=:property_scope AND work_order_id IS NULL
             RETURNING id'
        );
        $statement->execute([
            'tenant' => $tenant, 'property' => $property, 'number' => $number, 'title' => $title,
            'request' => $request, 'tenant_scope' => $tenant, 'property_scope' => $property,
        ]);
        $id = $statement->fetchColumn();
        if (!$id) {
            throw new DomainException('Request unavailable');
        }
        $link = $this->database->prepare(
            'UPDATE work_requests SET work_order_id=:order WHERE id=:request
             AND tenant_id=:tenant AND property_id=:property AND work_order_id IS NULL'
        );
        $link->execute(['order' => $id, 'request' => $request, 'tenant' => $tenant, 'property' => $property]);
        if ($link->rowCount() !== 1) {
            throw new DomainException('Request already linked');
        }
        return (int) $id;
    }

    public function lockOrder(int $tenant, int $property, int $order): string
    {
        $statement = $this->database->prepare(
            'SELECT status FROM work_orders WHERE id=:order AND tenant_id=:tenant AND property_id=:property FOR UPDATE'
        );
        $statement->execute(compact('tenant', 'property', 'order'));
        $status = $statement->fetchColumn();
        if (!is_string($status)) {
            throw new DomainException('Work order unavailable');
        }
        return $status;
    }

    public function assign(int $tenant, int $property, int $order, int $employee): void
    {
        $statement = $this->database->prepare(
            'INSERT INTO work_order_assignments(tenant_id,property_id,work_order_id,employee_id)
             VALUES(:tenant,:property,:order,:employee)'
        );
        $statement->execute(compact('tenant', 'property', 'order', 'employee'));
    }

    public function transition(int $tenant, int $property, int $order, string $expected, string $next): void
    {
        $statement = $this->database->prepare(
            'UPDATE work_orders SET status=:next WHERE id=:order AND tenant_id=:tenant
             AND property_id=:property AND status=:expected'
        );
        $statement->execute(compact('tenant', 'property', 'order', 'expected', 'next'));
        if ($statement->rowCount() !== 1) {
            throw new DomainException('Stale work order transition');
        }
    }
}
