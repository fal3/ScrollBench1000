#!/usr/bin/env python3
"""LAN-binding wrapper around server/feed_server.py for physical iPhone runs."""
import importlib.util
import sys
from http.server import ThreadingHTTPServer
from pathlib import Path

root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("feed_server", root / "server" / "feed_server.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

bind = sys.argv[1] if len(sys.argv) > 1 else "0.0.0.0"
port = int(sys.argv[2]) if len(sys.argv) > 2 else 8787
srv = ThreadingHTTPServer((bind, port), mod.FeedHandler)
print(f"ScrollBench1000 LAN feed server listening on http://{bind}:{port}", flush=True)
try:
    srv.serve_forever()
except KeyboardInterrupt:
    pass
finally:
    srv.server_close()
