<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/InvalidSessionException.php';
require_once __DIR__ . '/../../src/Http/WorkOrderController.php';
require_once __DIR__ . '/../../src/Domain/WorkOrderWorkflowService.php';

use AegisMaint\Http\WorkOrderController;

// Prevent CLI diagnostic output from locking HTTP status headers.
ob_start();

$controller = (new ReflectionClass(WorkOrderController::class))->newInstanceWithoutConstructor();
$cases = [
    ['HTTPS' => 'off', 'HTTP_HOST' => 'cmms.example', 'HTTP_ORIGIN' => 'https://cmms.example', 'CONTENT_TYPE' => 'application/json'],
    ['HTTPS' => 'on', 'HTTP_HOST' => 'cmms.example', 'HTTP_ORIGIN' => 'https://attacker.example', 'CONTENT_TYPE' => 'application/json'],
    ['HTTPS' => 'on', 'HTTP_HOST' => 'cmms.example', 'HTTP_ORIGIN' => 'http://cmms.example', 'CONTENT_TYPE' => 'application/json'],
    ['HTTPS' => 'on', 'HTTP_HOST' => 'cmms.example', 'CONTENT_TYPE' => 'application/json'],
    ['HTTPS' => 'on', 'HTTP_HOST' => 'cmms.example', 'HTTP_ORIGIN' => 'https://cmms.example', 'CONTENT_TYPE' => 'text/plain'],
];
foreach ($cases as $index => $case) {
    $case['REQUEST_METHOD'] = 'POST';
    http_response_code(200);
    ob_start();
    $controller->dispatch('/api/work-requests', $case, [], '{}');
    $result = json_decode((string) ob_get_clean(), true);
    if (http_response_code() !== 403 || ($result['error'] ?? '') !== 'Request denied') {
        throw new RuntimeException('Cross-origin write protection case ' . $index . ' failed');
    }
}
echo "PASS: VS-02 HTTPS, origin and content-type negative tests (5)\n";

// AUD-002-N7: classify malformed JSON as 422 and unexpected application faults
// as 500. This synthetic uninitialized workflow never accesses a database.
$fakeWorkflow = (new ReflectionClass(\AegisMaint\Domain\WorkOrderWorkflowService::class))
    ->newInstanceWithoutConstructor();
$classifiedController = new WorkOrderController($fakeWorkflow);
$validHeaders = [
    'HTTPS' => 'on', 'HTTP_HOST' => 'cmms.example',
    'HTTP_ORIGIN' => 'https://cmms.example', 'CONTENT_TYPE' => 'application/json',
    'REQUEST_METHOD' => 'POST', 'HTTP_X_REQUEST_ID' => 'vs02_n7_synthetic_001',
];
$logPath = tempnam(sys_get_temp_dir(), 'aegis_n7_');
if ($logPath === false) {
    throw new RuntimeException('Cannot allocate test log');
}
$originalLog = ini_get('error_log');
$originalErrors = ini_get('log_errors');
try {
    ini_set('log_errors', '1');
    ini_set('error_log', $logPath);
    foreach (
        [
        ['body' => '{broken', 'status' => 422, 'error' => 'Invalid work order data',
            'class' => 'JsonException'],
        ['body' => '{}', 'status' => 422, 'error' => 'Invalid work order data',
            'class' => 'AegisMaint\Domain\InvalidWorkOrderDataException'],
        ['body' => '{"tenant_id":1,"property_id":1,"asset_id":1,"title":"Test"}',
            'status' => 500, 'error' => 'Internal server error', 'class' => 'Error'],
        ] as $case
    ) {
        http_response_code(200);
        ob_start();
        $classifiedController->dispatch('/api/work-requests', $validHeaders, [], $case['body']);
        $result = json_decode((string) ob_get_clean(), true, 32, JSON_THROW_ON_ERROR);
        if (http_response_code() !== $case['status'] || ($result['error'] ?? '') !== $case['error']) {
            throw new RuntimeException('Incorrect controller error classification for ' . $case['class'] . ': got ' . http_response_code() . ' ' . json_encode($result));
        }
        $log = (string) file_get_contents($logPath);
        if (
            !str_contains($log, 'exception=' . $case['class'])
            || !str_contains($log, 'status=' . $case['status'])
        ) {
            throw new RuntimeException('Safe operational error class not logged');
        }
    }
    $log = (string) file_get_contents($logPath);
    if (str_contains($log, 'broken') || str_contains($log, 'asset_id') || str_contains($log, 'title')) {
        throw new RuntimeException('Sensitive payload appeared in operational log');
    }
} finally {
    ini_set('error_log', $originalLog === false ? '' : $originalLog);
    ini_set('log_errors', $originalErrors === false ? '0' : $originalErrors);
    unlink($logPath);
}
echo "PASS: VS-02 controller 403/422/500 classification and sanitized exception logging (3)\n";

