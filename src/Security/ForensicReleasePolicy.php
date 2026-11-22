<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;

/** Pure policy for forensic case releases; authentication and persistence are external. */
final class ForensicReleasePolicy
{
    /** @param array<string,mixed> $request @param list<array<string,mixed>> $approvals */
    public function authorize(array $request, array $approvals, string $executor, int $now): array
    {
        foreach (['case_id', 'requester', 'tenant_id', 'from_id', 'through_id', 'expires_at', 'reason'] as $field) {
            if (!array_key_exists($field, $request)) {
                throw new DomainException('Incomplete forensic request');
            }
        }
        if (
            !is_string($request['case_id']) || !preg_match('/^[A-Za-z0-9_-]{8,80}$/D', $request['case_id']) ||
            !is_string($request['requester']) || $request['requester'] === '' ||
            !is_string($request['reason']) || trim($request['reason']) === '' ||
            !is_int($request['tenant_id']) || $request['tenant_id'] < 1 ||
            !is_int($request['from_id']) || $request['from_id'] < 1 ||
            !is_int($request['through_id']) || $request['through_id'] < $request['from_id'] ||
            !is_int($request['expires_at']) || $now >= $request['expires_at'] ||
            $request['expires_at'] - $now > 86400 || $executor === '' ||
            $executor === $request['requester']
        ) {
            throw new DomainException('Invalid, expired or self-executed forensic request');
        }
        $authorized = [];
        foreach ($approvals as $approval) {
            if (
                ($approval['case_id'] ?? null) !== $request['case_id'] ||
                ($approval['tenant_id'] ?? null) !== $request['tenant_id'] ||
                ($approval['from_id'] ?? null) !== $request['from_id'] ||
                ($approval['through_id'] ?? null) !== $request['through_id'] ||
                ($approval['expires_at'] ?? null) !== $request['expires_at'] ||
                ($approval['decision'] ?? null) !== 'approve' ||
                !in_array($approval['role'] ?? null, ['security', 'privacy'], true) ||
                !is_string($approval['actor'] ?? null) || $approval['actor'] === '' ||
                $approval['actor'] === $request['requester'] || $approval['actor'] === $executor ||
                !is_int($approval['approved_at'] ?? null) || $approval['approved_at'] > $now ||
                $approval['approved_at'] >= $request['expires_at']
            ) {
                continue;
            }
            $authorized[$approval['role']] = $approval['actor'];
        }
        if (
            !isset($authorized['security'], $authorized['privacy']) ||
            $authorized['security'] === $authorized['privacy']
        ) {
            throw new DomainException('Independent security and privacy approvals required');
        }
        return [
            'case_id' => $request['case_id'],
            'tenant_id' => $request['tenant_id'],
            'from_id' => $request['from_id'],
            'through_id' => $request['through_id'],
            'expires_at' => $request['expires_at'],
            'executor' => $executor,
            'security_approver' => $authorized['security'],
            'privacy_approver' => $authorized['privacy'],
        ];
    }
}
