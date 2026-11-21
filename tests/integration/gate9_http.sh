#!/usr/bin/env bash
set -euo pipefail
base=http://127.0.0.1:55445
response="$(mktemp)"; jar="$(mktemp)"; trap 'rm -f "$response" "$jar"' EXIT
check() { local expected="$1" actual="$2" description="$3"; [[ "$actual" == "$expected" ]] || { echo "FAIL $description expected $expected got $actual: $(cat "$response")"; exit 1; }; echo "PASS $description"; }
status="$(curl -s -o "$response" -w '%{http_code}' -H 'Host: attacker.example' "$base/auth/session")"; check 421 "$status" 'host header spoof rejected'
status="$(curl -s -o "$response" -w '%{http_code}' "$base/auth/session")"; check 401 "$status" 'anonymous session rejected under restricted role'
status="$(curl -s -o "$response" -w '%{http_code}' -H 'Origin: https://attacker.example' -H 'Content-Type: application/json' -d '{"login":"gate9.employee","password":"synthetic-password"}' "$base/auth/login")"; check 403 "$status" 'hostile origin rejected'
status="$(curl -s -c "$jar" -o "$response" -w '%{http_code}' -H 'Origin: https://127.0.0.1:55445' -H 'Content-Type: application/json' -d '{"login":"gate9.employee","password":"wrong"}' "$base/auth/login")"; check 401 "$status" 'invalid credentials rejected'
status="$(curl -s -c "$jar" -o "$response" -w '%{http_code}' -H 'Origin: https://127.0.0.1:55445' -H 'Content-Type: application/json' -d '{"login":"gate9.employee","password":"synthetic-password"}' "$base/auth/login")"; check 200 "$status" 'restricted-role login successful'
csrf="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["csrf_token"])' "$response")"
status="$(curl -s -b "$jar" -o "$response" -w '%{http_code}' -H 'Origin: https://127.0.0.1:55445' -H 'Content-Type: application/json' -X POST "$base/auth/logout")"; check 403 "$status" 'missing csrf rejected'
status="$(curl -s -b "$jar" -o "$response" -w '%{http_code}' -H 'Origin: https://127.0.0.1:55445' -H 'Content-Type: application/json' -H "X-CSRF-Token: $csrf" -X POST "$base/auth/logout")"; check 200 "$status" 'logout accepted'
status="$(curl -s -b "$jar" -o "$response" -w '%{http_code}' "$base/auth/session")"; check 401 "$status" 'revoked session rejected'
