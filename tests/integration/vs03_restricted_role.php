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

$fixture = json_decode((string) file_get_contents('/tmp/aegismaint_vs01_fixture.json'), true, 32, JSON_THROW_ON_ERROR);
$dsn = getenv('VS01_DSN') ?: throw new RuntimeException('Disposable DSN required');
$db = new PDO($dsn, 'vs03_runtime', 'vs03_synthetic_ci_only', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_EMULATE_PREPARES => false]);
if ($db->query('SELECT current_user')->fetchColumn() !== 'vs03_runtime') {
    throw new RuntimeException('Not using restricted LOGIN role');
}
echo "PASS: real restricted PostgreSQL LOGIN\n";
function denied(callable $callback, string $name): void
{
    try {
        $callback();
    } catch (PDOException $error) {
        if ($error->getCode() !== '42501') {
            throw new RuntimeException('Unexpected rejection for ' . $name . ': ' . $error->getCode(), 0, $error);
        }
        echo "PASS: {$name} denied\n";
        return;
    }
    throw new RuntimeException('Unexpected permission granted: ' . $name);
}
denied(fn () => $db->query('SELECT secret FROM audit_signing_keys'), 'signing-key SELECT');
denied(fn () => $db->query('SELECT token_hash FROM employee_sessions'), 'session token hash SELECT');
denied(fn () => $db->query('SELECT csrf_hash FROM employee_sessions'), 'session CSRF hash SELECT');
denied(fn () => $db->exec('UPDATE employee_sessions SET last_seen_at=clock_timestamp()'), 'direct session timestamp UPDATE');
denied(fn () => $db->exec("UPDATE audit_events SET actor_ref='forged'"), 'audit-event modification');
denied(fn () => $db->exec("DELETE FROM work_order_status_history"), 'history deletion');
denied(fn () => $db->exec('CREATE TABLE vs03_escalation_test(id int)'), 'schema CREATE');
denied(fn () => $db->exec('ALTER ROLE vs03_runtime SUPERUSER'), 'role escalation');
$service = new WorkOrderWorkflowService($db, new AuditContextSigner($fixture['secret'], 'vs01_key'));
$request = $service->request($fixture['token'], $fixture['csrf'], 1, 1, 1, 'Restricted login request', 'vs03_request_001');
if ($request < 1) {
    throw new RuntimeException('Restricted request failed');
}
echo "PASS: signed request created with restricted LOGIN\n";
$order = $service->create($fixture['token'], $fixture['csrf'], 1, 1, $request, 'VS03-001', 'Restricted work order', 'vs03_create_001');
if ($order < 1) {
    throw new RuntimeException('Restricted order failed');
}
$service->transition($fixture['token'], $fixture['csrf'], 1, 1, $order, 'draft', 'submitted', 'vs03_transition_001');
if ($db->query("SELECT status FROM work_orders WHERE id={$order}")->fetchColumn() !== 'submitted') {
    throw new RuntimeException('Restricted transition failed');
}
echo "PASS: signed work order and transition with restricted LOGIN\n";
try {
    $service->request($fixture['token'], $fixture['csrf'], 2, 2, 2, 'Cross-tenant', 'vs03_denied_001');
    throw new RuntimeException('Cross-tenant request unexpectedly accepted');
} catch (PDOException | DomainException | RuntimeException $error) {
    if ($error->getMessage() === 'Cross-tenant request unexpectedly accepted') {
        throw $error;
    }
}
echo "PASS: cross-tenant workflow rejected\n";
