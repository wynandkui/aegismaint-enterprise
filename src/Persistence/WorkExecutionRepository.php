<?php

declare(strict_types=1);

namespace AegisMaint\Persistence;

use DateTimeImmutable;
use PDO;
use RuntimeException;

/** Append-only evidence writer; caller must supply signed context and authorization. */
final class WorkExecutionRepository
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function record(
        int $tenant,
        int $property,
        int $order,
        ?int $task,
        int $employee,
        DateTimeImmutable $started,
        DateTimeImmutable $ended,
        string $summary,
        string $requestId
    ): int {
        if (!$this->database->inTransaction()) {
            throw new RuntimeException('Authorized audited transaction required');
        }
        if ($ended < $started || trim($summary) === '' || trim($requestId) === '') {
            throw new RuntimeException('Invalid execution evidence');
        }
        if (strlen($requestId) > 128) {
            throw new RuntimeException('Invalid request identifier');
        }
        $insert = $this->database->prepare(
            'INSERT INTO work_execution_logs
             (tenant_id,property_id,work_order_id,task_id,employee_id,
              started_at,ended_at,work_summary,request_id)
             VALUES (:tenant,:property,:order,:task,:employee,
              :started,:ended,:summary,:request) RETURNING id'
        );
        $insert->execute([
            'tenant' => $tenant, 'property' => $property, 'order' => $order,
            'task' => $task, 'employee' => $employee,
            'started' => $started->format('Y-m-d H:i:s.uP'),
            'ended' => $ended->format('Y-m-d H:i:s.uP'),
            'summary' => $summary, 'request' => $requestId,
        ]);
        return (int) $insert->fetchColumn();
    }
}
