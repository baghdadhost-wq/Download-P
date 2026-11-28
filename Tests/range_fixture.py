"""Deterministic HTTP origin for transfer tests. Binds only to loopback."""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import re
from threading import Lock, Thread
import time

ETAG = '"fixture-v1"'

def bounds(value, length):
    match = re.fullmatch(r"bytes=(\d*)-(\d*)", value)
    if not match or not length:
        raise ValueError("invalid range")
    first, last = match.groups()
    if not first:
        if not last or int(last) == 0:
            raise ValueError("empty suffix")
        return max(0, length-int(last)), length-1
    start = int(first)
    end = min(int(last), length-1) if last else length-1
    if not 0 <= start <= end:
        raise ValueError("unsatisfiable range")
    return start, end

@contextmanager
def origin(payload, *, on_span=None, before_body=None, delay=0, fault_gate=None):
    revisions = 0
    revision_lock = Lock()
    class Handler(BaseHTTPRequestHandler):
        def do_HEAD(self):
            self.serve(False)
        def do_GET(self):
            self.serve(True)
        def serve(self, body):
            nonlocal revisions
            if self.path == "/redirect.bin":
                self.send_response(307)
                self.send_header("Location","/parallel.bin")
                self.send_header("Content-Length","0")
                self.end_headers()
                return
            if self.path not in ("/single.bin","/parallel.bin","/malformed.bin","/changing.bin","/truncated.bin","/timeout.bin","/slow.bin"):
                self.send_error(404); return
            tag = ETAG
            content = payload
            if self.path == "/changing.bin":
                with revision_lock:
                    revisions += 1
                    if revisions > 1:
                        tag = '"fixture-v2"'
                        content = bytes(byte ^ 255 for byte in payload)
            header = self.headers.get("Range")
            partial = bool(header and self.path != "/single.bin" and self.headers.get("If-Range",tag) == tag)
            length = len(content)
            start,end = 0,length-1
            if partial:
                try:
                    start,end = bounds(header,length)
                except ValueError:
                    self.send_response(416)
                    self.send_header("Content-Range",f"bytes */{length}")
                    self.send_header("Content-Length","0")
                    self.end_headers()
                    return
                if body and on_span:
                    on_span(start,end)
            self.send_response(206 if partial else 200)
            self.send_header("ETag",tag)
            if partial:
                reported_start = start+1 if self.path == "/malformed.bin" else start
                self.send_header("Content-Range",f"bytes {reported_start}-{end}/{length}")
            self.send_header("Content-Length",str(end-start+1))
            self.end_headers()
            if not body:
                return
            if before_body and (not partial or (start,end)!=(0,0)) and not before_body():
                return
            if self.path == "/truncated.bin":
                self.wfile.write(content[start:start+(end-start+1)//2])
                self.close_connection = True
                return
            if self.path in ("/timeout.bin","/slow.bin") and fault_gate is not None:
                if self.path == "/slow.bin" and end >= start:
                    self.wfile.write(content[start:start+1])
                    self.wfile.flush()
                    start += 1
                if not fault_gate.wait(10):
                    return
            for pos in range(start,end+1,65536):
                try:
                    self.wfile.write(content[pos:min(end+1,pos+65536)])
                except (BrokenPipeError,ConnectionResetError):
                    return
                if delay:
                    time.sleep(delay)
    server = ThreadingHTTPServer(("127.0.0.1",0),Handler)
    thread = Thread(target=server.serve_forever,kwargs={"poll_interval":.03},daemon=True)
    thread.start()
    try:
        yield server
    finally:
        server.shutdown(); server.server_close(); thread.join()
