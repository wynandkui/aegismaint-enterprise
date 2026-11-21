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

if (in_array($path, ['/auth/login', '/auth/session', '/auth/logout', '/auth/rotate'], true)) {
    // HTTPS is determined by the trusted web server; never trust client proxy headers.
    foreach (['VerifiedIdentity', 'EmployeeAuthenticator', 'EmployeeSessionManager', 'LoginThrottle', 'EmployeeLoginService', 'AuthSecurityEvents'] as $class) {
        require_once __DIR__ . '/../src/Security/' . $class . '.php';
    }
    require_once __DIR__ . '/../src/Http/AuthController.php';
    $dsn = getenv('AEGISMAINT_AUTH_DSN');
    $user = getenv('AEGISMAINT_AUTH_DB_USER');
    $password = getenv('AEGISMAINT_AUTH_DB_PASSWORD');
    $allowedHosts = array_values(array_filter(array_map('trim', explode(',', strtolower(getenv('AEGISMAINT_ALLOWED_HOSTS') ?: '')))));
    if (!$dsn || !$user || !$password || $allowedHosts === []) {
        http_response_code(503);
        echo json_encode(['error' => 'Authentication service unavailable'], JSON_THROW_ON_ERROR);
        exit;
    }
    try {
        $pdo = new PDO($dsn, $user, $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
        $events = new \AegisMaint\Security\AuthSecurityEvents($pdo);
        $sessions = new \AegisMaint\Security\EmployeeSessionManager($pdo);
        $login = new \AegisMaint\Security\EmployeeLoginService(
            new \AegisMaint\Security\EmployeeAuthenticator($pdo),
            new \AegisMaint\Security\LoginThrottle($pdo),
            $sessions,
            $events
        );
        (new \AegisMaint\Http\AuthController($login, $sessions, $events, $allowedHosts))->dispatch(
            (string) $path, $_SERVER['REQUEST_METHOD'] ?? 'GET', $_SERVER, $_COOKIE,
            file_get_contents('php://input') ?: ''
        );
    } catch (Throwable) {
        http_response_code(503);
        echo json_encode(['error' => 'Authentication service unavailable'], JSON_THROW_ON_ERROR);
    }
    exit;
}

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
