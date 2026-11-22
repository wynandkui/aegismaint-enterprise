<?php

declare(strict_types=1);

use AegisMaint\Security\IssuerAuthenticationService;

require_once __DIR__ . '/../../src/Security/TrustedSessionIssuer.php';
require_once __DIR__ . '/../../src/Security/LoginThrottle.php';
require_once __DIR__ . '/../../src/Security/AuthSecurityEvents.php';
require_once __DIR__ . '/../../src/Security/IssuerAuthenticationService.php';

header('Content-Type: application/json');
header('Cache-Control: no-store');
header('X-Content-Type-Options: nosniff');

// Only the private nginx mTLS listener may connect to PHP-FPM.
// No request headers are treated as proof of client identity.
if (
    ($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST'
    || ($_SERVER['REQUEST_URI'] ?? '') !== '/internal/v1/sessions'
    || ($_SERVER['CONTENT_TYPE'] ?? '') !== 'application/json'
) {
    http_response_code(404);
    echo '{"error":"Not found"}';
    exit;
}
$body = file_get_contents('php://input', false, null, 0, 8193);
if (!is_string($body) || strlen($body) > 8192) {
    http_response_code(400);
    echo '{"error":"Invalid request"}';
    exit;
}
try {
    $request = json_decode($body, true, 8, JSON_THROW_ON_ERROR);
    if (
        !is_array($request)
        || !is_string($request['login'] ?? null)
        || !is_string($request['password'] ?? null)
        || str_contains($request['login'], chr(0))
        || strlen($request['login']) > 128
        || strlen($request['password']) > 1024
    ) {
        throw new InvalidArgumentException('Invalid input');
    }
    $dsn = getenv('ISSUER_PG_DSN');
    $user = getenv('ISSUER_PG_USER');
    $password = getenv('ISSUER_PG_PASSWORD');
    if (!is_string($dsn) || !is_string($user) || !is_string($password)) {
        throw new RuntimeException('Issuer database configuration unavailable');
    }
    $db = new PDO($dsn, $user, $password, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_TIMEOUT => 3,
    ]);
    $result = (new IssuerAuthenticationService($db))->login($request['login'], $request['password']);
    http_response_code(200);
    echo json_encode($result, JSON_THROW_ON_ERROR);
} catch (InvalidArgumentException $error) {
    http_response_code(400);
    echo '{"error":"Invalid request"}';
} catch (RuntimeException $error) {
    $known = in_array($error->getMessage(), ['Invalid credentials', 'Login temporarily unavailable'], true);
    http_response_code($known ? ($error->getMessage() === 'Invalid credentials' ? 401 : 429) : 503);
    echo $known ? '{"error":"Authentication unsuccessful"}' : '{"error":"Authentication temporarily unavailable"}';
} catch (Throwable $error) {
    http_response_code(503);
    echo '{"error":"Authentication temporarily unavailable"}';
}
