<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;
use PDO;

/** Checks live employee, tenant membership and independently granted forensic duty. */
final class ForensicApproverVerifier
{
    public function __construct(private readonly PDO $database)
    {
    }

    public function verify(VerifiedIdentity $identity, int $tenantId, string $duty): int
    {
        if ($tenantId < 1 || !in_array($duty, ['security', 'privacy'], true)) {
            throw new DomainException('Invalid forensic duty or tenant');
        }
        $statement = $this->database->prepare(
            'SELECT a.id FROM employee_accounts a
             JOIN employee_tenant_memberships m ON m.employee_id = a.id
             JOIN a11_forensic_approver_grants g ON g.employee_id = a.id
                 AND g.tenant_id = m.tenant_id
             WHERE a.id = :employee AND a.enabled = true
               AND m.tenant_id = :tenant AND m.enabled = true
               AND g.approval_role = :duty AND g.enabled = true'
        );
        $statement->execute([
            'employee' => $identity->employeeId,
            'tenant' => $tenantId,
            'duty' => $duty,
        ]);
        if ($statement->fetchColumn() === false) {
            throw new DomainException('Forensic approver duty not authorized');
        }
        return $identity->employeeId;
    }
}
