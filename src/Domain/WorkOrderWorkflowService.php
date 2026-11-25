<?php

declare(strict_types=1);

namespace AegisMaint\Domain;

require_once __DIR__ . '/InvalidWorkOrderDataException.php';

use AegisMaint\Persistence\WorkOrderRepository;
use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\EmployeeSessionManager;
use AegisMaint\Security\WorkOrderPolicy;
use DomainException;
use PDO;

/** Transactional asset-to-order workflow; requires a protected audit signer. */
final class WorkOrderWorkflowService
{
    private readonly EmployeeSessionManager $sessions;
    private readonly WorkOrderRepository $orders;
    private readonly WorkOrderPolicy $policy;
    private readonly WorkOrderLifecycle $lifecycle;

    public function __construct(private readonly PDO $database, private readonly AuditContextSigner $signer)
    {
        $this->sessions = new EmployeeSessionManager($database);
        $this->orders = new WorkOrderRepository($database);
        $this->policy = new WorkOrderPolicy($database);
        $this->lifecycle = new WorkOrderLifecycle($database);
    }

    /** @return int New work request ID. */
    public function request(string $token, string $csrf, int $tenant, int $property, int $asset, string $title, string $requestId): int
    {
        $this->requirePositiveIdentifiers(['tenant' => $tenant, 'property' => $property, 'asset' => $asset]);
        $title = trim($title);
        if ($title === '' || strlen($title) > 255 || $asset < 1) {
            throw new DomainException('Invalid work request');
        }
        return $this->execute(
            $token,
            $csrf,
            $tenant,
            $property,
            $requestId,
            function (int $employee) use ($tenant, $property, $asset, $title): int {
                $this->policy->requirePermission($employee, $tenant, $property, 'request.create');
                if (!$this->orders->assetExists($tenant, $property, $asset)) {
                    throw new DomainException('Asset unavailable');
                }
                return $this->orders->createRequest($tenant, $property, $asset, $employee, $title);
            }
        );
    }

    public function create(string $token, string $csrf, int $tenant, int $property, int $request, string $number, string $title, string $requestId): int
    {
        $this->requirePositiveIdentifiers(['tenant' => $tenant, 'property' => $property, 'request' => $request]);
        if ($request < 1 || !preg_match('/^[A-Za-z0-9-]{3,64}$/D', $number) || trim($title) === '') {
            throw new DomainException('Invalid work order');
        }
        return $this->execute(
            $token,
            $csrf,
            $tenant,
            $property,
            $requestId,
            function (int $employee) use ($tenant, $property, $request, $number, $title): int {
                $this->policy->requirePermission($employee, $tenant, $property, 'work_order.create');
                return $this->orders->createOrder($tenant, $property, $request, $number, $title);
            }
        );
    }

    public function assign(string $token, string $csrf, int $tenant, int $property, int $order, int $technician, string $requestId): void
    {
        $this->requirePositiveIdentifiers([
            'tenant' => $tenant,
            'property' => $property,
            'order' => $order,
            'technician' => $technician,
        ]);
        $this->execute(
            $token,
            $csrf,
            $tenant,
            $property,
            $requestId,
            function (int $employee) use ($tenant, $property, $order, $technician): void {
                $this->policy->requirePermission($employee, $tenant, $property, 'work_order.assign');
                $this->policy->requirePermission($technician, $tenant, $property, 'work_order.transition');
                if ($this->orders->lockOrder($tenant, $property, $order) !== 'approved') {
                    throw new DomainException('Work order not approved');
                }
                $this->orders->assign($tenant, $property, $order, $technician);
            }
        );
    }

    public function transition(string $token, string $csrf, int $tenant, int $property, int $order, string $expected, string $next, string $requestId): void
    {
        $this->requirePositiveIdentifiers(['tenant' => $tenant, 'property' => $property, 'order' => $order]);
        $this->execute(
            $token,
            $csrf,
            $tenant,
            $property,
            $requestId,
            function (int $employee) use ($tenant, $property, $order, $expected, $next): void {
                $this->policy->requirePermission($employee, $tenant, $property, 'work_order.transition');
                $this->lifecycle->requireTransition($expected, $next);
                if ($this->orders->lockOrder($tenant, $property, $order) !== $expected) {
                    throw new DomainException('Stale work order transition');
                }
                $this->orders->transition($tenant, $property, $order, $expected, $next);
            }
        );
    }

    private function execute(string $token, string $csrf, int $tenant, int $property, string $requestId, callable $work): mixed
    {
        if ($tenant < 1 || $property < 1 || !preg_match('/^[A-Za-z0-9_-]{8,128}$/D', $requestId)) {
            throw new DomainException('Invalid request scope');
        }
        $this->database->beginTransaction();
        try {
            $identity = $this->sessions->verify($token, $csrf);
            $transactionId = (string) $this->database->query('SELECT txid_current()')->fetchColumn();
            $context = $this->signer->sign('employee:' . $identity->employeeId, $tenant, $requestId, $transactionId);
            foreach (
                [
                'actor_ref' => $context['actor'],
                'tenant_id' => $context['tenant'],
                'request_id' => $context['request'],
                'key_name' => $context['key'],
                'signature' => $context['signature'],
                ] as $setting => $value
            ) {
                $statement = $this->database->prepare('SELECT set_config(:setting,:value,true)');
                $statement->execute(['setting' => 'aegismaint.' . $setting, 'value' => $value]);
            }
            $result = $work($identity->employeeId);
            $this->database->commit();
            return $result;
        } catch (\Throwable $error) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $error;
        }
    }

    /** @param array<string,int> $identifiers */
    private function requirePositiveIdentifiers(array $identifiers): void
    {
        foreach ($identifiers as $field => $value) {
            if ($value < 1) {
                throw new InvalidWorkOrderDataException('Invalid ' . $field . ' identifier');
            }
        }
    }
}