// Verify valid identifiers are parsed exactly, without database or workflow I/O.
$parseIdentifier = (new ReflectionClass(WorkOrderController::class))->getMethod('positiveIdentifier');
foreach ([1, 2, 37, PHP_INT_MAX] as $value) {
    if (
        $parseIdentifier->invoke(null, $value, 'test') !== $value
        || $parseIdentifier->invoke(null, (string) $value, 'test') !== $value
    ) {
        throw new RuntimeException('Valid identifier changed during parsing');
    }
}
if ($parseIdentifier->invoke(null, (string) PHP_INT_MAX, 'test') !== PHP_INT_MAX) {
    throw new RuntimeException('Maximum valid identifier rejected');
}
echo "PASS: positive integer and canonical decimal-string identifiers preserve exact values\n";

// Strict work-order identifier regression: only positive, in-range integers or
// canonical decimal integer strings are accepted. No unsafe casts are allowed.
$overflow = (string) ((int) 0 - 1);
if (PHP_INT_MAX === 9223372036854775807) {
    $overflow = '9223372036854775808';
} else {
    $overflow = '2147483648';
}
$identifierCases = [
    ['/api/work-requests', ['tenant_id' => 1, 'property_id' => 1, 'asset_id' => '2abc', 'title' => 'Test']],
    ['/api/work-orders/create', ['tenant_id' => 1, 'property_id' => 1, 'request_id' => 1.5, 'number' => 'WO-1', 'title' => 'Test']],
    ['/api/work-orders/assign', ['tenant_id' => 1, 'property_id' => 1, 'work_order_id' => true, 'employee_id' => 2]],
    ['/api/work-orders/assign', ['tenant_id' => 1, 'property_id' => 1, 'work_order_id' => 1, 'employee_id' => $overflow]],
    ['/api/work-orders/transition', ['tenant_id' => 1, 'property_id' => 1, 'work_order_id' => 0, 'expected_status' => 'draft', 'next_status' => 'submitted']],
    ['/api/work-orders/transition', ['tenant_id' => $overflow, 'property_id' => 1, 'work_order_id' => 1, 'expected_status' => 'draft', 'next_status' => 'submitted']],
    ['/api/work-orders/transition', ['tenant_id' => 1, 'property_id' => '01', 'work_order_id' => 1, 'expected_status' => 'draft', 'next_status' => 'submitted']],
    ['/api/work-orders/transition', '{"tenant_id":1,"property_id":1,"work_order_id":1.0,"expected_status":"draft","next_status":"submitted"}'],
];
foreach ($identifierCases as $index => [$path, $payload]) {
    http_response_code(200);
    ob_start();
    $body = is_string($payload) ? $payload : json_encode($payload, JSON_THROW_ON_ERROR);
    $classifiedController->dispatch($path, $validHeaders, [], $body);
    $result = json_decode((string) ob_get_clean(), true, 32, JSON_THROW_ON_ERROR);
    if (http_response_code() !== 422 || ($result['error'] ?? '') !== 'Invalid work order data') {
        throw new RuntimeException('Malformed work-order identifier case ' . $index . ' was not rejected as 422');
    }
}
echo "PASS: strict work-order identifier validation rejects malformed, zero, fractional, boolean and overflow IDs\n";

// AUD-002-N7: classify SQLSTATE by machine-readable code, not message strings.
$statusMethod = (new ReflectionClass(WorkOrderController::class))->getMethod('errorStatus');
foreach (
    [
        ['42501', 403], ['23505', 409], ['23503', 409], ['23502', 422], ['23514', 422],
        ['40001', 409], ['40P01', 409], ['22001', 422],
        ['22P02', 422], ['08006', 500], ['42P01', 500],
    ] as [$sqlstate, $expected]
) {
    $exception = new PDOException('synthetic SQL failure');
    $exception->errorInfo = [$sqlstate, null, null];
    if ($statusMethod->invoke(null, $exception) !== $expected) {
        throw new RuntimeException('SQLSTATE classification regression: ' . $sqlstate);
    }
}
if ($statusMethod->invoke(null, new RuntimeException('Invalid session')) !== 500) {
    throw new RuntimeException('Message-based authorization bypass regression');
}
if ($statusMethod->invoke(null, new \AegisMaint\Security\InvalidSessionException('Invalid session')) !== 401) {
    throw new RuntimeException('Typed authentication 401 regression');
}
if ($statusMethod->invoke(null, new DomainException('Invalid session')) !== 403) {
    throw new RuntimeException('Typed authorization regression');
}
echo "PASS: AUD-002-N7 SQLSTATE 403/409/422/500 and typed authorization classification (9)\\n";
