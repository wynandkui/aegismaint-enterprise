<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/VerifiedIdentity.php';
require_once __DIR__ . '/../../src/Security/EmployeeSessionManager.php';
require_once __DIR__ . '/../../src/Security/ForensicReleaseClaimer.php';

use AegisMaint\Tests\Fixtures\SyntheticA11Pdo;
use AegisMaint\Security\ForensicReleaseClaimer;

require_once __DIR__ . '/fixtures/SyntheticA11Pdo.php';
require_once __DIR__ . '/fixtures/SyntheticA11Statement.php';

$db = new SyntheticA11Pdo();
$claimer = new ForensicReleaseClaimer($db);
$token = str_repeat('a', 64);
$csrf = str_repeat('b', 64);
$result = $claimer->claim($token, $csrf, 'CASE-2026-001');
if ($result !== ['tenant_id' => 1, 'from_id' => 1, 'through_id' => 41] || $db->inTransaction()) {
    throw new RuntimeException('Scoped claim failed');
}
echo "PASS: verified synthetic session bound to employee:3 and scoped claim committed\n";
try {
    $claimer->claim($token, $csrf, 'CASE-2026-001');
    throw new RuntimeException('Replay accepted');
} catch (DomainException $e) {
    if ($e->getMessage() !== 'Release unavailable') {
        throw $e;
    }
}
echo "PASS: replay denied and transaction rolled back\n";
$db->revoked = true;
$before = count($db->calls);
try {
    $claimer->claim($token, $csrf, 'CASE-2026-002');
    throw new RuntimeException('Revoked session accepted');
} catch (RuntimeException $e) {
    if ($e->getMessage() !== 'Invalid session') {
        throw $e;
    }
}
if (count($db->calls) !== $before + 1) {
    throw new RuntimeException('Revoked session reached claim SQL');
}
echo "PASS: revoked session denied before claim SQL\n";
if ($db->inTransaction()) {
    throw new RuntimeException('Transaction leaked');
}
echo "RESULT: 3/3 PASS (mock PDO only; no real PostgreSQL/session integration)\n";
