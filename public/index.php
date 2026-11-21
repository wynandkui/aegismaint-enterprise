<?php

/**
 * Temporary Phase 1 HTTP entry point.
 *
 * The health response confirms only that the PHP endpoint is reachable. It does
 * not establish database connectivity, authentication, or production readiness.
 * Replace with the framework router once the application foundation is selected.
 */
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

// Match the path only; query parameters are not part of route identity.
$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);

if ($path === '/health') {
    http_response_code(200);
    echo json_encode([
        'application' => 'AegisMaint Enterprise',
        'status' => 'foundation-ready',
        'phase' => 1,
        'production_ready' => false,
    ], JSON_THROW_ON_ERROR);
    exit;
}

http_response_code(404);
echo json_encode([
    'error' => 'Not found',
    'detail' => 'Business API routes are not implemented yet.',
], JSON_THROW_ON_ERROR);
