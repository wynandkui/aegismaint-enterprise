<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;
use PDO;
use Throwable;

/** Dedicated function-only database role required. No HTTP/API wiring. */
final class FinancialApprovalFunctionClient
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function approve(string $token, string $csrf, int $tenantId, int $caseId, string $duty): int
    {
        if (
            $tenantId < 1 || $caseId < 1 || !preg_match('/^[a-f0-9]{64}$/D', $token)
            || !preg_match('/^[a-f0-9]{64}$/D', $csrf) || $this->database->inTransaction()
        ) {
            throw new DomainException('Financial approval denied');
        }
        $this->database->beginTransaction();
        try {
            $statement = $this->database->prepare(
                'SELECT public.fn_finance_approve_session_bound(:token,:csrf,:tenant,:case_id,:duty)'
            );
            $statement->execute(['token' => $token,'csrf' => $csrf,'tenant' => $tenantId,'case_id' => $caseId,'duty' => $duty]);
            $id = $statement->fetchColumn();
            if (!is_numeric($id) || (int)$id < 1) {
                throw new DomainException('Financial approval denied');
            }
            $this->database->commit();
            return (int)$id;
        } catch (Throwable $error) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $error;
        }
    }
}
