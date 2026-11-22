<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/VerifiedIdentity.php';
require_once __DIR__ . '/../../src/Security/EmployeeSessionManager.php';
require_once __DIR__ . '/../../src/Security/AuditContextSigner.php';
require_once __DIR__ . '/../../src/Security/WorkOrderPolicy.php';
require_once __DIR__ . '/../../src/Persistence/WorkOrderRepository.php';
require_once __DIR__ . '/../../src/Domain/WorkOrderLifecycle.php';
require_once __DIR__ . '/../../src/Domain/WorkOrderWorkflowService.php';

use AegisMaint\Domain\WorkOrderWorkflowService;
use AegisMaint\Security\AuditContextSigner;

if (!function_exists('pcntl_fork')) {
    throw new RuntimeException('pcntl extension required for concurrency acceptance');
}
$fixture = json_decode(file_get_contents('/tmp/aegismaint_vs01_fixture.json'), true, 32, JSON_THROW_ON_ERROR);
$dsn = getenv('VS01_DSN') ?: 'pgsql:host=127.0.0.1;port=5432;dbname=aegismaint_vs01_test';
$user = getenv('VS01_DB_USER') ?: 'postgres';
$password = getenv('VS01_DB_PASSWORD') ?: '';
$children = [];
foreach ([1, 2] as $worker) {
    $pid = pcntl_fork();
    if ($pid === -1) {
        throw new RuntimeException('Could not fork');
    }
    if ($pid === 0) {
        try {
            $pdo = new PDO($dsn, $user, $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_EMULATE_PREPARES => false]);
            $service = new WorkOrderWorkflowService($pdo, new AuditContextSigner($fixture['secret'], 'vs01_key'));
            usleep(250000);
            $service->transition($fixture['token'], $fixture['csrf'], 1, 1, $fixture['race'], 'submitted', 'approved', 'vs01_race_00' . $worker);
            exit(0);
        } catch (Throwable) {
            exit(2);
        }
    }
    $children[] = $pid;
}
$codes = [];
foreach ($children as $pid) {
    pcntl_waitpid($pid, $status);
    $codes[] = pcntl_wexitstatus($status);
}
sort($codes);
if ($codes !== [0, 2]) {
    throw new RuntimeException('Expected one winner and one stale rejection, got ' . json_encode($codes));
}
$pdo = new PDO($dsn, $user, $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$statement = $pdo->prepare('SELECT count(*) FROM work_order_status_history WHERE work_order_id=:id AND new_status=:status');
$statement->execute(['id' => $fixture['race'], 'status' => 'approved']);
if ((int) $statement->fetchColumn() !== 1) {
    throw new RuntimeException('Concurrency generated duplicate/missing audit history');
}
echo "PASS: simultaneous transitions one winner, one stale rejection, one history record\n";
