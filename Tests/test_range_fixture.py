import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from range_fixture import origin, ETAG

class FixtureTests(unittest.TestCase):
    def test_real_partial_get_and_head(self):
        data=bytes(range(256))*1000
        with origin(data) as s:
            url=f"http://127.0.0.1:{s.server_port}/parallel.bin"
            for value,a,b in [("bytes=0-0",0,0),("bytes=65530-65541",65530,65541),("bytes=-2",len(data)-2,len(data)-1),("bytes=255998-",255998,255999)]:
                with urlopen(Request(url,headers={"Range":value,"If-Range":ETAG})) as r:
                    self.assertEqual((r.status,r.headers["Content-Range"],r.read()),(206,f"bytes {a}-{b}/{len(data)}",data[a:b+1]))
            with urlopen(Request(url,method="HEAD")) as r:
                self.assertEqual((int(r.headers["Content-Length"]),r.read()),(len(data),b""))
    def test_rejection_and_fallback(self):
        with origin(b"abc") as s:
            base=f"http://127.0.0.1:{s.server_port}/"
            for invalid in ["bytes=5-9","bytes=-0","bytes=2-0","bytes=0-1,2-3","garbage"]:
                with self.assertRaises(HTTPError) as e:
                    urlopen(Request(base+"parallel.bin",headers={"Range":invalid}))
                self.assertEqual(e.exception.code,416)
                self.assertEqual(e.exception.headers["Content-Range"],"bytes */3")
                e.exception.close()
            for name,headers in [("single.bin",{"Range":"bytes=0-0"}),("parallel.bin",{"Range":"bytes=0-0","If-Range":'"old"'})]:
                with urlopen(Request(base+name,headers=headers)) as r:
                    self.assertEqual((r.status,r.read()),(200,b"abc"))
    def test_empty(self):
        with origin(b"") as s:
            url=f"http://127.0.0.1:{s.server_port}/parallel.bin"
            with urlopen(url) as r:self.assertEqual(r.read(),b"")
            with self.assertRaises(HTTPError) as e:urlopen(Request(url,headers={"Range":"bytes=0-0"}))
            self.assertEqual(e.exception.code,416);e.exception.close()

    def test_redirect_malformed_and_changing_identity(self):
        with origin(b"abcd") as s:
            base=f"http://127.0.0.1:{s.server_port}"
            def get(path,**headers):
                return urlopen(Request(base+path,headers={"Range":"bytes=0-1",**headers}))
            with get("/redirect.bin") as r:
                self.assertTrue(r.url.endswith("/parallel.bin"))
                self.assertEqual((r.read(),r.headers["Content-Range"]),(b"ab","bytes 0-1/4"))
            with get("/malformed.bin") as r:
                self.assertEqual((r.status,r.headers["Content-Range"],r.read()),(206,"bytes 1-1/4",b"ab"))
            with get("/changing.bin") as r:
                old=r.headers["ETag"]; self.assertEqual(r.read(),b"ab")
            with get("/changing.bin",**{"If-Range":old}) as r:
                self.assertEqual(r.status,200)
                self.assertNotEqual(r.headers["ETag"],old)
                self.assertEqual(r.read(),bytes(x^255 for x in b"abcd"))

    def test_connection_loss_timeout_and_slow_peer(self):
        from http.client import IncompleteRead
        from threading import Event
        release=Event()
        with origin(b"abcdefgh",fault_gate=release) as s:
            base=f"http://127.0.0.1:{s.server_port}"
            with urlopen(base+"/truncated.bin",timeout=2) as r:
                with self.assertRaises(IncompleteRead) as caught:
                    r.read()
                self.assertEqual(caught.exception.partial,b"abcd")
            try:
                with urlopen(base+"/timeout.bin",timeout=.15) as r:
                    with self.assertRaises(TimeoutError):
                        r.read()
                with urlopen(base+"/slow.bin",timeout=2) as slow:
                    self.assertEqual(slow.read(1),b"a")
                    with urlopen(base+"/parallel.bin",timeout=2) as fast:
                        self.assertEqual(fast.read(),b"abcdefgh")
                    release.set()
                    self.assertEqual(slow.read(),b"bcdefgh")
            finally:
                release.set()
