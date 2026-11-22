<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;
use PDO;
use Throwable;

/** Isolated-only approval writer; runtime INSERT privilege remains withheld. */
final class ForensicApprovalWriter
{
    private readonly EmployeeSessionManager $sessions;

    public function __construct(private readonly PDO $database)
    {
        // The authenticated session lock and approval INSERT share a connection.
        $this->sessions = new EmployeeSessionManager($database);
    }

    public function approve(string $sessionToken, string $csrfToken, string $caseId, string $duty): void
    {
        if (
            !preg_match('/^[A-Za-z0-9_-]{8,80}$/D', $caseId)
            || !in_array($duty, ['security', 'privacy'], true)
        ) {
            throw new DomainException('Invalid forensic approval request');
        }
        $this->database->beginTransaction();
        try {
            $identity = $this->sessions->verify($sessionToken, $csrfToken);
            // Never accept approver identity from request data. The database
            // eligibility guard validates duty, tenant and independence.
            $statement = $this->database->prepare(
                "INSERT INTO public.a11_forensic_release_approvals
                 (case_id, approval_role, approver, decision)
                 VALUES (:case_id, :duty, :approver, 'approve')"
            );
            $statement->execute([
                'case_id' => $caseId,
                'duty' => $duty,
                'approver' => 'employee:' . $identity->employeeId,
            ]);
            if ($statement->rowCount() !== 1) {
                throw new DomainException('Approval unavailable');
            }
            $this->database->commit();
        } catch (Throwable $exception) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $exception;
        }
    }
}
