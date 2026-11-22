<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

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
