"""Local HTTP server for the isolated Qaloon pilot review tool.

Serves tools/ali_alnahhas_pilot/review/ and maps /pages/* and /fonts/* read-only
from Qaloon_Delivery without duplicating the 242 page JPGs.

Usage:
  python tools/ali_alnahhas_pilot/review/serve_review.py --port 8765
"""
import argparse
import http.server
import socketserver
from pathlib import Path

PILOT_REVIEW = Path(r"E:\zad_aldhaker\tools\ali_alnahhas_pilot\review")
SRC_REVIEW = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery\review")


class PilotReviewHandler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path):
        clean = path.split("?", 1)[0].lstrip("/")
        if clean.startswith("pages/") or clean.startswith("fonts/"):
            return str(SRC_REVIEW / clean)
        return str(PILOT_REVIEW / (clean or "index.html"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8765)
    args = ap.parse_args()
    with socketserver.TCPServer(("127.0.0.1", args.port), PilotReviewHandler) as httpd:
        print(f"Qaloon Pilot Review Tool running at http://127.0.0.1:{args.port}/")
        httpd.serve_forever()


if __name__ == "__main__":
    main()
