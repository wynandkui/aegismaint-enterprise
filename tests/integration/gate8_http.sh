#!/usr/bin/env bash
set -euo pipefail
base='http://127.0.0.1:55443'
jar="$(mktemp)"; headers="$(mktemp)"; response="$(mktemp)"
trap 'rm -f "$jar" "$headers" "$response"' EXIT
status="$(curl -s -o "$response" -w '%{http_code}' "$base/auth/session")"
[[ "$status" == 401 ]] || { echo "FAIL anonymous session $status"; exit 1; }
echo 'PASS anonymous access denied'
status="$(curl -s -o "$response" -w '%{http_code}' -H 'Origin: https://attacker.example' -H 'Content-Type: application/json' -d '{"login":"gate8.employee","password":"synthetic-password"}' "$base/auth/login")"
[[ "$status" == 403 ]] || { echo "FAIL incorrect origin $status"; exit 1; }
echo 'PASS HTTP origin rejected'
status="$(curl -s -D "$headers" -c "$jar" -o "$response" -w '%{http_code}' -H 'Origin: https://127.0.0.1:55443' -H 'Content-Type: application/json' -d '{"login":"gate8.employee","password":"synthetic-password"}' "$base/auth/login")"
[[ "$status" == 200 ]] || { echo "FAIL login $status $(cat "$response")"; exit 1; }
grep -qi 'Set-Cookie: __Host-aegismaint=.*secure; HttpOnly; SameSite=Strict' "$headers" || { echo 'FAIL cookie flags'; exit 1; }
csrf="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["csrf_token"])' "$response")"
echo 'PASS login and secure cookie attributes'
status="$(curl -s -b "$jar" -o "$response" -w '%{http_code}' "$base/auth/session")"
[[ "$status" == 200 ]] || { echo "FAIL session $status"; exit 1; }
echo 'PASS authenticated session'
status="$(curl -s -b "$jar" -o "$response" -w '%{http_code}' -H 'Origin: https://127.0.0.1:55443' -H 'Content-Type: application/json' -X POST "$base/auth/logout")"
[[ "$status" == 403 ]] || { echo "FAIL missing csrf $status"; exit 1; }
echo 'PASS missing CSRF denied'
status="$(curl -s -b "$jar" -o "$response" -w '%{http_code}' -H 'Origin: https://127.0.0.1:55443' -H 'Content-Type: application/json' -H "X-CSRF-Token: $csrf" -X POST "$base/auth/logout")"
[[ "$status" == 200 ]] || { echo "FAIL logout $status $(cat "$response")"; exit 1; }
echo 'PASS authenticated CSRF-protected logout'
status="$(curl -s -b "$jar" -o "$response" -w '%{http_code}' "$base/auth/session")"
[[ "$status" == 401 ]] || { echo "FAIL revoked session $status"; exit 1; }
echo 'PASS logged-out session rejected'
