<?php

declare(strict_types=1);

// Disposable PostgreSQL 17 only. Requires ext-pdo_pgsql and ext-pcntl.
$dsn = 'pgsql:host=127.0.0.1;port=55451;dbname=aegismaint_a04';
$secret = 'synthetic-only-key-for-a03';
function connectDb(string $dsn): PDO
{
    return new PDO($dsn, 'postgres', 'a04_synthetic_password', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
}
function signed(PDO $db, string $secret, string $request): void
{
    $db->beginTransaction();
    $actor = 'employee:1';
    $tenant = '1';
    $txid = (string)$db->query('SELECT txid_current()')->fetchColumn();
    $parts = [$actor, $tenant, $request, $txid];
    $payload = implode('', array_map(static fn(string $s): string => strlen($s) . ':' . $s, $parts));
    $settings = ['actor_ref' => $actor, 'tenant_id' => $tenant, 'request_id' => $request,
        'key_name' => 'a03-test', 'signature' => hash_hmac('sha256', $payload, $secret)];
    foreach ($settings as $key => $value) {
        $s = $db->prepare('SELECT set_config(:key,:value,true)');
        $s->execute(['key' => 'aegismaint.' . $key, 'value' => $value]);
    }
}
function assertConcurrent(string $name, callable $first, callable $second, string $dsn, string $secret): void
{
    $db = connectDb($dsn);
    signed($db, $secret, $name . '-parent');
    $first($db);
    [$p,$c] = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, STREAM_IPPROTO_IP);
    $pid = pcntl_fork();
    if ($pid === -1) {
        throw new RuntimeException('fork failed');
    }
    if ($pid === 0) {
        fclose($p);
        // New connection in child; never reuse parent's PDO after fork.
        $child = connectDb($dsn);
        signed($child, $secret, $name . '-child');
        fwrite($c, 'ready');
        $start = microtime(true);
        try {
            $second($child);
            fwrite($c, '\nUNEXPECTED_SUCCESS:' . (microtime(true) - $start));
            $child->rollBack();
            exit(2);
        } catch (PDOException $e) {
            $elapsed = microtime(true) - $start;
            $child->rollBack();
            fwrite($c, "\nREJECTED:" . $elapsed . ':' . $e->getCode());
            exit(0);
        }
    }
    fclose($c);
    $ready = fread($p, 5);
    if ($ready !== 'ready') {
        throw new RuntimeException('Child did not start');
    }
    usleep(650000);
    $db->commit();
    $output = stream_get_contents($p);
    pcntl_waitpid($pid, $status);
    if (!str_contains($output, 'REJECTED:') || pcntl_wexitstatus($status) !== 0) {
        throw new RuntimeException($name . ' unexpected child result: ' . $output);
    }
    $fields = explode(':', trim(substr($output, strpos($output, 'REJECTED:') + 9)));
    if ((float)$fields[0] < 0.45) {
        throw new RuntimeException($name . ' did not block for expected interval');
    }
    echo 'PASS ' . $name . ' concurrent conflicting operation waited and was rejected (' . round((float)$fields[0], 2) . "s)\n";
}
$db = connectDb($dsn);
signed($db, $secret, 'a05-fixtures');
$db->exec("INSERT INTO locations(tenant_id,property_id,code,name,location_type) VALUES (1,1,'A05D','Test D','plant'),(1,1,'A05E','Test E','plant')");
$ids = $db->query("SELECT id FROM locations WHERE code IN ('A05D','A05E') ORDER BY code")->fetchAll(PDO::FETCH_COLUMN);
$db->commit();
[$d,$e] = array_map('intval', $ids);
assertConcurrent(
    'meter-monotonicity',
    static fn(PDO $db) => $db->exec("INSERT INTO meter_readings(tenant_id,meter_id,reading_value,recorded_at,recorded_by_employee_id) VALUES(1,1,120,'2026-01-03 00:00:00+00',1)"),
    static fn(PDO $db) => $db->exec("INSERT INTO meter_readings(tenant_id,meter_id,reading_value,recorded_at,recorded_by_employee_id) VALUES(1,1,115,'2026-01-04 00:00:00+00',1)"),
    $dsn,
    $secret
);
assertConcurrent(
    'location-cycle',
    static fn(PDO $db) => $db->exec("UPDATE locations SET parent_location_id=$e WHERE id=$d"),
    static fn(PDO $db) => $db->exec("UPDATE locations SET parent_location_id=$d WHERE id=$e"),
    $dsn,
    $secret
);
echo "A05 CONCURRENT TESTS PASS\n";
