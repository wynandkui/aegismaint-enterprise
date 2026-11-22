<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;
use PDO;
use Throwable;

/** Experimental finance authorization: session lock and policy checks on one PDO transaction. */
final class FinancialAuthorizationTransaction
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

    /**
     * @param list<string> $roles
     * @param array<string,string> $priorActors
     * @param array<string,int> $approvedLimitsCents
     * @return string Verified actor reference; does NOT authorize persistence or payment.
     */
    public function check(
        string $token,
        string $csrf,
        string $duty,
        array $roles,
        array $priorActors,
        bool $tenantActive,
        bool $periodOpen,
        bool $policyApproved,
        int $amountCents,
        string $currency,
        array $approvedLimitsCents,
        bool $delegationActive,
        bool $budgetAvailable
    ): string {
        if ($this->database->inTransaction()) {
            throw new DomainException('Independent financial authorization transaction required');
        }
        $this->database->beginTransaction();
        try {
            $identity = $this->sessions->verify($token, $csrf);
            $actor = 'employee:' . $identity->employeeId;
            $this->duties->authorize($duty, $actor, $roles, $priorActors, $tenantActive, $periodOpen, $policyApproved);
            if (in_array($duty, ['po.approve', 'invoice.approve', 'payment.release'], true)) {
                $this->limits->authorize($duty, $amountCents, $currency, $approvedLimitsCents, $delegationActive, $budgetAvailable);
            }
            // No business write: role, budget, limits, prior actors and period inputs
            // are caller-provided. They MUST be loaded and locked from trusted DB
            // records before any production authorization or approval insertion.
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
