<?php

declare(strict_types=1);

foreach (['VerifiedIdentity','EmployeeSessionManager','FinancialDutyPolicy','FinancialApprovalLimitPolicy','FinancialDatabaseAuthorizer'] as $name) {
    require_once __DIR__ . '/../../src/Security/' . $name . '.php';
}
use AegisMaint\Tests\Fixtures\FinanceWriterDb;
use AegisMaint\Security\FinancialDatabaseAuthorizer;

require_once __DIR__ . '/fixtures/FinanceWriterDb.php';
require_once __DIR__ . '/fixtures/FinanceWriterStatement.php';

$db = new FinanceWriterDb();
$writer = new FinancialDatabaseAuthorizer($db);
$token = str_repeat('a', 64);
$csrf = str_repeat('b', 64);
if ($writer->approve($token, $csrf, 1, 8, 'po.approve') !== 'employee:2' || $db->inserts !== 1 || $db->commits !== 1) {
    throw new RuntimeException('Success path');
}
echo "PASS: session-bound approval inserts and commits\n";
$db->duplicate = true;
try {
    $writer->approve($token, $csrf, 1, 8, 'po.approve');
    throw new RuntimeException('Duplicate allowed');
} catch (DomainException $e) {
}
if ($db->rollbacks !== 1 || $db->inserts !== 1) {
    throw new RuntimeException('Duplicate rollback');
}
echo "PASS: duplicate duty denied before insert\n";
$db->duplicate = false;
$db->revoked = true;
try {
    $writer->approve($token, $csrf, 1, 8, 'po.approve');
    throw new RuntimeException('Revoked allowed');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
if ($db->rollbacks !== 2 || $db->inserts !== 1) {
    throw new RuntimeException('Revoked rollback');
}
echo "PASS: revoked session denied before insert\n";
$db->revoked = false;
$db->failInsert = true;
try {
    $writer->approve($token, $csrf, 1, 8, 'po.approve');
    throw new RuntimeException('Insert failure allowed');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Simulated write failure') {
        throw $e;
    }
}
if ($db->rollbacks !== 3 || $db->active) {
    throw new RuntimeException('Failed insert rollback');
}
echo "PASS: failed insert rolls back\nRESULT: 4/4 mock writer tests PASS\n";
