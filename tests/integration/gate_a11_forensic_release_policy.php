<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/ForensicReleasePolicy.php';

use AegisMaint\Security\ForensicReleasePolicy;

$policy = new ForensicReleasePolicy();
$now = 1795297000;
$request = ['case_id' => 'CASE-2026-001', 'requester' => 'requester', 'tenant_id' => 7, 'from_id' => 2, 'through_id' => 10, 'expires_at' => $now + 3600, 'reason' => 'Synthetic investigation'];
$approvals = [
    ['case_id' => $request['case_id'], 'tenant_id' => 7, 'from_id' => 2, 'through_id' => 10, 'expires_at' => $now + 3600, 'decision' => 'approve', 'role' => 'security', 'actor' => 'security-officer', 'approved_at' => $now - 10],
    ['case_id' => $request['case_id'], 'tenant_id' => 7, 'from_id' => 2, 'through_id' => 10, 'expires_at' => $now + 3600, 'decision' => 'approve', 'role' => 'privacy', 'actor' => 'privacy-officer', 'approved_at' => $now - 5],
];
$passed = 0;
function check(string $name, bool $allowed, array $request, array $approvals, string $executor = 'forensic-operator', ?int $time = null): void
{
    global $policy, $passed, $now;
    try {
        $result = $policy->authorize($request, $approvals, $executor, $time ?? $now);
        if (!$allowed || $result['tenant_id'] !== $request['tenant_id']) {
            throw new RuntimeException('Unexpected authorization');
        }
    } catch (DomainException $exception) {
        if ($allowed) {
            throw $exception;
        }
    }
    $passed++;
    echo "PASS: {$name}\n";
}
check('two independent scoped approvals', true, $request, $approvals);
check('missing privacy approval', false, $request, [$approvals[0]]);
check('same actor approving both', false, $request, [$approvals[0], array_replace($approvals[1], ['actor' => 'security-officer'])]);
check('requester approval rejected', false, $request, [$approvals[0], array_replace($approvals[1], ['actor' => 'requester'])]);
check('executor approval rejected', false, $request, [$approvals[0], array_replace($approvals[1], ['actor' => 'forensic-operator'])]);
check('wrong tenant approval rejected', false, $request, [$approvals[0], array_replace($approvals[1], ['tenant_id' => 8])]);
check('wrong audit range approval rejected', false, $request, [$approvals[0], array_replace($approvals[1], ['through_id' => 11])]);
check('wrong case approval rejected', false, $request, [$approvals[0], array_replace($approvals[1], ['case_id' => 'CASE-2026-002'])]);
check('expired request rejected', false, $request, $approvals, 'forensic-operator', $now + 3600);
check('self-execution rejected', false, $request, $approvals, 'requester');
check('denial is not approval', false, $request, [$approvals[0], array_replace($approvals[1], ['decision' => 'deny'])]);
check('blank justification rejected', false, array_replace($request, ['reason' => ' ']), $approvals);
check('excessive validity rejected', false, array_replace($request, ['expires_at' => $now + 90000]), $approvals);
check('future-dated approval rejected', false, $request, [$approvals[0], array_replace($approvals[1], ['approved_at' => $now + 10])]);
echo "RESULT: {$passed}/14 PASS (pure policy only; identities not authenticated here)\n";
