<?php

declare(strict_types=1);

namespace AegisMaint\Domain;

use DomainException;
use PDO;

/** PostgreSQL function fn_vs01_transition_allowed is the transition source of truth. */
final class WorkOrderLifecycle
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function requireTransition(string $from, string $to): void
    {
        $statement = $this->database->prepare(
            'SELECT public.fn_vs01_transition_allowed(:from_status,:to_status)'
        );
        $statement->execute(['from_status' => $from, 'to_status' => $to]);
        if (!in_array($statement->fetchColumn(), [true, 't', '1', 1], true)) {
            throw new DomainException('Invalid work order transition');
        }
    }
}
