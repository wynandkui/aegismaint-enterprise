#!/usr/bin/env bash
# DB-01A regression: OWNED BY does not make a sequence identity-backed.
# Only synthetic objects inside a transaction; the complete probe is rolled back.
set -euo pipefail
cd "$(dirname "$0")/../.."
db="${1:?Usage: db01a_sequence_ownership_regression.sh <isolated_database>}"
report=$(psql -X -q -A -t -F '|' -v ON_ERROR_STOP=1 -d "$db" <<'SQL'
BEGIN;
CREATE TABLE public.db01a_owned_sequence_probes (id bigint);
CREATE SEQUENCE public.bad_owned_counter OWNED BY public.db01a_owned_sequence_probes.id;
CREATE TABLE public.db01a_identity_probes (id bigint GENERATED ALWAYS AS IDENTITY);
\i tools/db01a_naming_audit.sql
ROLLBACK;
SQL
)
if [[ "$report" != *"public|bad_owned_counter|sequence|sequence prefix"* ]]; then
  echo 'FAIL: DB-01A audit missed misnamed manually owned sequence' >&2
  exit 1
fi
if [[ "$report" == *"db01a_identity_probes_id_seq"* ]]; then
  echo 'FAIL: DB-01A audit reported an identity-backed sequence' >&2
  exit 1
fi
rolled_back=$(psql -X -A -t -v ON_ERROR_STOP=1 -d "$db" -c "
  SELECT (
    to_regclass('public.bad_owned_counter') IS NULL
    AND to_regclass('public.db01a_owned_sequence_probes') IS NULL
    AND to_regclass('public.db01a_identity_probes') IS NULL
  )::int")
if [[ "$rolled_back" != '1' ]]; then
  echo 'FAIL: DB-01A synthetic sequence regression did not roll back' >&2
  exit 1
fi
echo 'PASS: DB-01A reports manually OWNED BY sequence, exempts identity sequence, rolls back synthetic objects'
