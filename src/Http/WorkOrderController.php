<?php

declare(strict_types=1);

namespace AegisMaint\Http;

require_once __DIR__ . '/../Domain/InvalidWorkOrderDataException.php';

use AegisMaint\Domain\WorkOrderWorkflowService;
use AegisMaint\Domain\InvalidWorkOrderDataException;
use AegisMaint\Security\InvalidSessionException;
use DomainException;
use JsonException;
use PDOException;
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
            $tenant = self::positiveIdentifier($data['tenant_id'] ?? null, 'tenant');
            $property = self::positiveIdentifier($data['property_id'] ?? null, 'property');
            $requestId = (string) ($server['HTTP_X_REQUEST_ID'] ?? '');
            $result = match ($path) {
                '/api/work-requests' => ['id' => $this->workflow->request(
                    $token,
                    $csrf, $tenant, $property,
                    self::positiveIdentifier($data['asset_id'] ?? null, 'asset'),
                    (string) ($data['title'] ?? ''), $requestId
                )],
                '/api/work-orders/create' => ['id' => $this->workflow->create(
                    $token,
                    $csrf, $tenant, $property,
                    self::positiveIdentifier($data['request_id'] ?? null, 'request'),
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
            $status = self::errorStatus($error);
            error_log('aegismaint.work_order_controller status=' . $status . ' exception=' . get_class($error));
            http_response_code($status);
            echo json_encode([
                'error' => $status === 403 ? 'Work order operation denied' : ($status === 401 ? 'Unauthorized' : ($status === 409 ? 'Work order conflict' : ($status === 422 ? 'Invalid work order data' : 'Internal server error'))),
            ], JSON_THROW_ON_ERROR);
        }
    }

    /** SQLSTATE classification is independent of exception messages and never leaks SQL details. */
    private static function errorStatus(Throwable $error): int
    {
        if ($error instanceof InvalidWorkOrderDataException) {
            return 422;
        }
        if ($error instanceof PDOException) {
            $state = (string) ($error->errorInfo[0] ?? $error->getCode());
            if ($state === '42501') {
                return 403;
            }
            if ($state === '23505' || $state === '23503' || $state === '40001' || $state === '40P01') {
                return 409;
            }
            if ($state === '23502' || $state === '23514' || preg_match('/^22[0-9A-Z]{3}$/D', $state)) {
                return 422;
            }
            return 500;
        }
        if ($error instanceof InvalidSessionException) {
            return 401;
        }
        if ($error instanceof JsonException) {
            return 422;
        }
        return $error instanceof DomainException ? 403 : 500;
    }

    /** @param array<string,mixed> $data */
    private function assign(string $token, string $csrf, int $tenant, int $property, array $data, string $requestId): array
    {
        $this->workflow->assign(
            $token,
            $csrf,
            $tenant,
            $property,
            self::positiveIdentifier($data['work_order_id'] ?? null, 'work order'),
            self::positiveIdentifier($data['employee_id'] ?? null, 'employee'),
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
            self::positiveIdentifier($data['work_order_id'] ?? null, 'work order'),
            (string) ($data['expected_status'] ?? ''),
            (string) ($data['next_status'] ?? ''),
            $requestId
        );
        return ['accepted' => true];
    }

    private static function positiveIdentifier(mixed $value, string $field): int
    {
        if (is_int($value)) {
            if ($value >= 1) {
                return $value;
            }
            throw new InvalidWorkOrderDataException('Invalid ' . $field . ' identifier');
        }

        if (!is_string($value) || preg_match('/^[1-9][0-9]*$/D', $value) !== 1) {
            throw new InvalidWorkOrderDataException('Invalid ' . $field . ' identifier');
        }

        $maximum = (string) PHP_INT_MAX;
        if (
            strlen($value) > strlen($maximum)
            || (strlen($value) === strlen($maximum) && strcmp($value, $maximum) > 0)
        ) {
            throw new InvalidWorkOrderDataException('Invalid ' . $field . ' identifier');
        }

        return (int) $value;
    }
}
