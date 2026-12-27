#!/usr/bin/env python3
"""取证本地慢速响应端（VISUAL_ALIGN_PLAN §4.3）：仅绑 127.0.0.1，线程化并发。

/slow/<id>  60MB @ ~200KB/s（8KB/40ms），持续约 300s——保证取证期间 ≥8 条限速下载持续在线
/204        立即 204（测速 url 用）
/short      立即 200 小响应（凑日志条数用）
用法: python -I slow-server.py --port <port>
"""
import argparse
import http.server
import socketserver
import time

TOTAL = 60 * 1024 * 1024
CHUNK = b"x" * 8192
DELAY = 0.04


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        if self.path.startswith("/slow/"):
            self.send_response(200)
            self.send_header("Content-Type", "application/octet-stream")
            self.send_header("Content-Length", str(TOTAL))
            self.end_headers()
            sent = 0
            while sent < TOTAL:
                try:
                    self.wfile.write(CHUNK)
                    self.wfile.flush()
                except (BrokenPipeError, ConnectionResetError, OSError):
                    return
                sent += len(CHUNK)
                time.sleep(DELAY)
        elif self.path == "/204":
            self.send_response(204)
            self.send_header("Content-Length", "0")
            self.end_headers()
        else:
            body = b"ok"
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            try:
                self.wfile.write(body)
            except (BrokenPipeError, ConnectionResetError, OSError):
                pass

    def log_message(self, *args):
        pass


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, required=True)
    args = ap.parse_args()
    server = Server(("127.0.0.1", args.port), Handler)
    print(f"slow-server listening 127.0.0.1:{args.port}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
