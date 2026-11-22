<?php

declare(strict_types=1);

namespace AegisMaint\Tests\Fixtures;

use PDO;
use PDOStatement;
use RuntimeException;

final class ServiceMockPdo extends PDO
{
    public bool $active = false;
    public bool $fail = false;
    public array $params = [];
    public int $commits = 0;
    public int $rollbacks = 0;
    public function __construct()
    {
    }
    public function beginTransaction(): bool
    {
        $this->active = true;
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
        if (!str_contains($query, 'a11_submit_approval_authenticated')) {
            throw new RuntimeException('Wrong SQL');
        }
        return new ServiceMockStatement($this);
    }
}
