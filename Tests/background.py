"""Drive the installed debug app through its normal transfer scheduler and verify bytes in Files."""
import hashlib
from range_fixture import origin
import os
import pathlib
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

def gate():
    started.set()
    return switched.wait(90)

container = pathlib.Path(sim("get_app_container",device,bundle,"data"))
def diagnostics():
    manifests = list(container.rglob("jobs.json"))
    return str([(str(p),p.read_text()[:3000]) for p in manifests])+str(seen)
with origin(payload,on_span=lambda a,b:seen.append((a,b)),before_body=gate,delay=.035) as server:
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
