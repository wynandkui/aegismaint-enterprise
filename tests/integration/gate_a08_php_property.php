<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/VerifiedIdentity.php';
require __DIR__ . '/../../src/Security/PropertyAuthorizer.php';
require __DIR__ . '/../../src/Security/AuditContextSigner.php';
require __DIR__ . '/../../src/Security/AuditedTransaction.php';
require __DIR__ . '/../../src/Security/AuthorizedPropertyTransaction.php';

use AegisMaint\Security\VerifiedIdentity;
use AegisMaint\Security\PropertyAuthorizer;
use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;
use AegisMaint\Security\AuthorizedPropertyTransaction;

$db = new PDO('pgsql:host=127.0.0.1;port=55452;dbname=aegismaint_a07', 'postgres', 'a07_synthetic_password', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$key = 'a07-synthetic-signing-key-with-32-byte-minimum';
$db->prepare('INSERT INTO audit_signing_keys(key_name,secret) VALUES (:name,decode(:hex,\'hex\')) ON CONFLICT (key_name) DO NOTHING')->execute(['name' => 'a08-php', 'hex' => bin2hex($key)]);
$service = new AuthorizedPropertyTransaction(new PropertyAuthorizer($db), new AuditedTransaction($db, new AuditContextSigner($key, 'a08-php')));
$manager = VerifiedIdentity::fromVerifiedPassword(1, true);
$admin = VerifiedIdentity::fromVerifiedPassword(2, true);
$technician = VerifiedIdentity::fromVerifiedPassword(3, true);
$checks = 0;
function expectAllowed(AuthorizedPropertyTransaction $service, VerifiedIdentity $who, int $property, string $label): void
{
    global $checks;
    $result = $service->execute($who, 1, $property, 'asset.read', 'a08-' . $label, static fn(PDO $pdo): int => (int)$pdo->query('SELECT 1')->fetchColumn());
    if ($result !== 1) {
        throw new RuntimeException('FAIL ' . $label);
    }
    echo 'PASS ' . $label . "\n";
    $checks++;
}
function expectDenied(AuthorizedPropertyTransaction $service, VerifiedIdentity $who, int $property, string $permission, string $label): void
{
    global $checks;
    try {
        $service->execute($who, 1, $property, $permission, 'a08-' . $label, static fn(PDO $pdo): int => 1);
    } catch (RuntimeException $error) {
        if ($error->getMessage() !== 'Property permission denied') {
            throw $error;
        }
        echo 'PASS ' . $label . "\n";
        $checks++;
        return;
    }
    throw new RuntimeException('FAIL ' . $label . ' unexpectedly allowed');
}
expectAllowed($service, $manager, 1, 'assigned-manager-read');
expectDenied($service, $manager, 2, 'asset.read', 'unassigned-manager-read-denied');
expectAllowed($service, $admin, 1, 'admin-property-1');
expectAllowed($service, $admin, 2, 'admin-property-2');
expectDenied($service, $technician, 1, 'asset.transfer', 'technician-transfer-denied');
expectDenied($service, $manager, 99999, 'asset.read', 'unknown-property-denied');
expectDenied($service, $manager, 1, 'invalid.permission', 'unknown-permission-denied');
if ($db->inTransaction()) {
    throw new RuntimeException('FAIL transaction leaked');
}
echo "A08 PHP PROPERTY AUTHORIZATION PASS ($checks checks)\n";
