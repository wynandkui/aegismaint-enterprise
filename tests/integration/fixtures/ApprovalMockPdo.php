<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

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
