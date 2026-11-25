<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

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
        if (str_contains($this->sql, 'public.fn_verify_employee_session')) {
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
