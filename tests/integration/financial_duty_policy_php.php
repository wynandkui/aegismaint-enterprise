<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/FinancialDutyPolicy.php';
use AegisMaint\Security\FinancialDutyPolicy;

$policy = new FinancialDutyPolicy();
$passed = 0;
function check(bool $allow, string $duty, string $actor, array $roles, array $prior, bool $tenant = true, bool $period = true, bool $approved = true): void
{
    global $policy, $passed;
    try {
        $policy->authorize($duty, $actor, $roles, $prior, $tenant, $period, $approved);
        if (!$allow) {
            throw new RuntimeException('Forbidden duty allowed: ' . $duty);
        }
    } catch (DomainException $e) {
        if ($allow) {
            throw $e;
        }
    }
    ++$passed;
}
check(true, 'po.approve', 'employee:2', ['purchasing_approver'], ['vendor.create' => 'employee:1']);
check(false, 'po.approve', 'employee:1', ['purchasing_approver'], ['vendor.create' => 'employee:1']);
check(false, 'invoice.approve', 'employee:1', ['accounts_payable'], ['grn.confirm' => 'employee:1']);
check(false, 'payment.release', 'employee:1', ['treasury'], ['invoice.approve' => 'employee:1']);
check(false, 'vendor.bank_change', 'employee:1', ['vendor_control'], ['payment.release' => 'employee:1']);
check(false, 'grn.confirm', 'employee:1', ['receiving'], ['po.approve' => 'employee:1']);
check(false, 'po.approve', 'employee:1', ['technician'], []);
check(false, 'po.approve', 'employee:1', ['purchasing_approver'], [], false);
check(false, 'po.approve', 'employee:1', ['purchasing_approver'], [], true, false);
check(false, 'po.approve', 'employee:1', ['purchasing_approver'], [], true, true, false);
check(false, 'payment.override', 'employee:1', ['treasury'], []);
check(false, 'payment.release', 'employee:1', ['treasury'], ['unknown.duty' => 'employee:2']);
check(false, 'po.approve', 'employee:1', ['purchasing_approver'], ['po.approve' => 'employee:1']);
check(true, 'grn.confirm', 'employee:3', ['receiving'], ['po.approve' => 'employee:2']);
echo "PASS: {$passed}/{$passed} synthetic financial duty/SoD policy tests (pure PHP; not database-enforced)\n";
