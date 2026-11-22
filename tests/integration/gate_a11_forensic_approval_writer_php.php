<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/VerifiedIdentity.php';
require_once __DIR__ . '/../../src/Security/EmployeeSessionManager.php';
require_once __DIR__ . '/../../src/Security/ForensicApprovalWriter.php';

use AegisMaint\Tests\Fixtures\ApprovalMockPdo;
use AegisMaint\Security\ForensicApprovalWriter;

require_once __DIR__ . '/fixtures/ApprovalMockPdo.php';
require_once __DIR__ . '/fixtures/ApprovalMockStatement.php';

$db = new ApprovalMockPdo();
$writer = new ForensicApprovalWriter($db);
$token = str_repeat('a', 64);
$csrf = str_repeat('b', 64);
$writer->approve($token, $csrf, 'CASE-2026-001', 'security');
if (count($db->approvals) !== 1 || $db->inTransaction()) {
    throw new RuntimeException('Valid approval not committed');
}
echo "PASS: authenticated synthetic employee identity used in same-transaction approval\n";
$before = count($db->calls);
try {
    $writer->approve($token, $csrf, 'CASE-2026-002', 'superuser');
    throw new RuntimeException('Unknown duty accepted');
} catch (DomainException $e) {
    if ($e->getMessage() !== 'Invalid forensic approval request') {
        throw $e;
    }
}
if (count($db->calls) !== $before) {
    throw new RuntimeException('Invalid duty touched database');
}
echo "PASS: invalid approval duty denied before database\n";
$db->revoked = true;
$before = count($db->calls);
try {
    $writer->approve($token, $csrf, 'CASE-2026-003', 'privacy');
    throw new RuntimeException('Revoked session accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
if (count($db->calls) !== $before + 1 || $db->inTransaction() || count($db->approvals) !== 1) {
    throw new RuntimeException('Revoked session reached approval INSERT');
}
echo "PASS: revoked session cannot submit approval; transaction rolled back\n";
echo "RESULT: 3/3 PASS (mock PDO only; no live restricted-login integration)\n";
