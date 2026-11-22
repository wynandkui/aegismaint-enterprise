<?php

declare(strict_types=1);

namespace AegisMaint\Domain;

use DomainException;

/** Provisional A12 transition matrix; database trigger is authoritative. */
final class WorkOrderLifecycle
{
    private const TRANSITIONS = [
        'draft' => ['submitted', 'cancelled'],
        'submitted' => ['approved', 'rejected', 'cancelled'],
        'approved' => ['assigned', 'cancelled'],
        'assigned' => ['in_progress', 'on_hold', 'cancelled'],
        'in_progress' => ['on_hold', 'completed', 'cancelled'],
        'on_hold' => ['in_progress', 'cancelled'],
        'completed' => ['verified', 'reopened'],
        'verified' => ['closed', 'reopened'],
        'reopened' => ['assigned', 'cancelled'],
        'closed' => [], 'rejected' => [], 'cancelled' => [],
    ];

    public function requireTransition(string $from, string $to): void
    {
        if (!in_array($to, self::TRANSITIONS[$from] ?? [], true)) {
            throw new DomainException('Invalid work order transition');
        }
    }
}
