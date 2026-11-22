<?php

declare(strict_types=1);

foreach (['VerifiedIdentity','EmployeeSessionManager','FinancialDutyPolicy','FinancialApprovalLimitPolicy','FinancialAuthorizationTransaction'] as $class) {
    require_once __DIR__ . '/../../src/Security/' . $class . '.php';
}
use AegisMaint\Tests\Fixtures\FinanceMockPdo;
use AegisMaint\Security\FinancialAuthorizationTransaction;

require_once __DIR__ . '/fixtures/FinanceMockPdo.php';
require_once __DIR__ . '/fixtures/FinanceMockStatement.php';

$db = new FinanceMockPdo();
$service = new FinancialAuthorizationTransaction($db);
$run = static fn(array $prior = [], array $roles = ['purchasing_approver'], int $amount = 50000, string $csrf = '') =>
    $service->check(str_repeat('a', 64), $csrf ?: str_repeat('b', 64), 'po.approve', $roles, $prior, true, true, true, $amount, 'ZAR', ['po.approve' => 100000], true, true);
if ($run(['vendor.create' => 'employee:1']) !== 'employee:2' || $db->commits !== 1 || $db->active) {
    throw new RuntimeException('Valid transaction failed');
}
echo "PASS: same-PDO session verification and policy commit\n";
try {
    $run(['vendor.create' => 'employee:2']);
    throw new RuntimeException('SoD accepted');
} catch (DomainException $e) {
}
if ($db->rollbacks !== 1) {
    throw new RuntimeException('SoD not rolled back');
}
echo "PASS: SoD rejection rolled back\n";
try {
    $run([], ['purchasing_approver'], 100001);
    throw new RuntimeException('Over-limit accepted');
} catch (DomainException $e) {
}
if ($db->rollbacks !== 2) {
    throw new RuntimeException('Limit not rolled back');
}
echo "PASS: limit rejection rolled back\n";
$db->revoked = true;
try {
    $run();
    throw new RuntimeException('Revoked accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
if ($db->rollbacks !== 3 || $db->active) {
    throw new RuntimeException('Revoked not rolled back');
}
echo "PASS: revoked session rejected before financial policy\n";
echo "RESULT: 4/4 PASS (mock only, no trusted finance database records)\n";
