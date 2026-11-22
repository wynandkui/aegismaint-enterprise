<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/AuditContextSigner.php';
require __DIR__ . '/../../src/Security/AuditedTransaction.php';

function a08Db(): PDO
{
    return new PDO('pgsql:host=127.0.0.1;port=55452;dbname=aegismaint_a07', 'postgres', 'a07_synthetic_password', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
}
$db = a08Db();
$transaction = new AegisMaint\Security\AuditedTransaction($db, new AegisMaint\Security\AuditContextSigner('a07-synthetic-signing-key-with-32-byte-minimum', 'a08-php'));
$transaction->execute('employee:2', 1, 'a08-reset', static function (PDO $db): void {
    $db->exec('UPDATE employee_property_assignments SET enabled=true, revoked_at=NULL WHERE employee_id=1 AND property_id=1');
});
[$parent,$pid] = $transaction->execute('employee:2', 1, 'a08-revocation', static function (PDO $db): array {
    $db->exec('UPDATE employee_property_assignments SET enabled=false, revoked_at=now() WHERE employee_id=1 AND property_id=1');
    [$parent,$child] = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, STREAM_IPPROTO_IP);
    $pid = pcntl_fork();
    if ($pid < 0) {
        throw new RuntimeException('fork failed');
    }
    if ($pid === 0) {
        fclose($parent);
        $other = a08Db();
        $other->beginTransaction();
        fwrite($child, 'ready');
        $start = microtime(true);
        $authorized = $other->query("SELECT fn_get_locked_property_permission(1,1,1,'asset.transfer')")->fetchColumn();
        $elapsed = microtime(true) - $start;
        $other->rollBack();
        if (in_array($authorized, [false,'f','0',0], true) && $elapsed >= 0.45) {
            fwrite($child, "\nPASS " . round($elapsed, 2));
            exit(0);
        }
        fwrite($child, "\nFAIL result=" . var_export($authorized, true) . " duration=" . $elapsed);
        exit(1);
    }
    fclose($child);
    if (fread($parent, 5) !== 'ready') {
        throw new RuntimeException('child not ready');
    }
    usleep(650000);
    return [$parent,$pid];
});
$out = stream_get_contents($parent);
pcntl_waitpid($pid, $status);
if (!str_contains($out, 'PASS') || pcntl_wexitstatus($status) !== 0) {
    throw new RuntimeException('Revocation race: ' . $out);
}
echo 'PASS concurrent property revocation blocks and denies authorization (' . trim(substr($out, strpos($out, 'PASS') + 5)) . "s)\n";
