#!/usr/bin/env python3
"""試験用の偽の llama-server。/health・/props・/metrics だけ答える（モデルは読まない）。"""
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

args = sys.argv[1:]
port = int(args[args.index("--port") + 1])
host = args[args.index("--host") + 1]
key = ""
if "--api-key-file" in args:
    key = open(args[args.index("--api-key-file") + 1]).read().strip()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        return

    def do_GET(self):
        if self.path != "/health" and key and self.headers.get("Authorization") != "Bearer " + key:
            self.send_response(401); self.end_headers(); return
        body = {
            "/health": '{"status":"ok"}',
            "/props": '{"chat_template":"' + "x" * 5000 + '","is_sleeping":false}',
            "/metrics": "llamacpp:prompt_tokens_total 120\nllamacpp:tokens_predicted_total 40\n",
        }.get(self.path)
        if body is None:
            self.send_response(404); self.end_headers(); return
        data = body.encode()
        self.send_response(200); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)


ThreadingHTTPServer((host, port), Handler).serve_forever()
