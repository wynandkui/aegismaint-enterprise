#!/usr/bin/env python3
"""Offline signature of an A11 redacted audit manifest; prototype, not WORM retention."""
import argparse
import json
import pathlib
import subprocess
import sys


def run(*args):
    subprocess.run(args, check=True, capture_output=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['sign', 'verify'])
    parser.add_argument('--snapshot', required=True)
    parser.add_argument('--private-key', help='Custodian-only key, sign only')
    parser.add_argument('--trusted-public-key', help='Out-of-band pinned public key, verify only')
    args = parser.parse_args()
    directory = pathlib.Path(args.snapshot).resolve()
    manifest = directory / 'manifest.json'
    signature = directory / 'manifest.ed25519.sig'
    info = json.loads(manifest.read_text())
    if info.get('schema') != 'a11-redacted-metadata-v1' or not isinstance(info.get('root_sha256'), str) or len(info['root_sha256']) != 64:
        raise ValueError('Unsupported manifest')
    if args.action == 'sign':
        if not args.private_key or args.trusted_public_key:
            raise ValueError('Sign requires only --private-key')
        key = pathlib.Path(args.private_key).resolve()
        if key.is_relative_to(directory) or signature.exists():
            raise ValueError('Signing key must be outside snapshot; signature cannot be overwritten')
        run('openssl', 'pkeyutl', '-sign', '-rawin', '-inkey', str(key), '-in', str(manifest), '-out', str(signature))
        signature.chmod(0o600)
        print('PASS: Manifest signed by separate Ed25519 custodian key')
    else:
        if not args.trusted_public_key or args.private_key:
            raise ValueError('Verify requires only --trusted-public-key')
        key = pathlib.Path(args.trusted_public_key).resolve()
        if key.is_relative_to(directory):
            raise ValueError('Trusted public key must be pinned outside snapshot directory')
        run('openssl', 'pkeyutl', '-verify', '-rawin', '-pubin', '-inkey', str(key), '-in', str(manifest), '-sigfile', str(signature))
        print('PASS: Manifest signature verified against independently supplied public key')
        print('NOTE: Run audit_snapshot.py verify separately to check record chain; independent retention not established')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError, json.JSONDecodeError) as error:
        print(f'FAIL: {error}', file=sys.stderr)
        sys.exit(1)
