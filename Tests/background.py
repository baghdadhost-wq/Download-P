"""Drive the installed debug app through its normal transfer scheduler and verify bytes in Files."""
import hashlib
import json
import http.server
import os
import pathlib
import re
import subprocess
import threading
import time


device = os.environ["DEVICE"]
bundle = "com.baghdadhost.DownloadP"
payload = bytes(range(256)) * 65536
seen = []
started = threading.Event()
switched = threading.Event()
def sim(*args):
    return subprocess.check_output(["xcrun", "simctl", *args], text=True).strip()

class Fixture(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        span = self.headers.get("Range")
        start, end = 0, len(payload) - 1
        partial = span and self.path == "/parallel.bin"
        if partial:
            start, end = map(int, re.fullmatch(r"bytes=(\d+)-(\d+)", span).groups())
            seen.append((start, end))
        if not partial or end > 0:
            started.set()
        self.send_response(206 if partial else 200)
        self.send_header("ETag", '"fixture-v1"')
        if partial:
            self.send_header("Content-Range", f"bytes {start}-{end}/{len(payload)}")
        self.send_header("Content-Length", str(end-start+1))
        self.end_headers()
        if not partial or end > 0:
            if not switched.wait(90):
                return
        for pos in range(start, end+1, 65536):
            self.wfile.write(payload[pos:min(end+1,pos+65536)])
            time.sleep(.035)

server = http.server.ThreadingHTTPServer(("127.0.0.1",0),Fixture)
threading.Thread(target=server.serve_forever,daemon=True).start()
container = pathlib.Path(sim("get_app_container",device,bundle,"data"))
def diagnostics():
    manifests = list(container.rglob("jobs.json"))
    return str([(str(p),p.read_text()[:3000]) for p in manifests])+str(seen)
for name in ("parallel.bin","single.bin"):
    started.clear()
    switched.clear()
    sim("launch","--terminate-running-process",device,bundle,"-DownloadPTestURL",f"http://127.0.0.1:{server.server_port}/{name}")
    if not started.wait(90):
        raise AssertionError("No initial transfer: "+diagnostics())
    sim("launch",device,"com.apple.Preferences")
    switched.set()
    deadline = time.monotonic()+210
    while time.monotonic() < deadline:
        matches = list((container/"Documents").rglob(name))
        if matches:
            assert hashlib.sha256(matches[0].read_bytes()).digest()==hashlib.sha256(payload).digest()
            break
        time.sleep(1)
    else:
        raise AssertionError(f"{name} did not become available after switching apps: {diagnostics()}")
ranges = sorted((a,b) for a,b in seen if (a,b)!=(0,0))
assert len(ranges)>1 and ranges[0][0]==0 and ranges[-1][1]==len(payload)-1
assert all(a[1]+1==b[0] for a,b in zip(ranges,ranges[1:])), ranges
print("Verified full and ranged fallback paths, SHA-256 and gap-free partition.")
