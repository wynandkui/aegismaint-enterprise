<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use InvalidArgumentException;

/**
 * Signs a verified identity for exactly one PostgreSQL transaction.
 *
 * This is an internal service, never an HTTP endpoint. The caller must first
 * authenticate the user and authorize the requested tenant and operation.
 * The database verifies the same HMAC; a client-controlled actor is forbidden.
 */
final class AuditContextSigner
{
    public function __construct(private readonly string $secret, private readonly string $keyName)
    {
        if (strlen($secret) < 32 || $keyName === '') {
            throw new InvalidArgumentException('An audit signing key of at least 32 bytes is required');
        }
    }

    /** @return array{actor:string,tenant:string,request:string,key:string,signature:string} */
    public function sign(string $verifiedActor, int $authorizedTenantId, string $requestId, string $transactionId): array
    {
        if (
            $verifiedActor === '' || $authorizedTenantId < 1 || $requestId === '' ||
            !ctype_digit($transactionId)
        ) {
            throw new InvalidArgumentException('Invalid verified audit identity or transaction');
        }
        $tenant = (string) $authorizedTenantId;
        // Length prefixes avoid delimiter ambiguity and ensure a single canonical encoding.
        $message = self::field($verifiedActor) . self::field($tenant) .
            self::field($requestId) . self::field($transactionId);

        return [
            'actor' => $verifiedActor,
            'tenant' => $tenant,
            'request' => $requestId,
            'key' => $this->keyName,
            'signature' => hash_hmac('sha256', $message, $this->secret),
        ];
    }

    private static function field(string $value): string
    {
        return strlen($value) . ':' . $value;
    }
}
