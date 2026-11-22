<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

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
