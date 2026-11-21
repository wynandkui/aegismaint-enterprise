<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/AuditContextSigner.php';

use AegisMaint\Security\AuditContextSigner;

$signer = new AuditContextSigner(str_repeat('K', 32), 'synthetic-key');
$context = $signer->sign('actor:one', 42, 'request:two', '123');
$message = '9:actor:one2:4211:request:two3:123';
if (!hash_equals(hash_hmac('sha256', $message, str_repeat('K', 32)), $context['signature'])) {
    throw new RuntimeException('Canonical HMAC signature mismatch');
}
try {
    $signer->sign('', 42, 'request', '123');
    throw new RuntimeException('Missing actor accepted');
} catch (InvalidArgumentException) {
    // Expected fail-closed validation.
}
echo "PASS canonical PHP signing and invalid actor rejection\n";
