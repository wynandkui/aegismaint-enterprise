<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;
use PDO;
use Throwable;

/** Read-only, transaction-bound prototype: all finance facts come from locked DB rows. */
final class FinancialDatabaseAuthorizer
{
    private readonly EmployeeSessionManager $sessions;
    private readonly FinancialDutyPolicy $duties;
    private readonly FinancialApprovalLimitPolicy $limits;

    public function __construct(private readonly PDO $database)
    {
        $this->sessions = new EmployeeSessionManager($database);
        $this->duties = new FinancialDutyPolicy();
        $this->limits = new FinancialApprovalLimitPolicy();
    }

    public function check(string $token, string $csrf, int $tenantId, int $caseId, string $duty): string
    {
        return $this->evaluate($token, $csrf, $tenantId, $caseId, $duty, false);
    }

    /** Isolated writer prototype. Never expose until restricted DB role and Finance sign-off. */
    public function approve(string $token, string $csrf, int $tenantId, int $caseId, string $duty): string
    {
        return $this->evaluate($token, $csrf, $tenantId, $caseId, $duty, true);
    }

    private function evaluate(string $token, string $csrf, int $tenantId, int $caseId, string $duty, bool $write): string
    {
        if ($tenantId < 1 || $caseId < 1 || !isset($this->duties->dutyRoles()[$duty]) || $this->database->inTransaction()) {
            throw new DomainException('Financial authorization denied');
        }
        $this->database->beginTransaction();
        try {
            $identity = $this->sessions->verify($token, $csrf);
            $statement = $this->database->prepare(
                'SELECT c.amount_cents, c.currency, c.period_open, c.budget_available, c.policy_id, p.enabled AS policy_enabled,
                        g.max_amount_cents, g.duty AS granted_duty
                 FROM finance_authorization_cases c
                 JOIN finance_authorization_policies p ON p.id=c.policy_id AND p.tenant_id=c.tenant_id
                 JOIN finance_authorization_grants g ON g.policy_id=p.id AND g.tenant_id=p.tenant_id
                   AND g.employee_id=:employee AND g.duty=:duty AND g.enabled=true
                   AND g.valid_from<=clock_timestamp() AND g.valid_until>clock_timestamp()
                 JOIN employee_tenant_memberships m ON m.employee_id=:employee AND m.tenant_id=c.tenant_id AND m.enabled=true
                 JOIN employee_accounts a ON a.id=:employee AND a.enabled=true
                 WHERE c.tenant_id=:tenant AND c.id=:case_id AND p.enabled=true
                 FOR UPDATE OF c,p,g,m,a'
            );
            $statement->execute(['employee' => $identity->employeeId,'duty' => $duty,'tenant' => $tenantId,'case_id' => $caseId]);
            $rows = $statement->fetchAll(PDO::FETCH_ASSOC);
            if (count($rows) !== 1) {
                throw new DomainException('Financial authorization denied');
            }
            $row = $rows[0];
            $prior = $this->database->prepare(
                'SELECT d.duty, d.employee_id FROM finance_authorization_decisions d
                 WHERE d.tenant_id=:tenant AND d.case_id=:case_id FOR UPDATE'
            );
            $prior->execute(['tenant' => $tenantId,'case_id' => $caseId]);
            $actors = [];
            foreach ($prior->fetchAll(PDO::FETCH_ASSOC) as $decision) {
                $actors[$decision['duty']] = 'employee:' . (int) $decision['employee_id'];
            }
            $actor = 'employee:' . $identity->employeeId;
            $this->duties->authorize(
                $duty,
                $actor,
                [$this->duties->dutyRoles()[$duty]],
                $actors,
                true,
                $row['period_open'] === true || $row['period_open'] === 't' || $row['period_open'] === '1',
                $row['policy_enabled'] === true || $row['policy_enabled'] === 't' || $row['policy_enabled'] === '1'
            );
            if (in_array($duty, ['po.approve','invoice.approve','payment.release'], true)) {
                $this->limits->authorize(
                    $duty,
                    (int) $row['amount_cents'],
                    (string) $row['currency'],
                    [$duty => (int) $row['max_amount_cents']],
                    true,
                    $row['budget_available'] === true || $row['budget_available'] === 't' || $row['budget_available'] === '1'
                );
            }
            if ($write) {
                // The case row was locked above: concurrent approvals serialize here.
                $insert = $this->database->prepare(
                    'INSERT INTO finance_authorization_decisions (tenant_id,case_id,policy_id,employee_id,duty)
                     VALUES (:tenant,:case_id,:policy,:employee,:duty) RETURNING id'
                );
                $insert->execute(['tenant' => $tenantId,'case_id' => $caseId,'policy' => (int)$row['policy_id'],
                    'employee' => $identity->employeeId,'duty' => $duty]);
                if (!$insert->fetchColumn()) {
                    throw new DomainException('Financial approval not persisted');
                }
            }
            $this->database->commit();
            return $actor;
        } catch (Throwable $error) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $error;
        }
    }
}
