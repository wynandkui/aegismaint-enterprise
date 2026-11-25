<?php

declare(strict_types=1);

namespace AegisMaint\Persistence;

use PDO;
use RuntimeException;

/** Inventory mutations require a caller-owned, authorized, signed-audit transaction. */
final class InventoryTransactionRepository
{
    public function __construct(private readonly PDO $database)
    {
    }

    /** Reserve stock without overselling; concurrent requests serialize on the balance row. */
    public function reserve(
        int $tenant,
        int $property,
        int $store,
        int $item,
        int $order,
        string $quantity,
        string $requestId
    ): int {
        $this->requireTransaction();
        $this->requirePositiveQuantity($quantity);
        $this->requireRequestId($requestId);
        $statement = $this->database->prepare(
            'UPDATE stock_balances SET reserved=reserved+CAST(:quantity AS numeric), updated_at=clock_timestamp()
             WHERE tenant_id=:tenant AND property_id=:property AND store_id=:store AND stock_item_id=:item
             AND on_hand-reserved>=CAST(:available AS numeric)'
        );
        $statement->execute([
            'quantity' => $quantity, 'available' => $quantity, 'tenant' => $tenant,
            'property' => $property, 'store' => $store, 'item' => $item,
        ]);
        if ($statement->rowCount() !== 1) {
            throw new RuntimeException('Insufficient available stock or missing balance');
        }
        $insert = $this->database->prepare(
            'INSERT INTO stock_reservations
             (tenant_id,property_id,store_id,stock_item_id,work_order_id,quantity,request_id)
             VALUES (:tenant,:property,:store,:item,:order,CAST(:quantity AS numeric),:request)
             RETURNING id'
        );
        $insert->execute([
            'tenant' => $tenant, 'property' => $property, 'store' => $store,
            'item' => $item, 'order' => $order, 'quantity' => $quantity, 'request' => $requestId,
        ]);
        return (int) $insert->fetchColumn();
    }

    /** Issue an active reservation atomically; caller must commit/rollback the transaction. */
    public function issueReservation(
        int $tenant,
        int $property,
        int $reservation,
        string $requestId
    ): int {
        $this->requireTransaction();
        $this->requireRequestId($requestId);
        $lock = $this->database->prepare(
            'SELECT store_id,stock_item_id,work_order_id,quantity FROM stock_reservations
             WHERE tenant_id=:tenant AND property_id=:property AND id=:reservation AND status=:status FOR UPDATE'
        );
        $lock->execute([
            'tenant' => $tenant, 'property' => $property,
            'reservation' => $reservation, 'status' => 'active',
        ]);
        $row = $lock->fetch(PDO::FETCH_ASSOC);
        if (!is_array($row)) {
            throw new RuntimeException('Active reservation unavailable');
        }
        $balance = $this->database->prepare(
            'UPDATE stock_balances SET on_hand=on_hand-CAST(:quantity AS numeric),
             reserved=reserved-CAST(:reserved AS numeric), updated_at=clock_timestamp()
             WHERE tenant_id=:tenant AND property_id=:property AND store_id=:store AND stock_item_id=:item
             AND reserved>=CAST(:minimum AS numeric) AND on_hand>=CAST(:available AS numeric)'
        );
        $balance->execute([
            'quantity' => $row['quantity'], 'reserved' => $row['quantity'],
            'minimum' => $row['quantity'], 'available' => $row['quantity'],
            'tenant' => $tenant, 'property' => $property,
            'store' => $row['store_id'], 'item' => $row['stock_item_id'],
        ]);
        if ($balance->rowCount() !== 1) {
            throw new RuntimeException('Reservation balance mismatch');
        }
        $update = $this->database->prepare(
            'UPDATE stock_reservations SET status=:issued WHERE id=:reservation AND tenant_id=:tenant
             AND property_id=:property AND status=:active'
        );
        $update->execute([
            'issued' => 'issued', 'reservation' => $reservation,
            'tenant' => $tenant, 'property' => $property, 'active' => 'active',
        ]);
        if ($update->rowCount() !== 1) {
            throw new RuntimeException('Reservation state changed');
        }
        $movement = $this->database->prepare(
            'INSERT INTO stock_movements
             (tenant_id,property_id,store_id,stock_item_id,work_order_id,movement_type,quantity,request_id)
             VALUES (:tenant,:property,:store,:item,:order,:type,CAST(:quantity AS numeric),:request)
             RETURNING id'
        );
        $movement->execute([
            'tenant' => $tenant, 'property' => $property,
            'store' => $row['store_id'], 'item' => $row['stock_item_id'],
            'order' => $row['work_order_id'], 'type' => 'issue',
            'quantity' => '-' . $row['quantity'], 'request' => $requestId,
        ]);
        return (int) $movement->fetchColumn();
    }

    private function requireTransaction(): void
    {
        if (!$this->database->inTransaction()) {
            throw new RuntimeException('Authorized audited transaction required');
        }
    }

    private function requirePositiveQuantity(string $quantity): void
    {
        if (
            !preg_match('/^(?:0|[1-9][0-9]{0,14})(?:\.[0-9]{1,3})?$/D', $quantity)
            || (float) $quantity <= 0
        ) {
            throw new RuntimeException('Quantity must be positive with at most three decimal places');
        }
    }

    private function requireRequestId(string $requestId): void
    {
        if (trim($requestId) === '' || strlen($requestId) > 128) {
            throw new RuntimeException('Invalid request identifier');
        }
    }
}
