<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;
use PDO;
use Throwable;

/** Isolated orchestration only; database EXECUTE remains withheld from runtime roles. */
final class ForensicReleaseClaimer
{
    private readonly EmployeeSessionManager $sessions;

    public function __construct(private readonly PDO $database)
    {
        // Never accept a session manager backed by another connection: the
        // session lock and claim MUST share this exact PostgreSQL transaction.
        $this->sessions = new EmployeeSessionManager($database);
    }

    /** @return array{tenant_id:int,from_id:int,through_id:int} */
    public function claim(string $sessionToken, string $csrfToken, string $caseId): array
    {
        if (!preg_match('/^[A-Za-z0-9_-]{8,80}$/D', $caseId)) {
            throw new DomainException('Invalid forensic case');
        }
        $this->database->beginTransaction();
        try {
            // Session verification updates and locks its row until this transaction ends.
            // Keep revocation and release claim in one transactional boundary.
            $identity = $this->sessions->verify($sessionToken, $csrfToken);
            $statement = $this->database->prepare(
                'SELECT tenant_id,from_id,through_id FROM public.a11_claim_forensic_release(:case_id,:executor)'
            );
            $statement->execute([
                'case_id' => $caseId,
                'executor' => 'employee:' . $identity->employeeId,
            ]);
            $row = $statement->fetch(PDO::FETCH_ASSOC);
            if (!is_array($row)) {
                throw new DomainException('Release unavailable');
            }
            $this->database->commit();
            return [
                'tenant_id' => (int) $row['tenant_id'],
                'from_id' => (int) $row['from_id'],
                'through_id' => (int) $row['through_id'],
            ];
        } catch (Throwable $exception) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $exception;
        }
    }
}
