<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/ForensicApprovalServiceClient.php';
use AegisMaint\Security\ForensicApprovalServiceClient;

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
$db = new ServiceMockPdo();
$client = new ForensicApprovalServiceClient($db);
foreach ([['CASE-SVC-PHP-01', 'security'], ['CASE-SVC-PHP-02', 'privacy']] as [$case, $duty]) {
    try {
        $client->approve(str_repeat('a', 64), str_repeat('b', 64), $case, $duty);
        throw new RuntimeException('Unsafe credential submission accepted');
    } catch (DomainException $e) {
        if ($e->getMessage() !== 'Approval service disabled pending credential redesign') {
            throw $e;
        }
    }
}
if ($db->active || $db->commits || $db->rollbacks || $db->params) {
    throw new RuntimeException('Disabled service touched database');
}
echo "PASS: unsafe session-hash approval interface is fail-closed for both duties\n";
echo "PASS: disabled approval client performs no SQL or transaction\n";
echo "RESULT: 2/2 PASS (mock PDO; live service remains disabled)\n";
