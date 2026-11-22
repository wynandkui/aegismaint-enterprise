<?php

// Test-only simulation of TLS termination. Bind PHP server to loopback only.
// Never deploy this router or use it in production.
$_SERVER['HTTPS'] = 'on';
require __DIR__ . '/../../public/index.php';
