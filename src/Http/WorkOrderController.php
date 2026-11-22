<?php

declare(strict_types=1);

namespace AegisMaint\Http;

use AegisMaint\Domain\WorkOrderWorkflowService;
use DomainException;
use JsonException;
use PDOException;
use RuntimeException;
use Throwable;

/** HTTPS-only, fail-closed work-order write routes. */
final class WorkOrderController
{
    public function __construct(private readonly WorkOrderWorkflowService $workflow)
    {
    }

    /** @param array<string,mixed> $server @param array<string,string> $cookies */
    public function dispatch(string $path, array $server, array $cookies, string $body): void
    {
        // Same-origin defense: cookies are not sufficient to authorize writes.
        $host = strtolower((string) ($server['HTTP_HOST'] ?? ''));
        $origin = (string) ($server['HTTP_ORIGIN'] ?? '');
        $contentType = strtolower(trim(explode(';', (string) ($server['CONTENT_TYPE'] ?? ''))[0]));
        $originParts = parse_url($origin);
        $originHost = is_array($originParts) ? strtolower((string) ($originParts['host'] ?? '')) : '';
        $originPort = is_array($originParts) && isset($originParts['port']) ? ':' . $originParts['port'] : '';
        if (
            ($server['HTTPS'] ?? '') !== 'on' || !is_array($originParts)
            || ($originParts['scheme'] ?? '') !== 'https'
            || $originHost . $originPort !== $host
            || $contentType !== 'application/json'
        ) {
            http_response_code(403);
            echo json_encode(['error' => 'Request denied'], JSON_THROW_ON_ERROR);
            return;
        }
        if (($server['REQUEST_METHOD'] ?? '') !== 'POST') {
            http_response_code(405);
            echo json_encode(['error' => 'Method denied'], JSON_THROW_ON_ERROR);
            return;
        }
        try {
            $data = json_decode($body, true, 32, JSON_THROW_ON_ERROR);
            if (!is_array($data)) {
                throw new DomainException('Invalid payload');
            }
            $token = (string) ($cookies['__Host-aegismaint'] ?? '');
            $csrf = (string) ($server['HTTP_X_CSRF_TOKEN'] ?? '');
            $tenant = filter_var($data['tenant_id'] ?? null, FILTER_VALIDATE_INT);
            $property = filter_var($data['property_id'] ?? null, FILTER_VALIDATE_INT);
            $requestId = (string) ($server['HTTP_X_REQUEST_ID'] ?? '');
            if (!$tenant || !$property) {
                throw new DomainException('Invalid scope');
            }
            $result = match ($path) {
                '/api/work-requests' => ['id' => $this->workflow->request(
                    $token,
                    $csrf, $tenant, $property, (int) ($data['asset_id'] ?? 0),
                    (string) ($data['title'] ?? ''), $requestId
                )],
                '/api/work-orders/create' => ['id' => $this->workflow->create(
                    $token,
                    $csrf, $tenant, $property, (int) ($data['request_id'] ?? 0),
                    (string) ($data['number'] ?? ''), (string) ($data['title'] ?? ''), $requestId
                )],
                '/api/work-orders/assign' => $this->assign($token, $csrf, $tenant, $property, $data, $requestId),
                '/api/work-orders/transition' => $this->transition($token, $csrf, $tenant, $property, $data, $requestId),
                default => throw new DomainException('Unknown operation'),
            };
            http_response_code(200);
            echo json_encode(['data' => $result], JSON_THROW_ON_ERROR);
        } catch (Throwable $error) {
            // Never log exception messages, SQL, request bodies, tokens or credentials.
            // SQLSTATE 42501 and known session/scope failures are authorization denials;
            // other SQL failures and programming faults are operational errors.
            $denied = $error instanceof DomainException || $error instanceof JsonException
                || ($error instanceof PDOException && (string) $error->getCode() === '42501')
                || ($error instanceof RuntimeException && in_array($error->getMessage(), [
                    'Invalid session', 'Invalid CSRF token', 'Work order authorization denied',
                    'Request unavailable', 'Request already linked', 'Work order unavailable',
                    'Stale work order transition',
                ], true));
            $status = $denied ? 403 : 500;
            error_log('aegismaint.work_order_controller status=' . $status . ' exception=' . get_class($error));
            http_response_code($status);
            echo json_encode([
                'error' => $denied ? 'Work order operation denied' : 'Internal server error',
            ], JSON_THROW_ON_ERROR);
        }
    }

    /** @param array<string,mixed> $data */
    private function assign(string $token, string $csrf, int $tenant, int $property, array $data, string $requestId): array
    {
        $this->workflow->assign(
            $token,
            $csrf,
            $tenant,
            $property,
            (int) ($data['work_order_id'] ?? 0),
            (int) ($data['employee_id'] ?? 0),
            $requestId
        );
        return ['accepted' => true];
    }

    /** @param array<string,mixed> $data */
    private function transition(string $token, string $csrf, int $tenant, int $property, array $data, string $requestId): array
    {
        $this->workflow->transition(
            $token,
            $csrf,
            $tenant,
            $property,
            (int) ($data['work_order_id'] ?? 0),
            (string) ($data['expected_status'] ?? ''),
            (string) ($data['next_status'] ?? ''),
            $requestId
        );
        return ['accepted' => true];
    }
}
