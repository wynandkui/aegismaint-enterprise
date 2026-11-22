<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;

/** Finance-owned monetary authorization policy; amounts are integer minor units (cents). */
final class FinancialApprovalLimitPolicy
{
    /** @param array<string,int> $approvedLimitsCents duty => maximum approved amount */
    public function authorize(
        string $duty,
        int $amountCents,
        string $currency,
        array $approvedLimitsCents,
        bool $delegationActive,
        bool $budgetAvailable
    ): void {
        if (
            !in_array($duty, ['po.approve', 'invoice.approve', 'payment.release'], true)
            || $amountCents <= 0 || $currency !== 'ZAR'
            || !array_key_exists($duty, $approvedLimitsCents)
            || !is_int($approvedLimitsCents[$duty])
            || $approvedLimitsCents[$duty] < $amountCents
            || !$delegationActive || !$budgetAvailable
        ) {
            throw new DomainException('Financial approval limit denied');
        }
    }
}
