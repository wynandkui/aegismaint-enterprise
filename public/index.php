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

if (in_array($path, ['/api/work-requests', '/api/work-orders/create', '/api/work-orders/assign', '/api/work-orders/transition'], true)) {
    header('X-Content-Type-Options: nosniff');
    $hosts = array_values(array_filter(array_map('trim', explode(',', strtolower(getenv('AEGISMAINT_ALLOWED_HOSTS') ?: '')))));
    if (
        getenv('AEGISMAINT_VS01_WRITE_ENABLED') !== '1' || ($_SERVER['HTTPS'] ?? '') !== 'on'
        || !in_array(strtolower((string) ($_SERVER['HTTP_HOST'] ?? '')), $hosts, true)
    ) {
        http_response_code(503);
        echo json_encode(['error' => 'Workflow unavailable'], JSON_THROW_ON_ERROR);
        exit;
    }
    try {
        $dsn = getenv('AEGISMAINT_AUTH_DSN');
        $user = getenv('AEGISMAINT_VS01_DB_USER');
        $password = getenv('AEGISMAINT_VS01_DB_PASSWORD');
        $key = getenv('AEGISMAINT_AUDIT_SIGNING_SECRET');
        $keyName = getenv('AEGISMAINT_AUDIT_SIGNING_KEY_NAME');
        if (!$dsn || !$user || !$password || !$key || !$keyName) {
            throw new RuntimeException('Workflow not configured');
        }
        foreach (['VerifiedIdentity', 'InvalidSessionException', 'EmployeeSessionManager', 'AuditContextSigner', 'WorkOrderPolicy'] as $class) {
            require_once __DIR__ . '/../src/Security/' . $class . '.php';
        }
        require_once __DIR__ . '/../src/Domain/WorkOrderLifecycle.php';
        require_once __DIR__ . '/../src/Persistence/WorkOrderRepository.php';
        require_once __DIR__ . '/../src/Domain/WorkOrderWorkflowService.php';
        require_once __DIR__ . '/../src/Http/WorkOrderController.php';
        $pdo = new PDO($dsn, $user, $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_EMULATE_PREPARES => false]);
        $signer = new \AegisMaint\Security\AuditContextSigner($key, $keyName);
        $workflow = new \AegisMaint\Domain\WorkOrderWorkflowService($pdo, $signer);
        (new \AegisMaint\Http\WorkOrderController($workflow))->dispatch((string) $path, $_SERVER, $_COOKIE, file_get_contents('php://input') ?: '');
    } catch (Throwable) {
        http_response_code(503);
        echo json_encode(['error' => 'Workflow unavailable'], JSON_THROW_ON_ERROR);
    }
    exit;
}

if (in_array($path, ['/auth/login', '/auth/session', '/auth/logout', '/auth/rotate'], true)) {
    // HTTPS is determined by the trusted web server; never trust client proxy headers.
    foreach (['VerifiedIdentity', 'InvalidSessionException', 'EmployeeAuthenticator', 'EmployeeSessionManager', 'LoginThrottle', 'EmployeeLoginService', 'AuthSecurityEvents'] as $class) {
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
            (string) $path,
            $_SERVER['REQUEST_METHOD'] ?? 'GET',
            $_SERVER,
            $_COOKIE,
            file_get_contents('php://input') ?: ''
        );
    } catch (Throwable) {
        http_response_code(503);
        echo json_encode(['error' => 'Authentication service unavailable'], JSON_THROW_ON_ERROR);
    }
    exit;
}

if (in_array($path, ['/api/assets', '/api/work-orders'], true)) {
    header('X-Content-Type-Options: nosniff');
    header('Referrer-Policy: no-referrer');
    // Opt-in only: no operational read privileges are granted by this router.
    if (getenv('AEGISMAINT_OPERATIONS_READ_ENABLED') !== '1') {
        http_response_code(503);
        echo json_encode(['error' => 'Operations API not enabled'], JSON_THROW_ON_ERROR);
        exit;
    }
    $hosts = array_values(array_filter(array_map('trim', explode(',', strtolower(getenv('AEGISMAINT_ALLOWED_HOSTS') ?: '')))));
    $host = strtolower((string) ($_SERVER['HTTP_HOST'] ?? ''));
    if (!in_array($host, $hosts, true) || $hosts === []) {
        http_response_code(421);
        echo json_encode(['error' => 'Unrecognized host'], JSON_THROW_ON_ERROR);
        exit;
    }
    if (($_SERVER['HTTPS'] ?? '') !== 'on' || ($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
        http_response_code(403);
        echo json_encode(['error' => 'Request denied'], JSON_THROW_ON_ERROR);
        exit;
    }
    $tenant = filter_var($_GET['tenant_id'] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
    $property = filter_var($_GET['property_id'] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
    if ($tenant === false || $property === false) {
        http_response_code(400);
        echo json_encode(['error' => 'Valid tenant_id and property_id required'], JSON_THROW_ON_ERROR);
        exit;
    }
    foreach (['VerifiedIdentity', 'InvalidSessionException', 'EmployeeSessionManager', 'PropertyAuthorizer', 'TenantAuthorizer'] as $class) {
        require_once __DIR__ . '/../src/Security/' . $class . '.php';
    }
    require_once __DIR__ . '/../src/Http/OperationsReadService.php';
    try {
        $dsn = getenv('AEGISMAINT_AUTH_DSN');
        $user = getenv('AEGISMAINT_OPERATIONS_DB_USER');
        $password = getenv('AEGISMAINT_OPERATIONS_DB_PASSWORD');
        if (!$dsn || !$user || !$password) {
            throw new RuntimeException('Read-only service not configured');
        }
        $pdo = new PDO($dsn, $user, $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
        $service = new \AegisMaint\Http\OperationsReadService(
            $pdo,
            new \AegisMaint\Security\EmployeeSessionManager($pdo),
            new \AegisMaint\Security\PropertyAuthorizer($pdo),
            new \AegisMaint\Security\TenantAuthorizer($pdo)
        );
        $rows = $service->list(
            $_COOKIE['__Host-aegismaint'] ?? '',
            $tenant,
            $property,
            $path === '/api/assets' ? 'assets' : 'work-orders'
        );
        // JSON-only endpoint with nosniff and HTML metacharacter escaping; not HTML rendering.
        // nosemgrep: php.lang.security.injection.echoed-request.echoed-request
        echo json_encode(['data' => $rows, 'tenant_id' => $tenant, 'property_id' => $property], JSON_THROW_ON_ERROR | JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT);
    } catch (Throwable) {
        http_response_code(403);
        echo json_encode(['error' => 'Read unavailable or access denied'], JSON_THROW_ON_ERROR);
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
