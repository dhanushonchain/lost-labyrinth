#!/usr/bin/env python3
"""Build the dungeon pixel art. Run from the repo root: python3 tools/build_art.py

Outputs (these are the real asset paths the game loads):
  assets/tiles/dungeon.png      32px tiles, 8 columns
  assets/sprites/player.png     48px frames, 4 columns, 9 rows
  assets/sprites/skeleton.png   48px frames, 4 columns, 10 rows
  assets/sprites/chest.png      closed | open, 48x32 each
  assets/sprites/statue.png     32x48 broken statue
  assets/sprites/torch.png      16x24, 4 frames across
  assets/sprites/hearts.png     full heart, then empty heart, 16x16 each
  assets/lights/glow.png        soft radial light cookie
"""

import random
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TILE = 32
FRAME = 48

# Dark teal, charcoal, muted green, warm bone and amber.
C = {
    "none": (0, 0, 0, 0),
    "ink": (14, 16, 18, 255),
    "mortar": (16, 20, 22, 255),
    "stone0": (50, 60, 64, 255),
    "stone1": (68, 80, 84, 255),
    "stone2": (92, 104, 106, 255),
    "stone3": (28, 36, 40, 255),
    "moss": (42, 72, 58, 255),
    "moss_dk": (28, 50, 42, 255),
    "bone": (186, 172, 142, 255),
    "bone_dk": (122, 106, 84, 255),
    "cloth": (24, 78, 74, 255),
    "cloth_hi": (48, 118, 104, 255),
    "cloth_dk": (14, 42, 44, 255),
    "armor": (52, 60, 66, 255),
    "armor_hi": (112, 124, 128, 255),
    "armor_dk": (28, 34, 38, 255),
    "skin": (196, 154, 118, 255),
    "skin_dk": (146, 102, 74, 255),
    "leather": (92, 62, 38, 255),
    "metal": (168, 176, 176, 255),
    "metal_hi": (232, 224, 200, 255),
    "boot": (22, 24, 28, 255),
    "socket": (12, 10, 12, 255),
    "rust": (128, 68, 42, 255),
    "wood": (78, 52, 34, 255),
    "wood_dk": (46, 30, 20, 255),
    "iron": (86, 90, 94, 255),
    "gold": (176, 132, 58, 255),
    "amber": (232, 148, 52, 255),
    "flame": (255, 196, 92, 255),
    "flame_hi": (255, 236, 180, 255),
    "shadow": (0, 0, 0, 96),
}


class Canvas:
    def __init__(self, w, h):
        self.w = w
        self.h = h
        self.px = [C["none"]] * (w * h)

    def _i(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return y * self.w + x
        return None

    def set(self, x, y, color):
        i = self._i(int(x), int(y))
        if i is not None and color[3] != 0:
            self.px[i] = color

    def get(self, x, y):
        i = self._i(int(x), int(y))
        return self.px[i] if i is not None else C["none"]

    def fill(self, color):
        self.px = [color] * (self.w * self.h)

    def rect(self, x, y, w, h, color):
        for yy in range(int(y), int(y + h)):
            for xx in range(int(x), int(x + w)):
                self.set(xx, yy, color)

    def ellipse(self, cx, cy, rx, ry, color):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx = (x + 0.5 - cx) / max(rx, 0.01)
                ny = (y + 0.5 - cy) / max(ry, 0.01)
                if nx * nx + ny * ny <= 1:
                    self.set(x, y, color)

    def shade_disc(self, cx, cy, rx, ry, hi, mid, lo):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx = (x + 0.5 - cx) / max(rx, 0.01)
                ny = (y + 0.5 - cy) / max(ry, 0.01)
                if nx * nx + ny * ny <= 1:
                    light = -nx * 0.55 - ny * 0.75
                    self.set(x, y, hi if light > 0.28 else lo if light < -0.32 else mid)

    def line(self, x0, y0, x1, y1, color):
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx, dy = abs(x1 - x0), abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx - dy
        while True:
            self.set(x0, y0, color)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 > -dy:
                err -= dy
                x0 += sx
            if e2 < dx:
                err += dx
                y0 += sy

    def blit(self, other, dx, dy):
        for y in range(other.h):
            for x in range(other.w):
                color = other.get(x, y)
                if color[3]:
                    self.set(x + dx, y + dy, color)

    def outline(self, color=None):
        color = color or C["ink"]
        marks = []
        for y in range(self.h):
            for x in range(self.w):
                if self.get(x, y)[3]:
                    continue
                for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    n = self.get(x + ox, y + oy)
                    if n[3] == 255:
                        marks.append((x, y))
                        break
        for x, y in marks:
            self.set(x, y, color)

    def rows(self):
        raw = []
        for y in range(self.h):
            row = bytearray()
            for x in range(self.w):
                row.extend(self.get(x, y)[:4])
            raw.append(bytes(row))
        return raw


def write_png(path: Path, canvas: Canvas):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = b"".join(b"\x00" + row for row in canvas.rows())
    ihdr = struct.pack(">IIBBBBB", canvas.w, canvas.h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))


