<?php

declare(strict_types=1);

require __DIR__ . '/../../src/Security/AuditContextSigner.php';
require __DIR__ . '/../../src/Security/AuditedTransaction.php';
use AegisMaint\Security\AuditContextSigner;
use AegisMaint\Security\AuditedTransaction;
$secret = getenv('AEGISMAINT_A11_SIGNING_SECRET');
$runtimePass = getenv('AEGISMAINT_A11_DB_PASSWORD');
$adminPass = getenv('AEGISMAINT_A11_ADMIN_PASSWORD');
if (!$secret || !$runtimePass || !$adminPass || !function_exists('pcntl_fork')) {
    fwrite(STDERR, "Missing test requirements\n");
    exit(2);
}
function connection(string $user, string $password): PDO
{
    return new PDO('pgsql:host=127.0.0.1;dbname=aegismaint_a11', $user, $password, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
}
function signer(string $secret): AuditContextSigner
{
    return new AuditContextSigner($secret, 'a11-php-test');
}
function revoke(PDO $pdo, bool $enabled): void
{
    $s = $pdo->prepare('SELECT public.fn_a11_admin_set_property_assignment(1,1,1,?)');
    $s->execute([$enabled ? 'true' : 'false']);
    $s->fetchColumn();
}
try {
    $initial = connection('aegismaint_a11_test', $runtimePass);
    $asset = (int)$initial->query('SELECT location_id FROM assets WHERE id=1')->fetchColumn();
    if ($asset !== 2) {
        throw new RuntimeException('Expected asset 1 at location 2');
    }
    unset($initial);
    $pair = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, 0);
    if ($pair === false) {
        throw new RuntimeException('IPC unavailable');
    }
    $pid = pcntl_fork();
    if ($pid < 0) {
        throw new RuntimeException('Fork failed');
    }
    if ($pid === 0) {
        fclose($pair[0]);
        try {
            $admin = connection('aegismaint_a11_admin_test', $adminPass);
            $transaction = new AuditedTransaction($admin, signer($secret));
            if (trim((string)fgets($pair[1])) !== "GO") {
                throw new RuntimeException("Missing transfer lock signal");
            }
            fwrite($pair[1], "READY\n");
            fflush($pair[1]);
            $transaction->execute('employee:2', 1, 'a11-race-revoke', static function (PDO $pdo): void {
                revoke($pdo, false);
            });
            fwrite($pair[1], "REVOKED\n");
            fflush($pair[1]);
            exit(0);
        } catch (Throwable $e) {
            fwrite($pair[1], "ERROR: " . $e->getMessage() . "\n");
            exit(1);
        }
    }
    fclose($pair[1]);
    $runtime = connection('aegismaint_a11_test', $runtimePass);
    $transaction = new AuditedTransaction($runtime, signer($secret));
    $blocked = false;
    $rows = $transaction->execute('employee:1', 1, 'a11-race-transfer', function (PDO $pdo) use ($pair, &$blocked): int {
        $pdo->query("SELECT set_config('aegismaint.transfer_employee_id','1',true)");
        $pdo->query("SELECT set_config('aegismaint.transfer_reason','A11 concurrency transfer',true)");
        $q = $pdo->prepare('UPDATE assets SET location_id=1 WHERE id=1 AND location_id=2');
        $q->execute();
        if ($q->rowCount() !== 1) {
            throw new RuntimeException('Transfer update failed');
        }
        stream_set_timeout($pair[0], 5);
        fwrite($pair[0], "GO\n");
        fflush($pair[0]);
        $ready = fgets($pair[0]);
        if (trim((string)$ready) !== 'READY') {
            throw new RuntimeException('Admin child not ready: ' . (string)$ready);
        }
        usleep(700000);
        $read = [$pair[0]];
        $write = [];
        $except = [];
        $count = stream_select($read, $write, $except, 0, 0);
        if ($count !== 0) {
            throw new RuntimeException('Revocation finished before transfer committed');
        }
        $blocked = true;
        return $q->rowCount();
    });
    $message = trim((string)fgets($pair[0]));
    pcntl_waitpid($pid, $status);
    if ($message !== 'REVOKED' || !pcntl_wifexited($status) || pcntl_wexitstatus($status) !== 0) {
        throw new RuntimeException('Revocation failed: ' . $message);
    }
    if (!$blocked || $rows !== 1) {
        throw new RuntimeException('Transfer did not hold authorization lock');
    }
    echo "PASS: Revocation waited for in-flight signed transfer commit\n";
    $denied = false;
    try {
        $transaction->execute('employee:1', 1, 'a11-race-post-revoke', static function (PDO $pdo): void {
             $pdo->query("SELECT set_config('aegismaint.transfer_employee_id','1',true)");
             $pdo->query("SELECT set_config('aegismaint.transfer_reason','A11 denied after revocation',true)");
             $pdo->exec('UPDATE assets SET location_id=2 WHERE id=1 AND location_id=1');
        });
    } catch (PDOException $e) {
        $denied = $e->getCode() === '42501';
    }
    if (!$denied) {
        throw new RuntimeException('Post-revocation transfer was not denied');
    }
    echo "PASS: Subsequent signed transfer denied after revocation [42501]\n";
    $admin = connection('aegismaint_a11_admin_test', $adminPass);
    (new AuditedTransaction($admin, signer($secret)))->execute('employee:2', 1, 'a11-race-restore-fixture', static function (PDO $pdo): void {
        revoke($pdo, true);
    });
    echo "PASS: Synthetic property assignment restored for subsequent tests\n";
    echo "RESULT: 3/3 PASS\n";
} catch (Throwable $e) {
    fwrite(STDERR, "FAIL: " . $e->getMessage() . "\n");
    exit(1);
}
