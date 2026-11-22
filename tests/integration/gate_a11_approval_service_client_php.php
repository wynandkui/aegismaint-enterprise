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
    public function __construct() {}
    public function beginTransaction(): bool { $this->active = true; return true; }
    public function inTransaction(): bool { return $this->active; }
    public function commit(): bool { $this->active = false; ++$this->commits; return true; }
    public function rollBack(): bool { $this->active = false; ++$this->rollbacks; return true; }
    public function prepare(string $query, array $options = []): PDOStatement|false
    {
        if (!str_contains($query, 'a11_submit_approval_authenticated')) throw new RuntimeException('Wrong SQL');
        return new ServiceMockStatement($this);
    }
}
final class ServiceMockStatement extends PDOStatement
{
    public function __construct(private ServiceMockPdo $db) {}
    public function execute(?array $params = null): bool
    {
        if (!$this->db->active) throw new RuntimeException('No transaction');
        $this->db->params = $params ?? [];
        if ($this->db->fail) throw new RuntimeException('Simulated revoked session');
        return true;
    }
}
$db = new ServiceMockPdo();
$client = new ForensicApprovalServiceClient($db);
$token = str_repeat('a', 64);
$csrf = str_repeat('b', 64);
$client->approve($token, $csrf, 'CASE-SVC-PHP-01', 'security');
if ($db->params['token_hash'] !== hash('sha256', $token)
    || $db->params['csrf_hash'] !== hash('sha256', $csrf)
    || $db->commits !== 1 || $db->active) throw new RuntimeException('Hash/commit mismatch');
echo "PASS: exact EmployeeSessionManager hashing and function-only SQL committed\n";
$before = $db->commits;
try { $client->approve($token, $csrf, 'CASE-SVC-PHP-02', 'admin'); throw new RuntimeException('Invalid duty accepted'); }
catch (DomainException $e) {}
if ($db->commits !== $before) throw new RuntimeException('Invalid duty committed');
echo "PASS: invalid duty denied before SQL\n";
$db->fail = true;
try { $client->approve($token, $csrf, 'CASE-SVC-PHP-03', 'privacy'); throw new RuntimeException('Failure accepted'); }
catch (RuntimeException $e) { if ($e->getMessage() !== 'Simulated revoked session') throw $e; }
if ($db->rollbacks !== 1 || $db->active) throw new RuntimeException('Failure did not roll back');
echo "PASS: function failure rolled back\n";
echo "RESULT: 3/3 PASS (mock PDO only)\n";