def flagstone(seed, moss=False, bones=False, crack=False, rubble=False):
    rng = random.Random(seed)
    c = Canvas(TILE, TILE)
    for y in range(TILE):
        for x in range(TILE):
            n = ((x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)) & 0xFFFFFFFF
            n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
            n = (n ^ (n >> 16)) & 255
            if n < 22:
                tone = C["stone3"]
            elif n > 236:
                tone = C["stone2"]
            elif n > 190:
                tone = C["stone1"]
            else:
                tone = C["stone0"]
            c.set(x, y, tone)
    if crack:
        c.line(5, 7, 13, 16, C["stone3"])
        c.line(13, 16, 20, 14, C["ink"])
        c.line(14, 17, 26, 27, C["stone3"])
    if moss:
        c.ellipse(8, 24, 6, 3, C["moss_dk"])
        c.ellipse(10, 23, 4, 2, C["moss"])
        c.ellipse(22, 9, 3, 2, C["moss_dk"])
        c.set(7, 22, C["moss"])
        c.set(12, 25, C["moss"])
        c.set(21, 10, C["moss"])
    if bones:
        c.ellipse(12, 14, 4, 4, C["bone"])
        c.rect(10, 13, 2, 2, C["socket"])
        c.rect(13, 13, 2, 2, C["socket"])
        c.line(5, 24, 15, 19, C["bone"])
        c.line(5, 25, 15, 20, C["bone_dk"])
        c.line(16, 26, 28, 21, C["bone"])
        c.line(16, 27, 28, 22, C["bone_dk"])
        c.ellipse(24, 12, 2, 2, C["bone"])
    if rubble:
        c.shade_disc(9, 11, 5, 4, C["stone2"], C["stone0"], C["stone3"])
        c.shade_disc(20, 18, 6, 4, C["stone1"], C["stone3"], C["ink"])
        c.shade_disc(14, 25, 4, 3, C["stone2"], C["stone0"], C["stone3"])
        c.line(22, 7, 29, 13, C["stone1"])
    return c


