<?php

declare(strict_types=1);

/** Isolated A11 forensic archive prototype; requires separately approved custody in production. */
if (PHP_SAPI !== 'cli' || $argc !== 3 || !in_array($argv[1], ['encrypt', 'verify', 'restore-jsonl'], true)) {
    fwrite(STDERR, "Usage: php tools/forensic_archive.php encrypt|verify|restore-jsonl /absolute/output.json\n");
    exit(2);
}

try {
    $path = $argv[2];
    if (!str_starts_with($path, '/')) {
        throw new RuntimeException('Absolute archive path required');
    }
    $secret = getenv('AEGISMAINT_FORENSIC_TEST_PASSPHRASE');
    if ($secret === false || strlen($secret) < 32) {
        throw new RuntimeException('A separate test passphrase of at least 32 bytes is required');
    }
    if ($argv[1] === 'encrypt') {
        if (file_exists($path) || is_link($path)) {
            throw new RuntimeException('Refusing to overwrite existing archive');
        }
        $plaintext = stream_get_contents(STDIN);
        if ($plaintext === false || strlen($plaintext) === 0) {
            throw new RuntimeException('Empty forensic export refused');
        }
        $lines = explode("\n", rtrim($plaintext, "\n"));
        $previous = 0;
        foreach ($lines as $line) {
            $record = json_decode($line, true, 512, JSON_THROW_ON_ERROR);
            foreach (['id', 'tenant_id', 'entity_table', 'entity_id', 'operation', 'actor_ref', 'request_id', 'occurred_at', 'before_data', 'after_data'] as $field) {
                if (!array_key_exists($field, $record)) {
                    throw new RuntimeException('Incomplete forensic row');
                }
            }
            $id = filter_var($record['id'], FILTER_VALIDATE_INT);
            if ($id === false || $id <= $previous) {
                throw new RuntimeException('Forensic audit IDs must increase');
            }
            $previous = $id;
        }
        $salt = random_bytes(16);
        $nonce = random_bytes(12);
        $key = hash_pbkdf2('sha256', $secret, $salt, 600000, 32, true);
        $header = ['schema' => 'a11-forensic-aes256gcm-v1', 'rows' => count($lines), 'last_id' => $previous];
        $aad = json_encode($header, JSON_THROW_ON_ERROR);
        $ciphertext = openssl_encrypt($plaintext, 'aes-256-gcm', $key, OPENSSL_RAW_DATA, $nonce, $tag, $aad, 16);
        if ($ciphertext === false) {
            throw new RuntimeException('Encryption failed');
        }
        $envelope = $header + ['salt' => base64_encode($salt), 'nonce' => base64_encode($nonce), 'tag' => base64_encode($tag), 'ciphertext' => base64_encode($ciphertext)];
        $handle = fopen($path, 'x');
        if ($handle === false) {
            throw new RuntimeException('Cannot create archive');
        }
        chmod($path, 0600);
        fwrite($handle, json_encode($envelope, JSON_THROW_ON_ERROR) . "\n");
        fclose($handle);
        echo 'PASS: Encrypted forensic archive created (' . count($lines) . " records)\n";
    } else {
        $envelope = json_decode((string) file_get_contents($path), true, 512, JSON_THROW_ON_ERROR);
        if (($envelope['schema'] ?? '') !== 'a11-forensic-aes256gcm-v1') {
            throw new RuntimeException('Unknown archive schema');
        }
        $header = array_intersect_key($envelope, array_flip(['schema', 'rows', 'last_id']));
        $aad = json_encode($header, JSON_THROW_ON_ERROR);
        $salt = base64_decode($envelope['salt'], true);
        $nonce = base64_decode($envelope['nonce'], true);
        $tag = base64_decode($envelope['tag'], true);
        $ciphertext = base64_decode($envelope['ciphertext'], true);
        if ($salt === false || strlen($salt) !== 16 || $nonce === false || strlen($nonce) !== 12 || $tag === false || strlen($tag) !== 16 || $ciphertext === false) {
            throw new RuntimeException('Invalid archive envelope');
        }
        $key = hash_pbkdf2('sha256', $secret, $salt, 600000, 32, true);
        $plaintext = openssl_decrypt($ciphertext, 'aes-256-gcm', $key, OPENSSL_RAW_DATA, $nonce, $tag, $aad);
        if ($plaintext === false) {
            throw new RuntimeException('Archive authentication failed');
        }
        $lines = explode("\n", rtrim($plaintext, "\n"));
        if (count($lines) !== $envelope['rows']) {
            throw new RuntimeException('Archive row count mismatch');
        }
        $last = json_decode(end($lines), true, 512, JSON_THROW_ON_ERROR);
        if (($last['id'] ?? null) != $envelope['last_id']) {
            throw new RuntimeException('Archive last ID mismatch');
        }
        if ($argv[1] === 'restore-jsonl') {
            if (getenv('AEGISMAINT_FORENSIC_ALLOW_RESTORE') !== 'isolated-a11-restore-only') {
                throw new RuntimeException('Restore requires explicit isolated test authorization');
            }
            foreach ($lines as $line) {
                $record = json_decode($line, true, 512, JSON_THROW_ON_ERROR);
                foreach (['id', 'tenant_id', 'entity_table', 'entity_id', 'operation', 'actor_ref', 'request_id', 'occurred_at', 'before_data', 'after_data'] as $field) {
                    if (!array_key_exists($field, $record)) {
                        throw new RuntimeException('Incomplete restored forensic row');
                    }
                }
            }
            fwrite(STDOUT, $plaintext);
        } else {
            echo 'PASS: Authenticated encrypted archive restored in memory (' . count($lines) . " records)\n";
        }
    }
} catch (Throwable $error) {
    fwrite(STDERR, 'FAIL: ' . $error->getMessage() . "\n");
    exit(1);
}
