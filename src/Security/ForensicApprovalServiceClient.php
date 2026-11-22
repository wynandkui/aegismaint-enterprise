<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;
use PDO;
use RuntimeException;
use Throwable;

/** Experimental A11 function-only PostgreSQL client; NOT production-enabled. */
final class ForensicApprovalServiceClient
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function approve(string $sessionToken, string $csrfToken, string $caseId, string $duty): void
    {
        if (!preg_match('/^[a-f0-9]{64}$/D', $sessionToken)
            || !preg_match('/^[a-f0-9]{64}$/D', $csrfToken)
            || !preg_match('/^[A-Za-z0-9_-]{8,80}$/D', $caseId)
            || !in_array($duty, ['security', 'privacy'], true)) {
            throw new DomainException('Approval unavailable');
        }
        if ($this->database->inTransaction()) {
            throw new RuntimeException('Approval requires an independent transaction');
        }
        $this->database->beginTransaction();
        try {
            // Match EmployeeSessionManager SHA-256 token/CSRF storage. Never log either hash.
            $statement = $this->database->prepare(
                'SELECT public.a11_submit_approval_authenticated(:token_hash, :csrf_hash, :case_id, :duty)'
            );
            $statement->execute([
                'token_hash' => hash('sha256', $sessionToken),
                'csrf_hash' => hash('sha256', $csrfToken),
                'case_id' => $caseId,
                'duty' => $duty,
            ]);
            $this->database->commit();
        } catch (Throwable $exception) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $exception;
        }
    }
}
