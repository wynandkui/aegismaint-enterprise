<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/VerifiedIdentity.php';
require_once __DIR__ . '/../../src/Security/EmployeeSessionManager.php';
require_once __DIR__ . '/../../src/Security/ForensicReleaseClaimer.php';

use AegisMaint\Security\ForensicReleaseClaimer;

final class SyntheticA11Pdo extends PDO
{
    public bool $inTx = false;
    public bool $released = false;
    public bool $revoked = false;
    public array $calls = [];
    public function __construct()
    {
    }
    public function prepare(string $query, array $options = []): PDOStatement|false
    {
        return new SyntheticA11Statement($this, $query);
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
final class SyntheticA11Statement extends PDOStatement
{
    private array $params = [];
    public function __construct(private SyntheticA11Pdo $db, private string $sql)
    {
    }
    public function execute(?array $params = null): bool
    {
        $this->params = $params ?? [];
        if (!$this->db->inTransaction()) {
            throw new RuntimeException('Session verification or claim executed outside transaction');
        }
        $this->db->calls[] = ['sql' => $this->sql, 'params' => $this->params];
        return true;
    }
    public function fetch(int $mode = PDO::FETCH_DEFAULT, int $cursorOrientation = PDO::FETCH_ORI_NEXT, int $cursorOffset = 0): mixed
    {
        if (str_contains($this->sql, 'UPDATE employee_sessions')) {
            return $this->db->revoked ? false : ['employee_id' => 3, 'csrf_hash' => hash('sha256', str_repeat('b', 64))];
        }
        if ($this->db->released) {
            return false;
        }
        if (($this->params['executor'] ?? '') !== 'employee:3') {
            throw new RuntimeException('Executor spoofing');
        }
        $this->db->released = true;
        return ['tenant_id' => 1, 'from_id' => 1, 'through_id' => 41];
    }
}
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
