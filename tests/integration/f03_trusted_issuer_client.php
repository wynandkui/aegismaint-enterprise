<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/TrustedIssuerClient.php';

use AegisMaint\Security\TrustedIssuerClient;

$files = [];
try {
    for ($i = 0; $i < 3; $i++) {
        $path = tempnam(sys_get_temp_dir(), 'aegis_f03_');
        if ($path === false) {
            throw new RuntimeException('Cannot create synthetic test fixture');
        }
        $files[] = $path;
    }
    $valid = 'https://issuer.internal.example/internal/v1/sessions';
    $unsafeEndpoints = [
        'http://issuer.internal.example/internal/v1/sessions',
        'https://user:password@issuer.internal.example/internal/v1/sessions',
        'https://issuer.internal.example/internal/v1/sessions?token=secret',
        'https://issuer.internal.example/other',
        'file:///internal/v1/sessions',
    ];
    foreach ($unsafeEndpoints as $unsafe) {
        try {
            new TrustedIssuerClient($unsafe, $files[0], $files[1], $files[2]);
        } catch (RuntimeException) {
            continue;
        }
        throw new LogicException('Unsafe issuer endpoint was accepted');
    }
    try {
        new TrustedIssuerClient($valid, '/missing/f03-ca', $files[1], $files[2]);
        throw new LogicException('Missing CA trust anchor accepted');
    } catch (RuntimeException $error) {
        if ($error instanceof LogicException) {
            throw $error;
        }
    }
    $client = new TrustedIssuerClient($valid, $files[0], $files[1], $files[2]);
    try {
        $client->issue('', 'synthetic');
        throw new LogicException('Empty login accepted');
    } catch (RuntimeException $error) {
        if ($error instanceof LogicException) {
            throw $error;
        }
    }
    echo "PASS: F-03 issuer client rejects unsafe transport, embedded credentials, missing TLS trust and empty login\n";
} finally {
    foreach ($files as $file) {
        unlink($file);
    }
}
