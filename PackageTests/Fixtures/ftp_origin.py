"""Loopback passive FTP endpoint for native Apple transport tests."""
import socket
from socketserver import ThreadingTCPServer, StreamRequestHandler
import sys
from pathlib import Path

DATA = bytes(range(256))*300

class Handler(StreamRequestHandler):
    def handle(self):
        def reply(message):
            self.wfile.write((message+"\r\n").encode())
        reply("220 test FTP ready")
        listener=None
        user=""
        authenticated=False
        try:
            for raw in self.rfile:
                cmd,_,arg=raw.decode("ascii").strip().partition(" ")
                cmd=cmd.upper()
                if cmd=="USER":
                    user=arg;reply("331 Password required")
                elif cmd=="PASS":
                    authenticated=(user,arg)==("test","testpass")
                    reply("230 Logged in" if authenticated else "530 Denied")
                elif cmd=="QUIT":
                    reply("221 Bye");break
                elif not authenticated:
                    reply("530 Login first")
                elif cmd in ("TYPE","CWD","OPTS","NOOP"):
                    reply("200 OK")
                elif cmd=="PWD":
                    reply('257 "/"')
                elif cmd=="SYST":
                    reply("215 UNIX Type: L8")
                elif cmd=="SIZE":
                    reply(f"213 {len(DATA)}")
                elif cmd in ("EPSV","PASV"):
                    if listener:listener.close()
                    listener=socket.socket()
                    listener.bind(("127.0.0.1",0));listener.listen(1);listener.settimeout(4)
                    port=listener.getsockname()[1]
                    reply(f"229 Entering Extended Passive Mode (|||{port}|)" if cmd=="EPSV"
                          else f"227 Entering Passive Mode (127,0,0,1,{port//256},{port%256})")
                elif cmd=="RETR" and arg.lstrip("/")=="file.bin" and listener:
                    reply("150 Opening data channel")
                    with listener.accept()[0] as data:data.sendall(DATA)
                    reply("226 Transfer complete")
                else:
                    reply("550 Not available")
        finally:
            if listener:listener.close()

if __name__=="__main__":
    with ThreadingTCPServer(("127.0.0.1",0),Handler) as server:
        Path(sys.argv[1]).write_text(str(server.server_address[1]))
        server.serve_forever()
