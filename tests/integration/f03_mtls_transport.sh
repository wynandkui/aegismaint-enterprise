#!/usr/bin/env bash
# Synthetic transport acceptance. No database or production credentials required.
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp="$(mktemp -d)"
server_pid=""
cleanup() {
  if [[ -n "$server_pid" ]]; then kill "$server_pid" 2>/dev/null || true; wait "$server_pid" 2>/dev/null || true; fi
  rm -rf "$tmp"
}
trap cleanup EXIT
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$tmp/ca.key" -out "$tmp/ca.crt" -days 1 -subj '/CN=AegisMaint synthetic CI CA' >/dev/null 2>&1
openssl req -newkey rsa:2048 -nodes -keyout "$tmp/server.key" -out "$tmp/server.csr" -subj '/CN=issuer.internal' >/dev/null 2>&1
printf 'subjectAltName=DNS:issuer.internal\nextendedKeyUsage=serverAuth\n' > "$tmp/server.ext"
openssl x509 -req -in "$tmp/server.csr" -CA "$tmp/ca.crt" -CAkey "$tmp/ca.key" -CAcreateserial -out "$tmp/server.crt" -days 1 -extfile "$tmp/server.ext" >/dev/null 2>&1
openssl req -newkey rsa:2048 -nodes -keyout "$tmp/client.key" -out "$tmp/client.csr" -subj '/CN=synthetic-app-client' >/dev/null 2>&1
printf 'extendedKeyUsage=clientAuth\n' > "$tmp/client.ext"
openssl x509 -req -in "$tmp/client.csr" -CA "$tmp/ca.crt" -CAkey "$tmp/ca.key" -CAcreateserial -out "$tmp/client.crt" -days 1 -extfile "$tmp/client.ext" >/dev/null 2>&1
# Nginx's actual mTLS server config is validated with a synthetic FastCGI target.
mkdir -p "$tmp/conf"
sed -e "s|/run/issuer-tls/server.crt|$tmp/server.crt|" \
    -e "s|/run/issuer-tls/server.key|$tmp/server.key|" \
    -e "s|/run/issuer-tls/clients-ca.crt|$tmp/ca.crt|" \
    -e '/^[[:space:]]*include fastcgi_params;[[:space:]]*$/d' \
    -e '/^[[:space:]]*fastcgi_param /d' \
    -e 's|fastcgi_pass issuer-php:9000;|return 204;|' \
    -e 's|listen 8443 ssl;|listen 127.0.0.1:18443 ssl;|' issuer/nginx.conf > "$tmp/conf/nginx.conf"
# Avoid the runner's system nginx PID/log locations; test must be unprivileged.
mkdir -p "$tmp/nginx-body" "$tmp/nginx-proxy" "$tmp/nginx-fastcgi" "$tmp/nginx-uwsgi" "$tmp/nginx-scgi"
sed -i "1i pid $tmp/nginx.pid;\nerror_log $tmp/nginx-error.log;" "$tmp/conf/nginx.conf"
sed -i "/^http {/a\\  client_body_temp_path $tmp/nginx-body;\n  proxy_temp_path $tmp/nginx-proxy;\n  fastcgi_temp_path $tmp/nginx-fastcgi;\n  uwsgi_temp_path $tmp/nginx-uwsgi;\n  scgi_temp_path $tmp/nginx-scgi;" "$tmp/conf/nginx.conf"
nginx -t -c "$tmp/conf/nginx.conf"
nginx -c "$tmp/conf/nginx.conf" -g 'daemon off;' >"$tmp/nginx.log" 2>&1 &
server_pid=$!
for attempt in $(seq 1 30); do
  if curl -ks --connect-timeout 1 https://127.0.0.1:18443/ >/dev/null 2>&1; then break; fi
  sleep 0.1
done
base=(curl --silent --show-error --output /dev/null --write-out '%{http_code}' --resolve issuer.internal:18443:127.0.0.1 --cacert "$tmp/ca.crt" --noproxy '*' -X POST -H 'Content-Type: application/json' --data '{"login":"synthetic","password":"synthetic"}')
without="$("${base[@]}" https://issuer.internal:18443/internal/v1/sessions)"
if [[ "$without" == 204 ]]; then echo 'FAIL: client certificate not required' >&2; exit 1; fi
with="$("${base[@]}" --cert "$tmp/client.crt" --key "$tmp/client.key" https://issuer.internal:18443/internal/v1/sessions)"
if [[ "$with" != 204 ]]; then echo "FAIL: trusted client certificate rejected: $with" >&2; exit 1; fi
# A client signed by an unrelated CA must not be admitted.
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$tmp/untrusted.key" -out "$tmp/untrusted.crt" -days 1 -subj '/CN=untrusted synthetic client' >/dev/null 2>&1
untrusted="$("${base[@]}" --cert "$tmp/untrusted.crt" --key "$tmp/untrusted.key" https://issuer.internal:18443/internal/v1/sessions || true)"
if [[ "$untrusted" == 204 ]]; then echo 'FAIL: untrusted client certificate accepted' >&2; exit 1; fi
printf 'PASS: nginx rejects missing and untrusted certificates and accepts a trusted synthetic client certificate\n'
