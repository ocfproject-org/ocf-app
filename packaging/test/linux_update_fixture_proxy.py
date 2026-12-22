#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Private, non-forwarding HTTPS fixture. Never use outside an ephemeral runner."""
import hashlib
import http.server
import json
import os
from pathlib import Path
import socket
import ssl
import sys
from urllib.parse import urlsplit

work, artifact = map(Path, sys.argv[1:])
assert os.environ.get('GITHUB_ACTIONS') == 'true' and os.environ.get('RUNNER_ENVIRONMENT') == 'github-hosted'
tag = 'v0.1.0-alpha.900002'
name = 'ocf-preview_0.1.0-alpha.900002_linux_amd64.deb'
checksum = 'SHA256SUMS-linux.txt'
root = '/ocfproject-org/ocf-app/releases'
download = f'{root}/download/{tag}/'
sha = lambda value: hashlib.sha256(value).hexdigest()
with artifact.open('rb') as f:
    digest = hashlib.file_digest(f, 'sha256').hexdigest()
receipt = f'{digest}  {name}\n'.encode()
source, prior = 'a' * 40, 'b' * 40
notes = f'# OCF App {tag[1:]}\n\nTest release.\n\n## Fixes\n\n- Local CI fixture only.\n\nSource: {source}\nPrevious release source: {prior}\n'

def asset(filename, size, digest):
    return {'name': filename, 'size': size, 'digest': 'sha256:' + digest,
            'state': 'uploaded', 'browser_download_url': 'https://github.com' + download + filename}

release = {'id': 1, 'url': f'https://api.github.com/repos{root}/1',
           'html_url': f'https://github.com{root}/tag/{tag}', 'target_commitish': source,
           'tag_name': tag, 'draft': False, 'prerelease': True, 'published_at': '2026-12-18T20:00:00Z',
           'body': notes + '\n## Desktop downloads\n'
           '- **Linux:** unsigned Debian package for Ubuntu/Pop!_OS 24.04 x86-64.\n'
           f'<!-- ocf-desktop-release-source:{source} -->\n'
           f'<!-- ocf-release-plan:v1 {tag} {source} {prior} {sha(notes.encode())} {"d" * 64} -->',
           'assets': [asset(name, artifact.stat().st_size, digest), asset(checksum, len(receipt), sha(receipt))]}

allowed = {'api.github.com', 'github.com', 'release-assets.githubusercontent.com'}
tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
tls.load_cert_chain(work / 'leaf.crt', work / 'leaf.key')

class Fixture(http.server.BaseHTTPRequestHandler):
    def do_CONNECT(self):
        host = self.path.removesuffix(':443')
        if self.path != f'{host}:443' or host not in allowed:
            self.send_error(403)
            return
        self.connection.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self.send_response_only(200, 'Connection established')
        self.end_headers()
        self.wfile.flush()
        self.rfile.close()
        self.wfile.close()
        with tls.wrap_socket(self.connection, server_side=True) as conn:
            self.connection = conn
            self.rfile = conn.makefile('rb')
            self.wfile = http.server.socketserver._SocketWriter(conn)
            self.fixture_host = host
            self.handle_one_request()
        self.close_connection = True

    def do_GET(self):
        host = self.headers.get('Host')
        if host not in allowed or host != getattr(self, 'fixture_host', None):
            self.send_error(403)
            return
        endpoint = urlsplit(self.path)
        with (work / 'requests').open('a') as log:
            print(host, self.path, file=log, flush=True)
        if host == 'api.github.com' and endpoint.path == '/repos' + root and endpoint.query in {
            f'per_page=5&page={i}' for i in range(1, 5)
        }:
            self.reply(json.dumps([release] if endpoint.query.endswith('=1') else []).encode())
        elif host == 'api.github.com' and self.path == f'/repos{root}/tags/{tag}':
            self.reply(json.dumps(release).encode())
        elif host == 'github.com' and self.path == download + checksum:
            self.reply(receipt)
        elif host == 'github.com' and self.path == download + name:
            self.send_response(302)
            self.send_header('Location', f'https://release-assets.githubusercontent.com/{name}')
            self.send_header('Content-Length', '0')
            self.end_headers()
        elif host == 'release-assets.githubusercontent.com' and self.path == '/' + name:
            self.send_response(200)
            self.send_header('Content-Length', str(artifact.stat().st_size))
            self.end_headers()
            with artifact.open('rb') as f:
                while chunk := f.read(65536):
                    self.connection.sendall(chunk)
            print(f'Fixture CDN completed {artifact.stat().st_size} bytes', flush=True)
        else:
            self.send_error(404)

    def reply(self, data):
        self.send_response(200)
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Fixture)
(work / 'port').write_text(str(server.server_port))
server.serve_forever()
