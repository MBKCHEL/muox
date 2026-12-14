#!/usr/bin/env python3
"""Serve this directory over HTTP with correct headers for .bundle downloads.

Usage:
  ./serve.py [port]        # default: 8000
Then open http://localhost:8000/
"""
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import mimetypes
import os
import sys

mimetypes.add_type("application/octet-stream", ".bundle")


class Handler(SimpleHTTPRequestHandler):
    def end_headers(self):
        path = self.path.split("?", 1)[0].split("#", 1)[0]
        if path.lower().endswith(".bundle"):
            name = os.path.basename(path) or "download.bundle"
            self.send_header("Content-Type", "application/octet-stream")
            self.send_header("Content-Disposition", f'attachment; filename="{name}"')
            self.send_header("X-Content-Type-Options", "nosniff")
        super().end_headers()


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8000
    server = ThreadingHTTPServer(("0.0.0.0", port), Handler)
    print(f"Serving {os.getcwd()} on http://localhost:{port}/")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
