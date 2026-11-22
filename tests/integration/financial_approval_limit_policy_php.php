<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/FinancialApprovalLimitPolicy.php';
use AegisMaint\Security\FinancialApprovalLimitPolicy;

$p = new FinancialApprovalLimitPolicy();
$limits = ['po.approve' => 100000, 'invoice.approve' => 50000, 'payment.release' => 10000];
$cases = [
    [true, 'po.approve', 100000, 'ZAR', true, true],
    [false, 'po.approve', 100001, 'ZAR', true, true],
    [false, 'po.approve', 0, 'ZAR', true, true],
    [false, 'po.approve', -1, 'ZAR', true, true],
    [false, 'po.approve', 1000, 'USD', true, true],
    [false, 'po.approve', 1000, 'ZAR', false, true],
    [false, 'po.approve', 1000, 'ZAR', true, false],
    [false, 'grn.confirm', 1000, 'ZAR', true, true],
    [true, 'invoice.approve', 50000, 'ZAR', true, true],
    [false, 'payment.release', 10001, 'ZAR', true, true],
];
foreach ($cases as $case) {
    [$allowed, $duty, $amount, $currency, $delegated, $budget] = $case;
    try {
        $p->authorize($duty, $amount, $currency, $limits, $delegated, $budget);
        if (!$allowed) {
            throw new RuntimeException('Forbidden financial limit accepted');
        }
    } catch (DomainException $e) {
        if ($allowed) {
            throw $e;
        }
    }
}
echo 'PASS: ' . count($cases) . '/' . count($cases) . " synthetic financial limit policy tests (pure PHP)\n";
