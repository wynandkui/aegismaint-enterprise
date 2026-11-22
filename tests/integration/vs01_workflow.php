<?php

declare(strict_types=1);

// Buffer test diagnostics so controller response headers remain writable in CLI.
ob_start();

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
$techToken = str_repeat('c', 64);
$techCsrf = str_repeat('d', 64);
$stmt = $db->prepare("INSERT INTO employee_sessions(employee_id,token_hash,csrf_hash,expires_at,session_epoch) SELECT 2,:token,:csrf,clock_timestamp()+interval '30 minutes',session_epoch FROM employee_accounts WHERE id=2");
$stmt->execute(['token' => hash('sha256', $techToken), 'csrf' => hash('sha256', $techCsrf)]);
$db->exec("SET session_replication_role='origin'");
$workflow = new WorkOrderWorkflowService($db, new AuditContextSigner($secret, 'vs01_key'));
// AUD-002-N4: exhaustive transition parity against the authoritative SQL function.
$expectedEdges = [
    'draft' => ['submitted', 'cancelled'],
    'submitted' => ['approved', 'rejected', 'cancelled'],
    'approved' => ['assigned', 'cancelled'],
    'assigned' => ['in_progress', 'on_hold', 'cancelled'],
    'in_progress' => ['on_hold', 'completed', 'cancelled'],
    'on_hold' => ['in_progress', 'cancelled'],
    'completed' => ['verified', 'reopened'],
    'verified' => ['closed', 'reopened'],
    'reopened' => ['assigned', 'cancelled'],
    'closed' => [], 'rejected' => [], 'cancelled' => [],
];
$lifecycle = new \AegisMaint\Domain\WorkOrderLifecycle($db);
$edgeQuery = $db->prepare('SELECT public.fn_vs01_transition_allowed(:source,:destination)');
foreach ($expectedEdges as $source => $allowed) {
    foreach (array_keys($expectedEdges) as $destination) {
        $edgeQuery->execute(['source' => $source, 'destination' => $destination]);
        $sqlAllows = in_array($edgeQuery->fetchColumn(), [true, 't', '1', 1], true);
        assertVs(
            $sqlAllows === in_array($destination, $allowed, true),
            "SQL transition contract {$source} -> {$destination}"
        );
        try {
            $lifecycle->requireTransition($source, $destination);
            $phpAllows = true;
        } catch (DomainException) {
            $phpAllows = false;
        }
        if ($phpAllows !== $sqlAllows) {
            throw new RuntimeException("PHP/SQL transition parity mismatch {$source} -> {$destination}");
        }
    }
}
assertVs(true, 'PHP and PostgreSQL transition parity across 144 state pairs');
// WorkOrderPolicy delegates authorization to the same SQL function as DB triggers.
$policy = new \AegisMaint\Security\WorkOrderPolicy($db);
$db->beginTransaction();
try {
    foreach (['request.create', 'work_order.create', 'work_order.assign', 'work_order.transition'] as $action) {
        $sqlPermission = $db->prepare('SELECT public.fn_vs01_property_permission(2,1,1,:action)');
        $sqlPermission->execute(['action' => $action]);
        $sqlAllows = in_array($sqlPermission->fetchColumn(), [true, 't', '1', 1], true);
        try {
            $policy->requirePermission(2, 1, 1, $action);
            $phpAllows = true;
        } catch (RuntimeException) {
            $phpAllows = false;
        }
        if ($sqlAllows !== $phpAllows) {
            throw new RuntimeException("PHP/SQL permission parity mismatch: {$action}");
        }
    }
} finally {
    $db->rollBack();
}
assertVs(true, 'WorkOrderPolicy and SQL property-permission parity');
// The foundation TenantAuthorizer overlaps on work_order.create; verify
// the common permission for both available fixture roles. Its other actions
// are intentionally not equivalent to the property-scoped VS-01 actions.
require_once __DIR__ . '/../../src/Security/TenantAuthorizer.php';
$tenantAuthorizer = new \AegisMaint\Security\TenantAuthorizer($db);
foreach ([1, 2] as $employee) {
    $sqlPermission = $db->prepare('SELECT public.fn_vs01_property_permission(:employee,1,1,:action)');
    $sqlPermission->execute(['employee' => $employee, 'action' => 'work_order.create']);
    $sqlAllows = in_array($sqlPermission->fetchColumn(), [true, 't', '1', 1], true);
    try {
        $tenantAuthorizer->requirePermission(
            \AegisMaint\Security\VerifiedIdentity::fromVerifiedPassword($employee, true),
            1,
            'work_order.create'
        );
        $phpAllows = true;
    } catch (RuntimeException) {
        $phpAllows = false;
    }
    if ($sqlAllows !== $phpAllows) {
        throw new RuntimeException("TenantAuthorizer/SQL work_order.create mismatch employee {$employee}");
    }
}
assertVs(true, 'foundation tenant authorizer work_order.create parity for manager and technician');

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
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $order, 'approved', 'assigned', 'vs01_role_denied_009'), 'technician cannot authorize assignment transition');
$workflow->assign($token, $csrf, 1, 1, $order, 2, 'vs01_assign_001');
assertVs((int) $db->query("SELECT count(*) FROM work_order_assignments WHERE work_order_id={$order} AND revoked_at IS NULL")->fetchColumn() === 1, 'technician assignment persisted');
$workflow->transition($token, $csrf, 1, 1, $order, 'approved', 'assigned', 'vs01_transition_003');
assertVs($db->query("SELECT status FROM work_orders WHERE id={$order}")->fetchColumn() === 'assigned', 'assigned state persisted');
function deniedSql42501(callable $action, string $label): void
{
    try {
        $action();
    } catch (PDOException $error) {
        if ($error->getCode() !== '42501') {
            throw new RuntimeException('Expected SQLSTATE 42501 for ' . $label . ', got ' . $error->getCode(), 0, $error);
        }
        echo "PASS: {$label} SQLSTATE 42501\n";
        return;
    }
    throw new RuntimeException('Role denial not enforced by database: ' . $label);
}
// Each denial uses an allowed state-machine edge, so the database role guard
// (rather than PHP's generic invalid-transition check) must reject it.
deniedSql42501(fn () => $workflow->transition($token, $csrf, 1, 1, $order, 'assigned', 'in_progress', 'vs01_role_denied_001'), 'unassigned manager cannot start work');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $order, 'assigned', 'cancelled', 'vs01_role_denied_010'), 'technician cannot cancel assigned work');
$workflow->transition($techToken, $techCsrf, 1, 1, $order, 'assigned', 'in_progress', 'vs01_tech_start_001');
deniedSql42501(fn () => $workflow->transition($token, $csrf, 1, 1, $order, 'in_progress', 'completed', 'vs01_role_denied_002'), 'unassigned manager cannot complete work');
$workflow->transition($techToken, $techCsrf, 1, 1, $order, 'in_progress', 'completed', 'vs01_tech_complete_001');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $order, 'completed', 'verified', 'vs01_role_denied_003'), 'technician cannot verify work');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $order, 'completed', 'reopened', 'vs01_role_denied_011'), 'technician cannot reopen completed work');
$workflow->transition($token, $csrf, 1, 1, $order, 'completed', 'verified', 'vs01_manager_verify_001');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $order, 'verified', 'closed', 'vs01_role_denied_004'), 'technician cannot close work');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $order, 'verified', 'reopened', 'vs01_role_denied_012'), 'technician cannot reopen verified work');
$workflow->transition($token, $csrf, 1, 1, $order, 'verified', 'closed', 'vs01_manager_close_001');
assertVs($db->query("SELECT status FROM work_orders WHERE id={$order}")->fetchColumn() === 'closed', 'full lifecycle reaches closed with technician session');
assertVs((int) $db->query("SELECT count(*) FROM work_order_status_history WHERE work_order_id={$order}")->fetchColumn() === 7, 'full lifecycle has exactly seven signed transitions');

