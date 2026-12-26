"""Serves the browser preview of the app on this computer only, with the data from public/data next to it.

    python scripts/preview.py 5219 app/build/web
"""

import functools
import http.server
import sys
from pathlib import Path

PUBLIC = Path(__file__).resolve().parent.parent / "public"


class Handler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path):
        if path.startswith("/data/"):
            folder, self.directory = self.directory, str(PUBLIC)
            try:
                return super().translate_path(path)
            finally:
                self.directory = folder
        return super().translate_path(path)

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()


if __name__ == "__main__":
    port, folder = int(sys.argv[1]), sys.argv[2]
    http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(Handler, directory=folder)).serve_forever()
