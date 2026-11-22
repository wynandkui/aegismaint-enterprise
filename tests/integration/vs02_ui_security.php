<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Http/WorkOrderController.php';

use AegisMaint\Http\WorkOrderController;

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
