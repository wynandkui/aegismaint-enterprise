<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

final class ServiceMockStatement extends PDOStatement
{
    public function __construct(private ServiceMockPdo $db)
    {
    }
    public function execute(?array $params = null): bool
    {
        if (!$this->db->active) {
            throw new RuntimeException('No transaction');
        }
        $this->db->params = $params ?? [];
        if ($this->db->fail) {
            throw new RuntimeException('Simulated revoked session');
        }
        return true;
    }
}