// Separate order for the concurrency race, prepared in submitted state.
$second = $workflow->request($token, $csrf, 1, 1, 1, 'Race request', 'vs01_request_002');
$race = $workflow->create($token, $csrf, 1, 1, $second, 'VS01-RACE', 'Race order', 'vs01_create_002');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $race, 'draft', 'submitted', 'vs01_role_denied_005'), 'technician cannot submit draft');
$workflow->transition($token, $csrf, 1, 1, $race, 'draft', 'submitted', 'vs01_transition_004');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $race, 'submitted', 'approved', 'vs01_role_denied_006'), 'technician cannot approve work');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $race, 'submitted', 'rejected', 'vs01_role_denied_007'), 'technician cannot reject work');
deniedSql42501(fn () => $workflow->transition($techToken, $techCsrf, 1, 1, $race, 'submitted', 'cancelled', 'vs01_role_denied_008'), 'technician cannot cancel work');
// Direct SQL tests the database trigger, bypassing PHP transition validation.
$db->beginTransaction();
try {
    $tx = (string) $db->query('SELECT txid_current()')->fetchColumn();
    $signed = (new AuditContextSigner($secret, 'vs01_key'))->sign('employee:1', 1, 'vs01_direct_invalid_001', $tx);
    foreach (
        ['actor_ref' => $signed['actor'], 'tenant_id' => $signed['tenant'],
        'request_id' => $signed['request'], 'key_name' => $signed['key'],
        'signature' => $signed['signature']] as $setting => $value
    ) {
        $config = $db->prepare('SELECT set_config(:name,:value,true)');
        $config->execute(['name' => 'aegismaint.' . $setting, 'value' => $value]);
    }
    deniedSql42501(
        fn () => $db->exec("UPDATE work_orders SET status='closed' WHERE id={$race}"),
        'signed direct SQL invalid submitted-to-closed transition denied'
    );
} finally {
    if ($db->inTransaction()) {
        $db->rollBack();
    }
}
assertVs(
    $db->query("SELECT status FROM work_orders WHERE id={$race}")->fetchColumn() === 'submitted',
    'invalid direct SQL transition preserved submitted status'
);