def wall_tile(seed):
    rng = random.Random(seed)
    c = Canvas(TILE, TILE)
    c.fill(C["ink"])
    c.rect(0, 0, 32, 5, C["stone1"])
    c.rect(0, 0, 32, 1, C["stone2"])
    y = 6
    course = 0
    while y < 31:
        height = 8
        x = -((seed * 3 + course * 5) % 7)
        while x < 32:
            width = 9 + ((x + course * 4 + seed) % 6)
            tone = C["stone0"] if (course + max(x, 0) // 8) % 2 == 0 else mix(C["stone0"], C["stone3"], 0.4)
            left = max(0, x)
            c.rect(left, y, min(width - 1, 32 - left), height - 1, tone)
            for xx in range(left, min(32, x + width - 1)):
                c.set(xx, y, mix(tone, C["stone2"], 0.45))
            x += width
        c.rect(0, min(31, y + height - 1), 32, 1, C["ink"])
        y += height
        course += 1
    c.line(4, 9, 6, 20, C["moss_dk"])
    c.set(5, 14, C["moss"])
    c.set(6, 18, C["moss"])
    c.set(rng.randint(16, 28), rng.randint(12, 26), C["stone3"])
    return c


def pillar_tile():
    c = Canvas(TILE, TILE)
    c.ellipse(16, 28, 8, 3, C["shadow"])
    c.rect(6, 24, 20, 4, C["stone0"])
    c.rect(7, 24, 18, 1, C["stone2"])
    c.rect(10, 8, 12, 16, C["stone0"])
    c.rect(10, 8, 3, 16, C["stone2"])
    c.rect(19, 9, 3, 14, C["stone3"])
    c.line(15, 9, 15, 22, C["stone3"])
    c.rect(6, 5, 20, 4, C["stone1"])
    c.rect(7, 5, 16, 1, C["stone2"])
    c.rect(5, 4, 22, 2, C["stone0"])
    c.set(9, 26, C["moss"])
    c.set(12, 27, C["moss_dk"])
    c.outline()
    return c


def build_tiles():
    sheet = Canvas(TILE * 8, TILE)
    tiles = [
        flagstone(1),
        flagstone(2),
        flagstone(3, crack=True),
        flagstone(4, moss=True),
        flagstone(5, bones=True),
        flagstone(6, rubble=True),
        wall_tile(7),
        pillar_tile(),
    ]
    for i, tile in enumerate(tiles):
        sheet.blit(tile, i * TILE, 0)
    write_png(ROOT / "assets/tiles/dungeon.png", sheet)


def foot_shadow(c, y=40):
    c.ellipse(24, y, 12, 3, C["shadow"])


def sword(c, x0, y0, x1, y1):
    c.line(x0, y0, x1, y1, C["metal_hi"])
    c.line(x0 + 1, y0, x1 + 1, y1, C["metal"])
    c.line(x0 - 3, y0 + 1, x0 + 3, y0 - 1, C["gold"])
    c.set(x0, y0, C["leather"])
    c.set(x1, y1, C["metal_hi"])


def draw_hero(facing, frame, action):
    c = Canvas(FRAME, FRAME)
    bob = -1 if frame in (1, 3) and action != "attack" else 0
    step = (3 if frame % 2 == 0 else -2) if action == "walk" else 0
    foot_shadow(c, 42 + bob)
    if facing == "down":
        _hero_down(c, bob, step, frame if action == "attack" else -1)
    elif facing == "up":
        _hero_up(c, bob, step, frame if action == "attack" else -1)
    else:
        _hero_side(c, bob, step, frame if action == "attack" else -1)
    c.outline()
    return c


def _hero_down(c, bob, step, attack):
    y = bob
    c.rect(14, 22 + y, 20, 16, C["cloth_dk"])
    c.rect(16, 22 + y, 16, 14, C["cloth"])
    c.rect(17, 23 + y, 3, 10, C["cloth_hi"])
    c.rect(18 - step, 33 + y, 5, 7, C["armor_dk"])
    c.rect(26 + step, 33 + y, 5, 7, C["armor"])
    c.rect(17 - step, 39 + y, 7, 3, C["boot"])
    c.rect(25 + step, 39 + y, 7, 3, C["boot"])
    c.rect(17, 21 + y, 14, 12, C["armor"])
    c.rect(18, 22 + y, 3, 8, C["armor_hi"])
    c.rect(20, 30 + y, 8, 2, C["leather"])
    c.set(24, 30 + y, C["gold"])
    c.rect(11, 19 + y, 7, 5, C["armor"])
    c.rect(30, 19 + y, 7, 5, C["armor_dk"])
    c.rect(11, 19 + y, 7, 1, C["armor_hi"])
    c.rect(30, 19 + y, 7, 1, C["armor_hi"])
    c.rect(12, 24 + y, 4, 6, C["cloth_dk"])
    c.rect(32, 24 + y, 4, 6, C["cloth"])
    c.rect(12, 29 + y, 4, 3, C["skin_dk"])
    c.rect(32, 29 + y, 4, 3, C["skin"])
    c.rect(18, 8 + y, 12, 9, C["armor"])
    c.rect(19, 8 + y, 3, 6, C["armor_hi"])
    c.rect(16, 16 + y, 16, 3, C["armor_dk"])
    c.rect(20, 16 + y, 8, 2, C["ink"])
    c.set(21, 16 + y, C["metal_hi"])
    c.set(26, 16 + y, C["metal_hi"])
    c.rect(22, 19 + y, 4, 2, C["skin"])
    if attack < 0:
        sword(c, 34, 28 + y, 42, 34 + y)
        return
    arcs = [(34, 20, 42, 10), (36, 22, 45, 20), (33, 28, 44, 40), (32, 30, 40, 36)]
    sword(c, *arcs[attack % 4])


def _hero_up(c, bob, step, attack):
    y = bob
    c.rect(15, 22 + y, 18, 14, C["cloth"])
    c.rect(17, 23 + y, 4, 10, C["cloth_hi"])
    c.rect(18 - step, 33 + y, 5, 7, C["armor"])
    c.rect(26 + step, 33 + y, 5, 7, C["armor_dk"])
    c.rect(17 - step, 39 + y, 7, 3, C["boot"])
    c.rect(25 + step, 39 + y, 7, 3, C["boot"])
    c.rect(17, 20 + y, 14, 12, C["armor_dk"])
    c.rect(19, 21 + y, 10, 8, C["armor"])
    c.rect(22, 22 + y, 3, 7, C["armor_hi"])
    c.rect(11, 19 + y, 7, 5, C["armor_dk"])
    c.rect(30, 19 + y, 7, 5, C["armor"])
    c.rect(12, 24 + y, 4, 7, C["cloth"])
    c.rect(32, 24 + y, 4, 7, C["cloth_dk"])
    c.rect(18, 8 + y, 12, 10, C["armor"])
    c.rect(19, 8 + y, 10, 3, C["armor_hi"])
    c.rect(20, 14 + y, 8, 2, C["armor_dk"])
    if attack < 0:
        sword(c, 34, 22 + y, 43, 14 + y)
        return
    arcs = [(32, 16, 42, 8), (36, 18, 45, 16), (34, 24, 44, 30), (32, 22, 40, 18)]
    sword(c, *arcs[attack % 4])


def _hero_side(c, bob, step, attack):
    y = bob
    c.rect(12, 22 + y, 12, 14, C["cloth_dk"])
    c.rect(14, 22 + y, 8, 12, C["cloth"])
    c.rect(20 - step, 33 + y, 4, 7, C["armor_dk"])
    c.rect(26 + step, 32 + y, 4, 8, C["armor"])
    c.rect(19 - step, 39 + y, 6, 3, C["boot"])
    c.rect(25 + step, 39 + y, 6, 3, C["ink"])
    c.rect(22, 20 + y, 12, 12, C["armor"])
    c.rect(23, 21 + y, 3, 8, C["armor_hi"])
    c.rect(24, 30 + y, 8, 2, C["leather"])
    c.set(29, 30 + y, C["gold"])
    c.rect(20, 19 + y, 6, 4, C["armor_dk"])
    c.rect(30, 19 + y, 6, 4, C["armor_hi"])
    c.rect(32, 23 + y, 4, 6, C["cloth"])
    c.rect(34, 28 + y, 3, 3, C["skin"])
    c.rect(24, 8 + y, 12, 9, C["armor"])
    c.rect(25, 8 + y, 4, 5, C["armor_hi"])
    c.rect(22, 15 + y, 14, 3, C["armor_dk"])
    c.rect(31, 16 + y, 4, 3, C["skin_dk"])
    c.set(33, 17 + y, C["ink"])
    if attack < 0:
        sword(c, 36, 28 + y, 45, 30 + y)
        return
    arcs = [(34, 20, 45, 12), (36, 24, 46, 22), (34, 28, 46, 36), (32, 28, 42, 32)]
    sword(c, *arcs[attack % 4])


def bone_sword(c, x0, y0, x1, y1):
    c.line(x0, y0, x1, y1, C["rust"])
    c.line(x0, y0 + 1, x1, y1 + 1, C["wood_dk"])
    c.set(x1, y1, C["bone"])


def draw_skeleton(facing, frame, action):
    c = Canvas(FRAME, FRAME)
    if action == "death":
        _skeleton_death(c, frame)
        c.outline()
        return c
    bob = -1 if frame in (1, 3) and action != "attack" else 0
    step = (3 if frame % 2 == 0 else -2) if action == "walk" else 0
    foot_shadow(c, 42 + bob)
    attack = frame if action == "attack" else -1
    if facing == "side":
        _skel_side(c, bob, step, attack)
    elif facing == "up":
        _skel_up(c, bob, step, attack)
    else:
        _skel_down(c, bob, step, attack)
    c.outline()
    return c


def _ribs(c, x, y):
    c.line(x + 4, y, x + 4, y + 9, C["bone"])
    for i in range(4):
        yy = y + 1 + i * 2
        c.line(x, yy, x + 8, yy, C["bone"])
        c.set(x, yy, C["bone_dk"])
        c.set(x + 8, yy, C["bone_dk"])


def _skull(c, x, y, facing):
    c.shade_disc(x, y, 7, 6, C["bone"], mix(C["bone"], C["bone_dk"], 0.3), C["bone_dk"])
    if facing == "down":
        c.rect(x - 4, y - 1, 3, 3, C["socket"])
        c.rect(x + 2, y - 1, 3, 3, C["socket"])
        c.set(x - 3, y, C["amber"])
        c.set(x + 3, y, C["amber"])
        c.rect(x - 2, y + 3, 5, 2, C["bone_dk"])
        c.set(x - 1, y + 3, C["socket"])
        c.set(x + 1, y + 3, C["socket"])
    elif facing == "side":
        c.rect(x + 1, y - 1, 3, 3, C["socket"])
        c.set(x + 2, y, C["amber"])
        c.rect(x + 1, y + 3, 4, 2, C["bone_dk"])
        c.set(x + 2, y + 3, C["socket"])
    else:
        c.ellipse(x, y + 1, 4, 3, C["bone_dk"])
        c.line(x - 3, y + 1, x + 3, y + 1, C["bone"])


def _skel_down(c, bob, step, attack):
    y = bob
    c.rect(19 - step, 33 + y, 3, 8, C["bone_dk"])
    c.rect(26 + step, 33 + y, 3, 8, C["bone"])
    c.rect(18 - step, 40 + y, 5, 2, C["bone_dk"])
    c.rect(25 + step, 40 + y, 5, 2, C["bone"])
    _ribs(c, 19, 24 + y)
    c.rect(14, 24 + y, 3, 8, C["bone_dk"])
    c.rect(31, 24 + y, 3, 8, C["bone"])
    _skull(c, 24, 15 + y, "down")
    if attack < 0:
        bone_sword(c, 33, 28 + y, 39, 34 + y)
        return
    arcs = [(34, 16, 42, 10), (36, 22, 44, 22), (32, 30, 42, 38), (30, 28, 36, 34)]
    bone_sword(c, *arcs[attack % 4])


def _skel_up(c, bob, step, attack):
    y = bob
    c.rect(19 - step, 33 + y, 3, 8, C["bone"])
    c.rect(26 + step, 33 + y, 3, 8, C["bone_dk"])
    c.rect(18 - step, 40 + y, 5, 2, C["bone"])
    c.rect(25 + step, 40 + y, 5, 2, C["bone_dk"])
    _ribs(c, 19, 24 + y)
    c.rect(15, 23 + y, 3, 8, C["bone"])
    c.rect(30, 23 + y, 3, 8, C["bone_dk"])
    _skull(c, 24, 15 + y, "up")
    if attack < 0:
        bone_sword(c, 33, 20 + y, 40, 14 + y)
        return
    arcs = [(30, 14, 40, 8), (34, 18, 44, 16), (32, 24, 42, 30), (30, 20, 36, 18)]
    bone_sword(c, *arcs[attack % 4])


def _skel_side(c, bob, step, attack):
    y = bob
    c.rect(20 - step, 34 + y, 3, 7, C["bone_dk"])
    c.rect(27 + step, 33 + y, 3, 8, C["bone"])
    c.rect(19 - step, 40 + y, 5, 2, C["bone_dk"])
    c.rect(26 + step, 40 + y, 5, 2, C["bone"])
    _ribs(c, 22, 24 + y)
    c.rect(32, 24 + y, 3, 7, C["bone"])
    _skull(c, 30, 15 + y, "side")
    if attack < 0:
        bone_sword(c, 35, 28 + y, 44, 30 + y)
        return
    arcs = [(34, 20, 44, 14), (36, 24, 46, 24), (34, 28, 46, 34), (32, 28, 40, 32)]
    bone_sword(c, *arcs[attack % 4])


def _skeleton_death(c, frame):
    foot_shadow(c, 43)
    _skull(c, 18 + frame * 3, 20 + frame * 5, "side")
    if frame < 3:
        _ribs(c, 18, 28 + frame * 3)
    c.line(8, 40, 18, 36 + frame, C["bone"])
    c.line(26, 41, 40, 37, C["bone_dk"])
    c.ellipse(32, 40, 3, 2, C["bone"])
    bone_sword(c, 10, 42, 28, 39)


def build_actor(path, drawer, rows):
    sheet = Canvas(FRAME * 4, FRAME * rows)
    order = [
        ("down", "idle"),
        ("down", "walk"),
        ("up", "idle"),
        ("up", "walk"),
        ("side", "idle"),
        ("side", "walk"),
        ("down", "attack"),
        ("up", "attack"),
        ("side", "attack"),
    ]
    if rows > 9:
        order.append(("down", "death"))
    for row, (facing, action) in enumerate(order):
        for frame in range(4):
            sheet.blit(drawer(facing, frame, action), frame * FRAME, row * FRAME)
    write_png(ROOT / path, sheet)


def build_chest():
    sheet = Canvas(96, 32)

    def one(open_lid):
        c = Canvas(48, 32)
        c.ellipse(24, 28, 16, 4, C["shadow"])
        c.rect(8, 16, 32, 12, C["wood_dk"])
        c.rect(9, 17, 30, 10, C["wood"])
        for x in (12, 24, 34):
            c.line(x, 17, x, 26, C["wood_dk"])
        c.rect(8, 20, 32, 2, C["iron"])
        c.rect(21, 19, 6, 5, C["gold"])
        if open_lid:
            c.rect(8, 8, 32, 8, C["wood"])
            c.rect(10, 10, 28, 4, C["ink"])
            c.ellipse(24, 12, 4, 2, C["gold"])
            c.set(23, 12, C["flame_hi"])
        else:
            c.shade_disc(24, 14, 16, 6, mix(C["wood"], C["gold"], 0.2), C["wood"], C["wood_dk"])
            c.rect(8, 14, 32, 3, C["wood_dk"])
        c.outline()
        return c

    sheet.blit(one(False), 0, 0)
    sheet.blit(one(True), 48, 0)
    write_png(ROOT / "assets/sprites/chest.png", sheet)


def build_statue():
    c = Canvas(32, 48)
    c.ellipse(16, 44, 10, 3, C["shadow"])
    c.rect(6, 36, 20, 6, C["stone0"])
    c.rect(8, 34, 16, 3, C["stone1"])
    c.shade_disc(16, 24, 7, 12, C["stone2"], C["stone0"], C["stone3"])
    c.rect(10, 18, 5, 10, C["stone1"])
    # Broken arm on the ground.
    c.line(20, 22, 28, 30, C["stone1"])
    c.ellipse(28, 32, 3, 2, C["stone2"])
    c.shade_disc(16, 12, 5, 6, C["stone2"], C["stone1"], C["stone3"])
    c.rect(12, 8, 8, 2, C["stone2"])
    # Cracked face, no features left.
    c.line(14, 10, 18, 16, C["ink"])
    c.outline()
    write_png(ROOT / "assets/sprites/statue.png", c)


def build_torch():
    sheet = Canvas(16 * 4, 24)
    flames = [6, 4, 7, 5]
    for i, tip in enumerate(flames):
        c = Canvas(16, 24)
        c.rect(1, 16, 6, 2, C["iron"])
        c.rect(6, 14, 5, 6, C["iron"])
        c.rect(7, 15, 3, 3, C["ink"])
        c.ellipse(8, 9, 3, 5, C["amber"])
        c.ellipse(8, 10, 2, 3, C["flame"])
        c.set(8, tip, C["flame_hi"])
        c.set(9, tip + 2, C["flame"])
        c.outline()
        sheet.blit(c, i * 16, 0)
    write_png(ROOT / "assets/sprites/torch.png", sheet)


def build_hearts():
    rows = (
        "..###...###.....",
        ".#####.#####....",
        "##############..",
        ".#############..",
        "..############..",
        "...##########...",
        "....########....",
        ".....######.....",
        "......####......",
        ".......##.......",
    )
    full = Canvas(16, 16)
    for y, row in enumerate(rows):
        for x, pixel in enumerate(row):
            if pixel != "#":
                continue
            if y < 2 and x in (3, 4, 9, 10):
                full.set(x, y, (244, 196, 184, 255))
            elif y < 4 and x < 8:
                full.set(x, y, (214, 92, 78, 255))
            else:
                full.set(x, y, (168, 42, 40, 255))
    full.outline()
    sheet = Canvas(32, 16)
    sheet.blit(full, 0, 0)
    empty = Canvas(16, 16)
    for y in range(16):
        for x in range(16):
            if full.get(x, y) == C["ink"]:
                empty.set(x, y, (168, 148, 132, 255))
    sheet.blit(empty, 16, 0)
    write_png(ROOT / "assets/sprites/hearts.png", sheet)


def build_glow():
    size = 128
    c = Canvas(size, size)
    cx = cy = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / (size / 2)
            if d >= 1:
                continue
            # Smooth falloff, brighter core. Alpha carries the light amount.
            a = int(255 * (1 - d) ** 2)
            c.set(x, y, (255, 255, 255, a))
    write_png(ROOT / "assets/lights/glow.png", c)


# Same carved face as scripts/rift_font.gd. A rift opens only in a thick stroke.
RIFT = {
    "A": ("..#.#..", ".#...#.", "#.....#", "#######", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#"),
    "B": ("######.", "#.....#", "#.....#", "######.", "#.....#", "#.....#", "#.....#", "#.....#", "######."),
    "H": ("#.....#", "#.....#", "#.....#", "#######", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#"),
    "I": ("#######", "...#...", "...#...", "...#...", "...#...", "...#...", "...#...", "...#...", "#######"),
    "L": ("#......", "#......", "#......", "#......", "#......", "#......", "#......", "#......", "#######"),
    "N": ("#.....#", "##....#", "#.#...#", "#..#..#", "#...#.#", "#....##", "#.....#", "#.....#", "#.....#"),
    "O": (".#####.", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#", ".#####."),
    "R": ("######.", "#.....#", "#.....#", "#.....#", "######.", "#..#...", "#...#..", "#....#.", "#.....#"),
    "S": (".#####.", "#.....#", "#......", "#......", ".#####.", ".....#.", ".....#.", "#.....#", ".#####."),
    "T": ("#######", "...#...", "...#...", "...#...", "...#...", "...#...", "...#...", "...#...", "...#..."),
    "Y": ("#.....#", ".#...#.", "..#.#..", "...#...", "...#...", "...#...", "...#...", "...#...", "...#..."),
}
RIFT_CRACK = ((2, 3), (3, 4), (4, 5))


def _rift_rows(glyph):
    rows = [list(row) for row in RIFT[glyph]]
    for col, row in RIFT_CRACK:
        line = rows[row]
        if line[col] != "#":
            continue
        thick = (col > 0 and line[col - 1] == "#") or (col + 1 < len(line) and line[col + 1] == "#")
        if thick:
            line[col] = "."
    return ["".join(line) for line in rows]


def _text_width(text, scale):
    return len(text) * 8 * scale


def _draw_text(canvas, text, x, y, scale, color):
    cursor = x
    for glyph in text:
        for row, bits in enumerate(_rift_rows(glyph)):
            for col, bit in enumerate(bits):
                if bit != "#":
                    continue
                for sy in range(scale):
                    for sx in range(scale):
                        canvas.set(cursor + col * scale + sx, y + row * scale + sy, color)
        cursor += 8 * scale


def _stamp(dest, src, dx, dy, scale):
    for y in range(src.h):
        for x in range(src.w):
            color = src.get(x, y)
            if color[3] == 0:
                continue
            for sy in range(scale):
                for sx in range(scale):
                    dest.set(dx + x * scale + sx, dy + y * scale + sy, color)


def build_wordmark(scale=3):
    lines = ("LOST", "LABYRINTH")
    line_gap = 4
    width = max(_text_width(line, scale) for line in lines)
    height = len(lines) * (9 * scale + line_gap) - line_gap
    plate = Canvas(width, height)
    y = 0
    ink = (232, 196, 130, 255)
    for line in lines:
        _draw_text(plate, line, (width - _text_width(line, scale)) // 2, y, scale, ink)
        y += 9 * scale + line_gap
    write_png(ROOT / "assets/sprites/wordmark.png", plate)
    return plate


def build_icon():
    """Application icon: the knight, a stone frame, and the name."""
    icon = Canvas(256, 256)
    icon.fill((14, 18, 22, 255))
    for y in range(256):
        for x in range(256):
            edge = min(x, y, 255 - x, 255 - y)
            if edge > 10:
                continue
            course = ((x // 16) + (y // 16)) % 2
            icon.set(x, y, C["stone1"] if course == 0 else C["stone0"])
            if edge < 2:
                icon.set(x, y, C["ink"])
            elif edge < 4:
                icon.set(x, y, C["stone2"])
    hero = draw_hero("down", 0, "idle")
    _stamp(icon, hero, (256 - 48 * 3) // 2, 18, 3)
    plate = build_wordmark(3)
    _stamp(icon, plate, (256 - plate.w) // 2, 184, 1)
    write_png(ROOT / "icon.png", icon)


def main():
    build_tiles()
    build_actor("assets/sprites/player.png", draw_hero, 9)
    build_actor("assets/sprites/skeleton.png", draw_skeleton, 10)
    build_chest()
    build_statue()
    build_torch()
    build_hearts()
    build_glow()
    build_icon()
    print("art written under", ROOT / "assets")


if __name__ == "__main__":
    main()
