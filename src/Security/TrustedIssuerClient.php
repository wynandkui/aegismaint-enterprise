<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use RuntimeException;

/**
 * F-03 option A: fail-closed mTLS client for a separate internal issuer.
 *
 * Not wired into the production login route until an independently authenticated
 * issuer server and isolated integration tests are available.
 */
final class TrustedIssuerClient
{
    public function __construct(
        private readonly string $endpoint,
        private readonly string $caFile,
        private readonly string $clientCertificate,
        private readonly string $clientKey
    ) {
        $url = parse_url($endpoint);
        if (
            !is_array($url)
            || ($url['scheme'] ?? '') !== 'https'
            || !is_string($url['host'] ?? null)
            || ($url['host'] ?? '') === ''
            || ($url['user'] ?? null) !== null
            || ($url['pass'] ?? null) !== null
            || ($url['fragment'] ?? null) !== null
            || ($url['query'] ?? null) !== null
            || ($url['path'] ?? '') !== '/internal/v1/sessions'
        ) {
            throw new RuntimeException('Invalid trusted issuer configuration');
        }
        foreach ([$caFile, $clientCertificate, $clientKey] as $file) {
            if ($file === '' || !is_readable($file)) {
                throw new RuntimeException('Trusted issuer TLS configuration unavailable');
            }
        }
    }

    /** @return array{token:string,csrf:string} */
    public function issue(string $login, string $password): array
    {
        if ($login === '' || $password === '') {
            throw new RuntimeException('Invalid credentials');
        }
        if (!function_exists('curl_init')) {
            throw new RuntimeException('Authentication temporarily unavailable');
        }
        $handle = curl_init($this->endpoint);
        if ($handle === false) {
            throw new RuntimeException('Authentication temporarily unavailable');
        }
        try {
            $payload = json_encode(['login' => $login, 'password' => $password], JSON_THROW_ON_ERROR);
            curl_setopt_array($handle, [
                CURLOPT_POST => true,
                CURLOPT_POSTFIELDS => $payload,
                CURLOPT_HTTPHEADER => ['Content-Type: application/json', 'Accept: application/json'],
                CURLOPT_RETURNTRANSFER => true,
                CURLOPT_CONNECTTIMEOUT => 3,
                CURLOPT_TIMEOUT => 8,
                CURLOPT_FOLLOWLOCATION => false,
                CURLOPT_SSL_VERIFYPEER => true,
                CURLOPT_SSL_VERIFYHOST => 2,
                CURLOPT_CAINFO => $this->caFile,
                CURLOPT_SSLCERT => $this->clientCertificate,
                CURLOPT_SSLKEY => $this->clientKey,
                CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
                CURLOPT_MAXREDIRS => 0,
            ]);
            $response = curl_exec($handle);
            $status = (int) curl_getinfo($handle, CURLINFO_RESPONSE_CODE);
            if (!is_string($response)) {
                throw new RuntimeException('Authentication temporarily unavailable');
            }
            if ($status === 401 || $status === 429) {
                throw new RuntimeException('Invalid credentials or temporarily blocked');
            }
            if ($status !== 200 || strlen($response) > 4096) {
                throw new RuntimeException('Authentication temporarily unavailable');
            }
            $decoded = json_decode($response, true, 16, JSON_THROW_ON_ERROR);
            if (
                !is_array($decoded)
                || !is_string($decoded['token'] ?? null)
                || !is_string($decoded['csrf'] ?? null)
                || preg_match('/^[a-f0-9]{64}$/D', $decoded['token']) !== 1
                || preg_match('/^[a-f0-9]{64}$/D', $decoded['csrf']) !== 1
            ) {
                throw new RuntimeException('Invalid trusted issuer response');
            }
            return ['token' => $decoded['token'], 'csrf' => $decoded['csrf']];
        } finally {
            curl_close($handle);
        }
    }
}
