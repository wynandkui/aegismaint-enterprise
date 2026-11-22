<?php

declare(strict_types=1);

foreach (['VerifiedIdentity','EmployeeSessionManager','FinancialDutyPolicy','FinancialApprovalLimitPolicy','FinancialDatabaseAuthorizer'] as $name) {
    require_once __DIR__ . '/../../src/Security/' . $name . '.php';
}
use AegisMaint\Security\FinancialDatabaseAuthorizer;

final class FinanceWriterDb extends PDO
{
    public bool $active = false;
    public bool $revoked = false;
    public bool $duplicate = false;
    public bool $failInsert = false;
    public int $commits = 0;
    public int $rollbacks = 0;
    public int $inserts = 0;
    public function __construct()
    {
    }
    public function beginTransaction(): bool
    {
        if ($this->active) {
            throw new RuntimeException('nested');
        } $this->active = true;
        return true;
    }
    public function inTransaction(): bool
    {
        return $this->active;
    }
    public function commit(): bool
    {
        $this->active = false;
        ++$this->commits;
        return true;
    }
    public function rollBack(): bool
    {
        $this->active = false;
        ++$this->rollbacks;
        return true;
    }
    public function prepare(string $query, array $options = []): PDOStatement|false
    {
        return new FinanceWriterStatement($this, $query);
    }
}
final class FinanceWriterStatement extends PDOStatement
{
    private array $params = [];
    public function __construct(private FinanceWriterDb $db, private string $sql)
    {
    }
    public function execute(?array $params = null): bool
    {
        if (!$this->db->active) {
            throw new RuntimeException('SQL outside transaction');
        }
        $this->params = $params ?? [];
        if (str_contains($this->sql, 'INSERT INTO finance_authorization_decisions')) {
            if ($this->db->failInsert) {
                throw new RuntimeException('Simulated write failure');
            }
            ++$this->db->inserts;
        }
        return true;
    }
    public function fetch(int $mode = PDO::FETCH_DEFAULT, int $cursorOrientation = PDO::FETCH_ORI_NEXT, int $cursorOffset = 0): mixed
    {
        if (str_contains($this->sql, 'UPDATE employee_sessions')) {
            return $this->db->revoked ? false : ['employee_id' => 2,'csrf_hash' => hash('sha256', str_repeat('b', 64))];
        }
        return false;
    }
    public function fetchAll(int $mode = PDO::FETCH_DEFAULT, mixed ...$args): array
    {
        if (str_contains($this->sql, 'FROM finance_authorization_cases')) {
            return [['amount_cents' => 5000,'currency' => 'ZAR','period_open' => 't','budget_available' => 't',
                'policy_id' => 9,'policy_enabled' => 't','max_amount_cents' => 10000,'granted_duty' => 'po.approve']];
        }
        if (str_contains($this->sql, 'FROM finance_authorization_decisions')) {
            return $this->db->duplicate ? [['duty' => 'po.approve','employee_id' => 2]] : [];
        }
        throw new RuntimeException('Unexpected query');
    }
    public function fetchColumn(int $column = 0): mixed
    {
        return 44;
    }
}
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
