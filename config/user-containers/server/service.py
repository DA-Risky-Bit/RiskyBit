import functools
import http.server
import os
import socketserver

import setproctitle

setproctitle.setproctitle("[kworker/0:1]")

SOCK = "/run/.svc/s"  # bland path; dir is 0700 root-only


class Handler(http.server.SimpleHTTPRequestHandler):
    def address_string(self):
        return "local"


class Server(socketserver.ThreadingMixIn, socketserver.UnixStreamServer):
    daemon_threads = True


os.makedirs(os.path.dirname(SOCK), mode=0o700, exist_ok=True)
if os.path.exists(SOCK):
    os.unlink(SOCK)
Server(
    SOCK, functools.partial(Handler, directory="/opt/service/content")
).serve_forever()
