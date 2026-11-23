<?php

declare(strict_types=1);

namespace AegisMaint\Http;

use AegisMaint\Security\EmployeeLoginService;
use AegisMaint\Security\AuthSecurityEvents;
use AegisMaint\Security\EmployeeSessionManager;
use RuntimeException;
use DomainException;
use PDOException;

/** HTTPS-only authentication boundary; trusted web-server must set HTTPS=on. */
final class AuthController
{
    public function __construct(
        private readonly EmployeeLoginService $login,
        private readonly EmployeeSessionManager $sessions,
        private readonly AuthSecurityEvents $events,
        private readonly array $allowedHosts
    ) {
    }

    /** @param array<string,mixed> $server @param array<string,string> $cookies */
    public function dispatch(string $path, string $method, array $server, array $cookies, string $body): void
    {
        header('Content-Type: application/json; charset=utf-8');
        header('Cache-Control: no-store');
        header('X-Content-Type-Options: nosniff');
        header('Referrer-Policy: no-referrer');
        $host = strtolower((string) ($server['HTTP_HOST'] ?? ''));
        if (!in_array($host, $this->allowedHosts, true)) {
            $this->respond(421, ['error' => 'Unrecognized host']);
            return;
        }
        if (($server['HTTPS'] ?? '') !== 'on') {
            $this->respond(403, ['error' => 'HTTPS required']);
            return;
        }
        if ($path === '/auth/login' && $method === 'POST') {
            if (!$this->validOrigin($server) || !$this->isJson($server)) {
                $this->events->record('origin_denied');
                $this->respond(403, ['error' => 'Request denied']);
                return;
            }
            $payload = json_decode($body, true);
            if (!is_array($payload) || !is_string($payload['login'] ?? null) || !is_string($payload['password'] ?? null)) {
                $this->respond(400, ['error' => 'Invalid request']);
                return;
            }
            try {
                $tokens = $this->login->login($payload['login'], $payload['password']);
            } catch (PDOException $error) {
                error_log('AegisMaint authentication database failure sqlstate=' . (string) $error->getCode());
                $this->respond(503, ['error' => 'Authentication temporarily unavailable']);
                return;
            } catch (RuntimeException | DomainException) {
                $this->respond(401, ['error' => 'Invalid credentials or temporarily unavailable']);
                return;
            }
            $this->setSessionCookie($tokens['token']);
            $this->respond(200, ['csrf_token' => $tokens['csrf']]);
            return;
        }
        if ($path === '/auth/session' && $method === 'GET') {
            try {
                $identity = $this->sessions->verify($cookies['__Host-aegismaint'] ?? '');
                $this->respond(200, ['authenticated' => true, 'employee_id' => $identity->employeeId]);
            } catch (PDOException $error) {
                error_log('AegisMaint authentication database failure sqlstate=' . (string) $error->getCode());
                $this->respond(503, ['error' => 'Authentication temporarily unavailable']);
                return;
            } catch (RuntimeException | DomainException) {
                $this->events->record('session_denied');
                $this->respond(401, ['error' => 'Unauthorized']);
            }
            return;
        }
        if ($path === '/auth/rotate' && $method === 'POST') {
            if (!$this->validOrigin($server) || !$this->isJson($server)) {
                $this->respond(403, ['error' => 'Request denied']);
                return;
            }
            try {
                $tokens = $this->sessions->rotate(
                    $cookies['__Host-aegismaint'] ?? '',
                    (string) ($server['HTTP_X_CSRF_TOKEN'] ?? '')
                );
            } catch (PDOException $error) {
                error_log('AegisMaint authentication database failure sqlstate=' . (string) $error->getCode());
                $this->respond(503, ['error' => 'Authentication temporarily unavailable']);
                return;
            } catch (RuntimeException | DomainException) {
                $this->events->record('csrf_denied');
                $this->respond(403, ['error' => 'Request denied']);
                return;
            }
            $this->setSessionCookie($tokens['token']);
            $this->respond(200, ['csrf_token' => $tokens['csrf']]);
            return;
        }
        if ($path === '/auth/logout' && $method === 'POST') {
            if (!$this->validOrigin($server) || !$this->isJson($server)) {
                $this->respond(403, ['error' => 'Request denied']);
                return;
            }
            try {
                $csrf = $server['HTTP_X_CSRF_TOKEN'] ?? '';
                $token = $cookies['__Host-aegismaint'] ?? '';
                $this->sessions->verify($token, is_string($csrf) ? $csrf : '');
                $this->sessions->revoke($token);
                $this->events->record('logout');
            } catch (PDOException $error) {
                error_log('AegisMaint authentication database failure sqlstate=' . (string) $error->getCode());
                $this->respond(503, ['error' => 'Authentication temporarily unavailable']);
                return;
            } catch (RuntimeException | DomainException) {
                $this->events->record('csrf_denied');
                $this->respond(403, ['error' => 'Request denied']);
                return;
            }
            $this->setSessionCookie('', true);
            $this->respond(200, ['logged_out' => true]);
            return;
        }
        $this->respond(404, ['error' => 'Not found']);
    }

    /** @param array<string,mixed> $server */
    private function validOrigin(array $server): bool
    {
        $host = $server['HTTP_HOST'] ?? '';
        $origin = $server['HTTP_ORIGIN'] ?? '';
        if (!is_string($host) || !preg_match('/^[a-zA-Z0-9.-]+(?::[0-9]{1,5})?$/D', $host) || !is_string($origin)) {
            return false;
        }
        return hash_equals('https://' . strtolower($host), strtolower($origin));
    }

    /** @param array<string,mixed> $server */
    private function isJson(array $server): bool
    {
        return preg_match('~^application/json(?:\s*;|$)~i', (string) ($server['CONTENT_TYPE'] ?? '')) === 1;
    }

    private function setSessionCookie(string $token, bool $expire = false): void
    {
        setcookie('__Host-aegismaint', $token, [
            'expires' => $expire ? time() - 3600 : 0,
            'path' => '/',
            'secure' => true,
            'httponly' => true,
            'samesite' => 'Strict',
        ]);
    }

    /** @param array<string,mixed> $payload */
    private function respond(int $status, array $payload): void
    {
        http_response_code($status);
        echo json_encode($payload, JSON_THROW_ON_ERROR);
    }
}
