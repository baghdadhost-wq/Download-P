"""Deterministic HTTP origin for transfer tests. Binds only to loopback."""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import re
from threading import Thread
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
def origin(payload, *, on_span=None, before_body=None, delay=0):
    class Handler(BaseHTTPRequestHandler):
        def do_HEAD(self):
            self.serve(False)
        def do_GET(self):
            self.serve(True)
        def serve(self, body):
            if self.path not in ("/single.bin","/parallel.bin"):
                self.send_error(404); return
            header = self.headers.get("Range")
            partial = bool(header and self.path == "/parallel.bin" and self.headers.get("If-Range",ETAG) == ETAG)
            length = len(payload)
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
            self.send_header("ETag",ETAG)
            if partial:
                self.send_header("Content-Range",f"bytes {start}-{end}/{length}")
            self.send_header("Content-Length",str(end-start+1))
            self.end_headers()
            if not body:
                return
            if before_body and (not partial or (start,end)!=(0,0)) and not before_body():
                return
            for pos in range(start,end+1,65536):
                self.wfile.write(payload[pos:min(end+1,pos+65536)])
                if delay:
                    time.sleep(delay)
    server = ThreadingHTTPServer(("127.0.0.1",0),Handler)
    thread = Thread(target=server.serve_forever,kwargs={"poll_interval":.03},daemon=True)
    thread.start()
    try:
        yield server
    finally:
        server.shutdown(); server.server_close(); thread.join()
