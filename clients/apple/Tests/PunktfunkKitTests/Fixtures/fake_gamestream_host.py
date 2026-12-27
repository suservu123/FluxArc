# A stand-in GameStream host for MoonlightTests: the server half of pairing, the app list and launch.
# It follows punktfunk's host (crates/host/punktfunk-host/src/gamestream). No video.
import hashlib, http.server, os, ssl, subprocess, sys, tempfile, threading, urllib.parse, base64, atexit, shutil

# argv[1]: the client's identity directory. Prints `ready`; reads the PIN from stdin.
OPENSSL = '/usr/bin/openssl'
identity = sys.argv[1]
tmp = tempfile.mkdtemp()
atexit.register(shutil.rmtree, tmp, True)
sha = lambda *a: hashlib.sha256(b''.join(a)).digest()

def ssl_run(*args, data=None):
    return subprocess.run([OPENSSL, *args], input=data, capture_output=True, check=True).stdout
def aes(data, key, decrypt=False):
    return ssl_run('enc', '-aes-128-ecb', '-nopad', '-K', key.hex(), *(['-d'] if decrypt else []), data=data)
def body(pem):
    return base64.b64decode(''.join(l for l in pem.splitlines() if not l.startswith('-----')))
def sign(data):
    return ssl_run('dgst', '-sha256', '-sign', tmp + '/key.pem', data=data)
def verify(pubkey_cert, data, signature):
    open(tmp + '/pub.pem', 'wb').write(ssl_run('x509', '-pubkey', '-noout', data=pubkey_cert.encode()))
    open(tmp + '/sig', 'wb').write(signature)
    ssl_run('dgst', '-sha256', '-verify', tmp + '/pub.pem', '-signature', tmp + '/sig', data=data)

ssl_run('req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1', '-subj', '/CN=fake', '-keyout', tmp + '/key.pem', '-out', tmp + '/cert.pem')
server_pem = open(tmp + '/cert.pem').read()
state = {'pin': None, 'paired': False, 'log': []}
APPS = '<App><AppTitle>Desktop</AppTitle><ID>1</ID></App><App><AppTitle>Ratchet &amp; Clank</AppTitle><ID>2</ID></App>'

def answer(path, q, https):
    if path == '/pair':
        if q.get('phrase') == 'getservercert':
            state['pin_ready'].wait(10)
            state['key'] = sha(bytes.fromhex(q['salt']), state['pin'].encode())[:16]
            state['client'] = bytes.fromhex(q['clientcert']).decode()
            return f'<paired>1</paired><plaincert>{server_pem.encode().hex()}</plaincert>'
        if q.get('phrase') == 'pairchallenge':
            return f'<paired>{int(https and state["paired"])}</paired>'
        key = state['key']
        if 'clientchallenge' in q:
            challenge = aes(bytes.fromhex(q['clientchallenge']), key, decrypt=True)[:16]
            state['secret'], state['challenge'] = os.urandom(16), os.urandom(16)
            reply = sha(challenge, body(server_pem)[-256:], state['secret']) + state['challenge']
            return f'<paired>1</paired><challengeresponse>{aes(reply, key).hex()}</challengeresponse>'
        if 'serverchallengeresp' in q:
            state['hash'] = aes(bytes.fromhex(q['serverchallengeresp']), key, decrypt=True)[:32]
            return f'<paired>1</paired><pairingsecret>{(state["secret"] + sign(state["secret"])).hex()}</pairingsecret>'
        if 'clientpairingsecret' in q:
            data = bytes.fromhex(q['clientpairingsecret'])
            ok = sha(state['challenge'], body(state['client'])[-256:], data[:16]) == state['hash']
            verify(state['client'], data[:16], data[16:])
            state['paired'] = ok
            return f'<paired>{int(ok)}</paired>'
    if not (https and state['paired']):
        return None
    if path == '/serverinfo':
        return '<appversion>7.1.431.0</appversion><GfeVersion>3.23.0.74</GfeVersion><ServerCodecModeSupport>1</ServerCodecModeSupport><currentgame>0</currentgame>'
    if path == '/applist':
        return APPS
    if path == '/bitrate' and state['takes_rates'] and 'clientname' in q:
        return f"<bitrate>{min(int(q['bitrate']), 80000)}</bitrate>"
    if path == '/launch' and all(k in q for k in ('rikey', 'rikeyid', 'mode', 'appid')):
        return '<sessionUrl0>rtsp://127.0.0.1:1</sessionUrl0><gamesession>1</gamesession>'

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        url = urllib.parse.urlsplit(self.path)
        q = dict(urllib.parse.parse_qsl(url.query))
        state['log'].append(url.path)
        state['takes_rates'] = state.get('takes_rates') or url.path == '/applist'
        found = answer(url.path, q, self.server.server_port == 47984)
        reply = f'<?xml version="1.0"?><root status_code="{200 if found is not None else 401}">{found or ""}</root>'
        self.send_response(200)
        self.end_headers()
        self.wfile.write(reply.encode())
    def log_message(self, *a):
        pass

def serve():
    state['pin_ready'] = threading.Event()
    plain = http.server.ThreadingHTTPServer(('127.0.0.1', 47989), Handler)
    secure = http.server.ThreadingHTTPServer(('127.0.0.1', 47984), Handler)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(tmp + '/cert.pem', tmp + '/key.pem')
    context.verify_mode = ssl.CERT_REQUIRED
    context.load_verify_locations(identity + '/client.pem')
    secure.socket = context.wrap_socket(secure.socket, server_side=True)
    for server in (plain, secure):
        threading.Thread(target=server.serve_forever, daemon=True).start()

serve()
print('ready', flush=True)
for line in sys.stdin:
    state['pin'] = line.strip()
    state['pin_ready'].set()
