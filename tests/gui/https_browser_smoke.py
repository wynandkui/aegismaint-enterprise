#!/usr/bin/env python3
"""Disposable real TLS Chrome smoke of UI safe defaults, no production DB."""
import http.server
import pathlib
import ssl
import subprocess
import tempfile
import threading
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parents[2]

class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT / 'public'), **kwargs)

    def do_GET(self):
        path = urllib.parse.urlsplit(self.path).path
        if path == '/':
            self.path = '/app.html'
        if path == '/auth/session':
            self.send_response(401)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(b'{"error":"Unauthorized"}')
            return
        super().do_GET()

    def log_message(self, *_args):
        pass

with tempfile.TemporaryDirectory(prefix='aegis-gui01-') as tmp:
    cert, key = pathlib.Path(tmp) / 'cert.pem', pathlib.Path(tmp) / 'key.pem'
    subprocess.run(['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes',
                    '-days', '1', '-subj', '/CN=localhost', '-keyout', str(key),
                    '-out', str(cert)], check=True, stdout=subprocess.DEVNULL,
                   stderr=subprocess.DEVNULL)
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(str(cert), str(key))
    server.socket = context.wrap_socket(server.socket, server_side=True)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        result = subprocess.run([
            'google-chrome', '--headless', '--no-sandbox', '--disable-gpu',
            '--disable-dev-shm-usage', '--ignore-certificate-errors',
            '--disable-background-networking', '--virtual-time-budget=2500',
            '--user-data-dir=' + tmp + '/chrome', '--dump-dom',
            'https://localhost:' + str(server.server_port) + '/'
        ], capture_output=True, text=True, timeout=35)
        html = result.stdout
        checks = {
            'real HTTPS browser rendered CMMS workspace': 'AegisMaint Enterprise | Development Workspace' in html,
            'session denied without login': 'Not signed in' in html,
            'work request submit stays disabled': 'class="primary workflow-submit" type="submit" disabled' in html,
            'operational navigation rendered': 'Work-order management' in html,
        }
        for label, ok in checks.items():
            print(('PASS' if ok else 'FAIL') + ': ' + label)
        if result.returncode or not all(checks.values()):
            raise SystemExit('GUI-01 HTTPS browser smoke failed; browser stderr tail: ' + result.stderr[-600:])
    finally:
        server.shutdown()
