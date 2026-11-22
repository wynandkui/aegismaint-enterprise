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

$dsn = getenv('VS01_DSN') ?: 'pgsql:host=127.0.0.1;port=5432;dbname=aegismaint_vs01_test';
$db = new PDO($dsn, getenv('VS01_DB_USER') ?: 'postgres', getenv('VS01_DB_PASSWORD') ?: '', [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_EMULATE_PREPARES => false,
]);
function assertVs(bool $condition, string $message): void
{
    if (!$condition) {
        throw new RuntimeException($message);
    }
    echo "PASS: {$message}\n";
}
function deniedVs(callable $action, string $message): void
{
    try {
        $action();
    } catch (Throwable) {
        echo "PASS: {$message}\n";
        return;
    }
    throw new RuntimeException('Unauthorized action accepted: ' . $message);
}
// Synthetic fixtures ONLY in a fresh, disposable test database.
assertVs($db->query('SELECT count(*) FROM tenants')->fetchColumn() == 0, 'disposable empty fixture database');
$db->exec("SET session_replication_role='replica'");
$db->exec("INSERT INTO tenants(code,name) VALUES('VS01-A','VS01 A'),('VS01-B','VS01 B')");
$db->exec("INSERT INTO properties(tenant_id,code,name) VALUES(1,'P1','Property 1'),(2,'P2','Property 2')");
$db->exec("INSERT INTO employee_accounts(login_name,password_hash) VALUES('vs01_manager','synthetic'),('vs01_tech','synthetic'),('vs01_other','synthetic')");
$db->exec("INSERT INTO employee_tenant_memberships(employee_id,tenant_id,role_name) VALUES(1,1,'manager'),(2,1,'technician'),(3,2,'manager')");
$db->exec("INSERT INTO employee_property_assignments(employee_id,tenant_id,property_id) VALUES(1,1,1),(2,1,1),(3,2,2)");
$db->exec("INSERT INTO locations(tenant_id,property_id,code,name,location_type) VALUES(1,1,'L1','Location 1','room'),(2,2,'L2','Location 2','room')");
$db->exec("INSERT INTO asset_categories(tenant_id,code,name) VALUES(1,'C1','Category 1'),(2,'C2','Category 2')");
$db->exec("INSERT INTO assets(tenant_id,property_id,location_id,category_id,asset_code,name,status) VALUES(1,1,1,1,'A1','Pump','active'),(2,2,2,2,'A2','Motor','active')");
$secret = str_repeat('K', 40);
$stmt = $db->prepare("INSERT INTO audit_signing_keys(key_name,secret) VALUES('vs01_key',decode(:hex,'hex'))");
$stmt->execute(['hex' => bin2hex($secret)]);
$token = str_repeat('a', 64);
$csrf = str_repeat('b', 64);
$stmt = $db->prepare("INSERT INTO employee_sessions(employee_id,token_hash,csrf_hash,expires_at,session_epoch) SELECT 1,:token,:csrf,clock_timestamp()+interval '30 minutes',session_epoch FROM employee_accounts WHERE id=1");
$stmt->execute(['token' => hash('sha256', $token), 'csrf' => hash('sha256', $csrf)]);
$db->exec("SET session_replication_role='origin'");
$workflow = new WorkOrderWorkflowService($db, new AuditContextSigner($secret, 'vs01_key'));
$request = $workflow->request($token, $csrf, 1, 1, 1, 'Repair pump', 'vs01_request_001');
assertVs($request > 0, 'asset to work request');
$order = $workflow->create($token, $csrf, 1, 1, $request, 'VS01-001', 'Repair pump', 'vs01_create_001');
assertVs($order > 0, 'request to draft work order');
deniedVs(fn () => $workflow->request($token, $csrf, 2, 2, 2, 'Cross tenant', 'vs01_denied_001'), 'cross-tenant asset request denied');
deniedVs(fn () => $workflow->create($token, $csrf, 2, 2, $request, 'VS01-002', 'Wrong scope', 'vs01_denied_002'), 'cross-property request linkage denied');
deniedVs(fn () => $workflow->transition($token, $csrf, 1, 1, $order, 'draft', 'closed', 'vs01_denied_003'), 'invalid PHP transition denied');
$workflow->transition($token, $csrf, 1, 1, $order, 'draft', 'submitted', 'vs01_transition_001');
assertVs($db->query("SELECT status FROM work_orders WHERE id={$order}")->fetchColumn() === 'submitted', 'signed transition persisted');
assertVs((int) $db->query("SELECT count(*) FROM work_order_status_history WHERE work_order_id={$order}")->fetchColumn() === 1, 'atomic status history inserted');
deniedVs(fn () => $workflow->transition($token, $csrf, 1, 1, $order, 'draft', 'submitted', 'vs01_denied_004'), 'stale transition denied');
$workflow->transition($token, $csrf, 1, 1, $order, 'submitted', 'approved', 'vs01_transition_002');
$workflow->assign($token, $csrf, 1, 1, $order, 2, 'vs01_assign_001');
assertVs((int) $db->query("SELECT count(*) FROM work_order_assignments WHERE work_order_id={$order} AND revoked_at IS NULL")->fetchColumn() === 1, 'technician assignment persisted');
$workflow->transition($token, $csrf, 1, 1, $order, 'approved', 'assigned', 'vs01_transition_003');
assertVs($db->query("SELECT status FROM work_orders WHERE id={$order}")->fetchColumn() === 'assigned', 'assigned state persisted');
// Separate order for the concurrency race, prepared in submitted state.
$second = $workflow->request($token, $csrf, 1, 1, 1, 'Race request', 'vs01_request_002');
$race = $workflow->create($token, $csrf, 1, 1, $second, 'VS01-RACE', 'Race order', 'vs01_create_002');
$workflow->transition($token, $csrf, 1, 1, $race, 'draft', 'submitted', 'vs01_transition_004');
file_put_contents('/tmp/aegismaint_vs01_fixture.json', json_encode(['race' => $race, 'token' => $token, 'csrf' => $csrf, 'secret' => $secret], JSON_THROW_ON_ERROR));
echo "RESULT: workflow acceptance PASS (synthetic disposable database)\n";
