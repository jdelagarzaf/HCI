"""Local bridge between Relook and NVIDIA. Usage: python3 ponte_ia.py  (then Profilo > Relook AI in the local app)

The key is read from ~/.config/relook/nvidia.env and never reaches the browser, the logs or the repository.
It answers only on this Mac (127.0.0.1) and only to the local app: any other web page is refused, so nobody else spends the credit.
"""
import json, os, urllib.error, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORTA = 8124
APP = {'http://localhost:8123', 'http://127.0.0.1:8123'}
HOST = {f'127.0.0.1:{PORTA}', f'localhost:{PORTA}'}
MODELLO = os.environ.get('RELOOK_MODELLO', 'nvidia/nemotron-3.5-super-vl-120b-a12b')  # reads text and pictures
URL = 'https://integrate.api.nvidia.com/v1/chat/completions'
MAX = 4_000_000  # bytes: a 512 px photo is about 100 KB


def chiave():
    with open(os.path.expanduser('~/.config/relook/nvidia.env')) as f:
        for r in f:
            if r.startswith('NVIDIA_API_KEY='):
                return r.split('=', 1)[1].strip()
    raise SystemExit('NVIDIA_API_KEY manca in ~/.config/relook/nvidia.env')


class Ponte(BaseHTTPRequestHandler):
    def _ok(self):
        return self.headers.get('Origin') in APP and self.headers.get('Host') in HOST

    def _manda(self, stato, corpo=b''):
        self.send_response(stato)
        if self._ok():
            self.send_header('Access-Control-Allow-Origin', self.headers['Origin'])
            self.send_header('Access-Control-Allow-Headers', 'authorization, content-type')
            self.send_header('Vary', 'Origin')
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(corpo)))
        self.end_headers()
        self.wfile.write(corpo)

    def do_OPTIONS(self):
        self._manda(204 if self._ok() else 403)

    def do_POST(self):
        n = int(self.headers.get('Content-Length') or 0)
        if not self._ok() or self.path != '/v1/chat/completions':
            return self._manda(403)
        if not 0 < n <= MAX:
            return self._manda(413)
        try:
            d = json.loads(self.rfile.read(n))
            corpo = {'model': MODELLO, 'messages': d['messages'], 'temperature': .3, 'max_tokens': 900, 'chat_template_kwargs': {'enable_thinking': False}}
        except (ValueError, KeyError, TypeError):
            return self._manda(400)
        r = urllib.request.Request(URL, json.dumps(corpo).encode(), {'Authorization': 'Bearer ' + CHIAVE, 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(r, timeout=45) as x:
                self._manda(x.status, x.read())
        except urllib.error.HTTPError as e:
            self._manda(e.code, e.read())
        except OSError:
            self._manda(504)


if __name__ == '__main__':
    CHIAVE = chiave()
    print(f'Ponte pronto su http://127.0.0.1:{PORTA}/v1 · {MODELLO}', flush=True)
    ThreadingHTTPServer(('127.0.0.1', PORTA), Ponte).serve_forever()
