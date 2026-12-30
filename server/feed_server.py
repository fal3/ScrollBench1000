#!/usr/bin/env python3
"""Deterministic local HTTP polling API for ScrollBench1000.

Serves:
  GET /api/health            -> {"ok": true, "rows": 1000, "avatars": 64}
  GET /api/feed              -> 1,000 initial feed rows (JSON)
  GET /api/poll?tick=N       -> 100 mutated rows for tick N (JSON, ~14 KB)
  GET /api/avatar/{0..63}.png -> 48x48 RGBA PNG avatar (cached in memory)
"""

import json
import math
import struct
import sys
import urllib.parse
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROW_COUNT = 1000
AVATAR_COUNT = 64
MUTATIONS_PER_POLL = 100

SECTORS = [
    "Silicon", "Metal", "Kernel", "Shader", "Memory", "Tensor", "Vector", "Runtime"
]
PREFIXES = [
    "APEX", "BLD", "CORE", "DYNA", "EDGE", "FLUX", "GRID", "HELI",
    "ION", "KINET", "LUMEN", "MESH", "NOVA", "OPTIC", "PULSE", "QUARK"
]


def _png_chunk(tag: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", crc)


def _make_avatar_png(idx: int, size: int = 48) -> bytes:
    # Deterministic vivid geometric badge avatar (48x48 RGBA)
    hue = (idx * 137.508) % 360.0
    rad = math.radians(hue)
    r1 = int(128 + 110 * math.sin(rad))
    g1 = int(128 + 110 * math.sin(rad + 2.094))
    b1 = int(128 + 110 * math.sin(rad + 4.188))
    r2 = max(18, int(r1 * 0.35))
    g2 = max(24, int(g1 * 0.35))
    b2 = max(42, int(b1 * 0.45))

    cx = (size - 1) / 2.0
    cy = (size - 1) / 2.0
    ring_r = size * 0.38
    inner_r = size * 0.21
    pattern = idx % 4

    rows = bytearray()
    for y in range(size):
        rows.append(0)  # PNG filter type 0
        dy = y - cy
        for x in range(size):
            dx = x - cx
            dist = math.hypot(dx, dy)
            # Rounded square mask
            corner = max(abs(dx) - (size * 0.36), 0.0) ** 2 + max(abs(dy) - (size * 0.36), 0.0) ** 2
            if corner > (size * 0.14) ** 2:
                rows.extend((13, 21, 43, 0))
                continue

            t = (x + y) / (2.0 * size)
            r = int(r1 * (1.0 - t) + r2 * t)
            g = int(g1 * (1.0 - t) + g2 * t)
            b = int(b1 * (1.0 - t) + b2 * t)

            # Geometric glyph motif in center
            highlight = False
            if pattern == 0 and abs(dist - ring_r) < 3.0:
                highlight = True
            elif pattern == 1 and abs(dx) + abs(dy) < size * 0.28 and abs(dx) + abs(dy) > size * 0.17:
                highlight = True
            elif pattern == 2 and (dist < inner_r or abs(dist - ring_r) < 2.2):
                highlight = True
            elif pattern == 3 and (abs(dx - dy) < 3.5 or abs(dx + dy) < 3.5) and dist < ring_r:
                highlight = True

            if highlight:
                r = min(255, int(r * 0.4 + 245 * 0.6))
                g = min(255, int(g * 0.4 + 248 * 0.6))
                b = min(255, int(b * 0.4 + 255 * 0.6))

            rows.extend((r, g, b, 255))

    ihdr = struct.pack("!IIBBBBB", size, size, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(rows), level=6)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", idat)
        + _png_chunk(b"IEND", b"")
    )


AVATARS = [_make_avatar_png(i) for i in range(AVATAR_COUNT)]


def _base_row(i: int) -> dict:
    prefix = PREFIXES[i % len(PREFIXES)]
    sector = SECTORS[(i // len(PREFIXES)) % len(SECTORS)]
    price = round(12.50 + ((i * 37) % 950) + ((i * 13) % 99) * 0.01, 2)
    delta = round((((i * 29) % 1200) - 600) * 0.01, 2)
    vol = round(1.2 + ((i * 17) % 480) * 0.1, 1)
    return {
        "id": i,
        "symbol": f"{prefix}-{i:04d}",
        "title": f"{prefix} {sector} Node #{i:04d}",
        "subtitle": f"{sector} · Vol {vol:.1f}M · Tick #0",
        "price": price,
        "delta": delta,
        "avatar": i % AVATAR_COUNT,
    }


INITIAL_FEED_BYTES = json.dumps(
    {"tick": 0, "rows": [_base_row(i) for i in range(ROW_COUNT)]},
    separators=(",", ":"),
).encode("utf-8")


def _poll_payload(tick: int) -> bytes:
    updates = []
    start = (tick * 73) % ROW_COUNT
    for k in range(MUTATIONS_PER_POLL):
        row_id = (start + k * 10) % ROW_COUNT
        sector = SECTORS[(row_id // len(PREFIXES)) % len(SECTORS)]
        wave = math.sin(tick * 0.45 + row_id * 0.13)
        base_price = 12.50 + ((row_id * 37) % 950)
        price = round(max(1.0, base_price + wave * 18.75), 2)
        delta = round(wave * 8.42, 2)
        vol = round(1.2 + ((row_id * 17 + tick * 7) % 480) * 0.1, 1)
        updates.append(
            {
                "id": row_id,
                "price": price,
                "delta": delta,
                "subtitle": f"{sector} · Vol {vol:.1f}M · Tick #{tick}",
            }
        )
    return json.dumps({"tick": tick, "updates": updates}, separators=(",", ":")).encode("utf-8")


class FeedHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, format, *args):
        return  # Keep stdout clean during benchmark runs

    def _send(self, code: int, body: bytes, content_type: str, cache: str = "no-store"):
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Cache-Control", cache)
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path

        if path == "/api/health":
            self._send(200, b'{"ok":true,"rows":1000,"avatars":64}', "application/json")
            return

        if path == "/api/feed":
            self._send(200, INITIAL_FEED_BYTES, "application/json")
            return

        if path == "/api/poll":
            qs = urllib.parse.parse_qs(parsed.query)
            try:
                tick = int(qs.get("tick", ["1"])[0])
            except ValueError:
                tick = 1
            self._send(200, _poll_payload(tick), "application/json")
            return

        if path.startswith("/api/avatar/") and path.endswith(".png"):
            name = path[len("/api/avatar/") : -len(".png")]
            try:
                idx = int(name) % AVATAR_COUNT
            except ValueError:
                self._send(400, b"bad avatar id", "text/plain")
                return
            self._send(200, AVATARS[idx], "image/png", cache="public, max-age=3600")
            return

        self._send(404, b"not found", "text/plain")


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8787
    server = ThreadingHTTPServer(("127.0.0.1", port), FeedHandler)
    print(f"ScrollBench1000 feed server listening on http://127.0.0.1:{port} ({ROW_COUNT} rows, {AVATAR_COUNT} PNG avatars)", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
