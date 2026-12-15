#!/usr/bin/env python3
"""Draw the monochrome HUD loader assets for the Plymouth theme."""

import math
import os
import struct
import sys
import zlib

SIZE = 256
SS = 3


def png(path, width, height, pixels):
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        raw.extend(pixels[y * width * 4 : (y + 1) * width * 4])

    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    data = b"\x89PNG\r\n\x1a\n"
    data += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    data += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    data += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(data)


def clamp(v):
    return 0.0 if v < 0 else 1.0 if v > 1 else v


def in_arc(angle, start, end):
    angle = (angle - start) % 360.0
    return angle <= (end - start) % 360.0


def ring_pixel(x, y, cx, cy, radius, width, arcs):
    acc = 0.0
    for sy in range(SS):
        for sx in range(SS):
            px = x + (sx + 0.5) / SS
            py = y + (sy + 0.5) / SS
            dx = px - cx
            dy = py - cy
            r = math.hypot(dx, dy)
            if abs(r - radius) > width / 2.0 + 0.75:
                continue
            ang = (math.degrees(math.atan2(dy, dx)) + 360.0) % 360.0
            edge = clamp(width / 2.0 + 0.6 - abs(r - radius))
            for start, end, alpha in arcs:
                if in_arc(ang, start, end):
                    acc = max(acc, edge * alpha)
                    break
    return int(clamp(acc / (SS * SS)) * 255.0 + 0.5)


def make_ring(path, radius, width, arcs):
    buf = bytearray(SIZE * SIZE * 4)
    cx = cy = SIZE / 2.0
    for y in range(SIZE):
        for x in range(SIZE):
            a = ring_pixel(x, y, cx, cy, radius, width, arcs)
            if a:
                i = (y * SIZE + x) * 4
                buf[i : i + 4] = bytes((255, 255, 255, a))
    png(path, SIZE, SIZE, buf)


def make_core(path):
    size = 48
    buf = bytearray(size * size * 4)
    c = size / 2.0
    for y in range(size):
        for x in range(size):
            dx = abs(x + 0.5 - c)
            dy = abs(y + 0.5 - c)
            a = 0.0
            # a small square reticle with a gap and a 2px center dot
            if (dx < 1.0 and 4.0 <= dy <= 9.0) or (dy < 1.0 and 4.0 <= dx <= 9.0):
                a = 0.75
            if dx < 1.1 and dy < 1.1:
                a = 1.0
            if a:
                i = (y * size + x) * 4
                buf[i : i + 4] = bytes((255, 255, 255, int(a * 255)))
    png(path, size, size, buf)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)

    # outer HUD ring: three unequal arcs rotating clockwise
    outer_arcs = [
        (-70.0, 42.0, 0.95),
        (58.0, 96.0, 0.55),
        (112.0, 164.0, 0.32),
    ]
    make_ring(os.path.join(out, "outer.png"), 100.0, 2.0, outer_arcs)

    # inner dashed ring, counter-rotating: short ticks and one longer arc
    inner_arcs = []
    for i in range(8):
        center = i * 45.0
        inner_arcs.append((center - 5.0, center + 5.0, 0.62 if i % 2 == 0 else 0.42))
    inner_arcs.append((210.0, 275.0, 0.3))
    make_ring(os.path.join(out, "inner.png"), 70.0, 1.2, inner_arcs)

    make_core(os.path.join(out, "core.png"))


if __name__ == "__main__":
    main()
