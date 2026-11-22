<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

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
