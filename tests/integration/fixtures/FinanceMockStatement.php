<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

final class FinanceMockStatement extends PDOStatement
{
    public function __construct(private FinanceMockPdo $db)
    {
    }
    public function execute(?array $params = null): bool
    {
        if (!$this->db->active) {
            throw new RuntimeException('Session verification outside transaction');
        }
        if (($params['token'] ?? '') !== str_repeat('a', 64) || (isset($params['csrf']) && $params['csrf'] !== str_repeat('b', 64))) {
            throw new RuntimeException('Wrong token hash');
        }
        return true;
    }
    public function fetch(int $mode = PDO::FETCH_DEFAULT, int $cursorOrientation = PDO::FETCH_ORI_NEXT, int $cursorOffset = 0): mixed
    {
        return $this->db->revoked ? false : ['employee_id' => 2, 'csrf_hash' => hash('sha256', str_repeat('b', 64))];
    }
}
