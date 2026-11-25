<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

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
        if (str_contains($this->sql, 'public.fn_verify_employee_session')) {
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
