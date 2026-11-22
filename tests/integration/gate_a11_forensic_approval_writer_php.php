<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/VerifiedIdentity.php';
require_once __DIR__ . '/../../src/Security/EmployeeSessionManager.php';
require_once __DIR__ . '/../../src/Security/ForensicApprovalWriter.php';

use AegisMaint\Security\ForensicApprovalWriter;

final class ApprovalMockPdo extends PDO
{
    public bool $inTx = false;
    public bool $revoked = false;
    public array $approvals = [];
    public array $calls = [];
    public function __construct()
    {
    }
    public function prepare(string $query, array $options = []): PDOStatement|false
    {
        return new ApprovalMockStatement($this, $query);
    }
    public function beginTransaction(): bool
    {
        $this->inTx = true;
        return true;
    }
    public function commit(): bool
    {
        $this->inTx = false;
        return true;
    }
    public function rollBack(): bool
    {
        $this->inTx = false;
        return true;
    }
    public function inTransaction(): bool
    {
        return $this->inTx;
    }
}
final class ApprovalMockStatement extends PDOStatement
{
    private array $params = [];
    public function __construct(private ApprovalMockPdo $db, private string $sql)
    {
    }
    public function execute(?array $params = null): bool
    {
        if (!$this->db->inTransaction()) {
            throw new RuntimeException('Statement outside transaction');
        }
        $this->params = $params ?? [];
        $this->db->calls[] = $this->sql;
        if (str_contains($this->sql, 'INSERT INTO public.a11_forensic_release_approvals')) {
            if (($this->params['approver'] ?? null) !== 'employee:3') {
                throw new RuntimeException('Actor spoofing');
            }
            $this->db->approvals[] = $this->params;
        }
        return true;
    }
    public function fetch(int $mode = PDO::FETCH_DEFAULT, int $cursorOrientation = PDO::FETCH_ORI_NEXT, int $cursorOffset = 0): mixed
    {
        return $this->db->revoked ? false : ['employee_id' => 3, 'csrf_hash' => hash('sha256', str_repeat('b', 64))];
    }
    public function rowCount(): int
    {
        return 1;
    }
}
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
