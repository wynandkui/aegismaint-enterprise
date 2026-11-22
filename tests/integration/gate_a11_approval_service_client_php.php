<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Security/ForensicApprovalServiceClient.php';
use AegisMaint\Tests\Fixtures\ServiceMockPdo;
use AegisMaint\Security\ForensicApprovalServiceClient;

require_once __DIR__ . '/fixtures/ServiceMockPdo.php';
require_once __DIR__ . '/fixtures/ServiceMockStatement.php';

$db = new ServiceMockPdo();
$client = new ForensicApprovalServiceClient($db);
foreach ([['CASE-SVC-PHP-01', 'security'], ['CASE-SVC-PHP-02', 'privacy']] as [$case, $duty]) {
    try {
        $client->approve(str_repeat('a', 64), str_repeat('b', 64), $case, $duty);
        throw new RuntimeException('Unsafe credential submission accepted');
    } catch (DomainException $e) {
        if ($e->getMessage() !== 'Approval service disabled pending credential redesign') {
            throw $e;
        }
    }
}
if ($db->active || $db->commits || $db->rollbacks || $db->params) {
    throw new RuntimeException('Disabled service touched database');
}
echo "PASS: unsafe session-hash approval interface is fail-closed for both duties\n";
echo "PASS: disabled approval client performs no SQL or transaction\n";
echo "RESULT: 2/2 PASS (mock PDO; live service remains disabled)\n";
