<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;

/** FIN/ITGC-01: pure, deny-by-default financial duty and SoD policy. */
final class FinancialDutyPolicy
{
    private const DUTIES = [
        'vendor.create' => 'procurement',
        'vendor.bank_change' => 'vendor_control',
        'po.approve' => 'purchasing_approver',
        'grn.confirm' => 'receiving',
        'invoice.approve' => 'accounts_payable',
        'payment.release' => 'treasury',
    ];

    /** Duties which cannot be combined on one supplier/transaction chain. */
    private const CONFLICTS = [
        'vendor.create' => ['po.approve', 'invoice.approve', 'payment.release'],
        'vendor.bank_change' => ['po.approve', 'invoice.approve', 'payment.release'],
        'po.approve' => ['grn.confirm', 'invoice.approve', 'payment.release'],
        'grn.confirm' => ['invoice.approve', 'payment.release'],
        'invoice.approve' => ['payment.release'],
    ];

    /** @return array<string,string> */
    public function dutyRoles(): array
    {
        return self::DUTIES;
    }

    /** @param list<string> $roles @param array<string,string> $priorActors duty => actor */
    public function authorize(
        string $duty,
        string $actor,
        array $roles,
        array $priorActors,
        bool $tenantActive,
        bool $periodOpen,
        bool $policyApproved
    ): void {
        if (
            !isset(self::DUTIES[$duty]) || !preg_match('/^employee:[1-9][0-9]*$/D', $actor)
            || !in_array(self::DUTIES[$duty], $roles, true)
            || !$tenantActive || !$periodOpen || !$policyApproved
        ) {
            throw new DomainException('Financial authorization denied');
        }
        foreach ($priorActors as $previousDuty => $previousActor) {
            if (
                !isset(self::DUTIES[$previousDuty]) || !is_string($previousActor)
                || !preg_match('/^employee:[1-9][0-9]*$/D', $previousActor)
            ) {
                throw new DomainException('Invalid financial provenance');
            }
            if (
                $previousActor === $actor && ($previousDuty === $duty
                || in_array($previousDuty, self::CONFLICTS[$duty] ?? [], true)
                || in_array($duty, self::CONFLICTS[$previousDuty] ?? [], true))
            ) {
                throw new DomainException('Financial segregation of duties violation');
            }
        }
    }
}