// AUD-002-N5: even valid signed transactions cannot mutate intake or delete requests.
// Work-order creation above proves the permitted one-time NULL -> order link.
foreach (
    [
    ['sql' => "UPDATE work_requests SET title='Tampered' WHERE id={$request}",
        'label' => 'signed request title tampering denied'],
    ['sql' => "UPDATE work_requests SET work_order_id=NULL WHERE id={$request}",
        'label' => 'signed request unlink denied'],
    ['sql' => "UPDATE work_requests SET work_order_id={$race} WHERE id={$request}",
        'label' => 'signed request relink denied'],
    ['sql' => "DELETE FROM work_requests WHERE id={$request}",
        'label' => 'signed request deletion denied'],
    ] as $case
) {
    $db->beginTransaction();
    try {
        $tx = (string) $db->query('SELECT txid_current()')->fetchColumn();
        $signed = (new AuditContextSigner($secret, 'vs01_key'))->sign(
            'employee:1',
            1,
            'vs01_request_immutability_001',
            $tx
        );
        foreach (
            ['actor_ref' => $signed['actor'], 'tenant_id' => $signed['tenant'],
            'request_id' => $signed['request'], 'key_name' => $signed['key'],
            'signature' => $signed['signature']] as $setting => $value
        ) {
            $config = $db->prepare('SELECT set_config(:name,:value,true)');
            $config->execute(['name' => 'aegismaint.' . $setting, 'value' => $value]);
        }
        deniedSql42501(fn () => $db->exec($case['sql']), $case['label']);
    } finally {
        if ($db->inTransaction()) {
            $db->rollBack();
        }
    }
}
assertVs(
    $db->query("SELECT title FROM work_requests WHERE id={$request}")->fetchColumn() === 'Repair pump'
    && (int) $db->query("SELECT work_order_id FROM work_requests WHERE id={$request}")->fetchColumn() === $order,
    'request intake and original order link preserved after tamper attempts'
);

// Real controller + real synthetic employee sessions + PostgreSQL role guard.
// Use a separate order so the concurrency race fixture stays submitted.
$httpRequest = $workflow->request($token, $csrf, 1, 1, 1, 'HTTP acceptance request', 'vs01_http_request_001');
$httpOrder = $workflow->create($token, $csrf, 1, 1, $httpRequest, 'VS01-HTTP', 'HTTP acceptance', 'vs01_http_create_001');
$workflow->transition($token, $csrf, 1, 1, $httpOrder, 'draft', 'submitted', 'vs01_http_submit_001');
require_once __DIR__ . '/../../src/Http/WorkOrderController.php';
$controller = new \AegisMaint\Http\WorkOrderController($workflow);
$headers = [
    'HTTPS' => 'on', 'HTTP_HOST' => 'cmms.example', 'HTTP_ORIGIN' => 'https://cmms.example',
    'CONTENT_TYPE' => 'application/json', 'REQUEST_METHOD' => 'POST',
    'HTTP_X_CSRF_TOKEN' => $techCsrf, 'HTTP_X_REQUEST_ID' => 'vs01_http_denied_001',
];
$payload = json_encode([
    'tenant_id' => 1, 'property_id' => 1, 'work_order_id' => $httpOrder,
    'expected_status' => 'submitted', 'next_status' => 'approved',
], JSON_THROW_ON_ERROR);
http_response_code(200);
ob_start();
$controller->dispatch('/api/work-orders/transition', $headers, ['__Host-aegismaint' => $techToken], $payload);
$deniedBody = json_decode((string) ob_get_clean(), true, 32, JSON_THROW_ON_ERROR);
assertVs(
    http_response_code() === 403 && ($deniedBody['error'] ?? '') === 'Work order operation denied',
    'controller denies technician approval with real PostgreSQL guard'
);
assertVs(
    $db->query("SELECT status FROM work_orders WHERE id={$httpOrder}")->fetchColumn() === 'submitted',
    'controller denial preserves work order state'
);
$headers['HTTP_X_CSRF_TOKEN'] = $csrf;
$headers['HTTP_X_REQUEST_ID'] = 'vs01_http_allowed_001';
http_response_code(200);
ob_start();
$controller->dispatch('/api/work-orders/transition', $headers, ['__Host-aegismaint' => $token], $payload);
$allowedBody = json_decode((string) ob_get_clean(), true, 32, JSON_THROW_ON_ERROR);
assertVs(
    http_response_code() === 200 && ($allowedBody['data']['accepted'] ?? false) === true,
    'controller accepts manager approval with real PostgreSQL guard'
);
assertVs(
    $db->query("SELECT status FROM work_orders WHERE id={$httpOrder}")->fetchColumn() === 'approved',
    'controller approval persists approved status'
);
file_put_contents('/tmp/aegismaint_vs01_fixture.json', json_encode(['race' => $race, 'token' => $token, 'csrf' => $csrf, 'secret' => $secret], JSON_THROW_ON_ERROR));
echo "RESULT: workflow acceptance PASS (synthetic disposable database)\n";
