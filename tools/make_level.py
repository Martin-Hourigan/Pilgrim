"""Writes the first level's map into scripts/level_map.gd.

  python tools/make_level.py

8 px squares. # rock, = a ledge you can stand on and jump up through,
C the rest spot (you start there), t a torch, s soldier, a archer,
K the knight (boss), D where the boss door shuts behind you.
The map is plain text in the .gd file too: edit either.
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 150, 30
g = [["." for _ in range(W)] for _ in range(H)]


def fill(x0, y0, x1, y1, c="#"):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = c


def put(x, y, c):
    g[y][x] = c


fill(0, 0, W - 1, 3)            # roof
fill(0, 0, 0, H - 1)            # left wall
fill(W - 1, 0, W - 1, H - 1)    # right wall
fill(0, 24, 51, H - 1)          # first floor
put(15, 23, "C")
put(23, 20, "t")
put(6, 20, "t")
put(45, 23, "s")
fill(34, 21, 39, 23)            # a step up
fill(52, 27, 57, H - 1)         # a pit
fill(58, 24, 95, H - 1)         # floor on
fill(62, 19, 69, 19, "=")       # the archer's ledge
put(65, 18, "a")
put(59, 19, "t")
put(80, 23, "s")
fill(89, 21, 94, 21, "=")       # one jump up, then onto the raised ground
fill(96, 20, 104, H - 1)        # raised ground
fill(90, 17, 95, 17, "=")
put(100, 19, "s")
put(92, 14, "t")
fill(105, 25, W - 1, H - 1)     # down into the arena
fill(105, 4, W - 1, 8)          # (the arena's roof, higher up)
fill(105, 4, 106, 15)           # the arena's left wall, high enough to walk under
put(108, 24, "D")
fill(118, 19, 122, 19, "=")
fill(132, 19, 136, 19, "=")
put(114, 18, "t")
put(141, 18, "t")
put(134, 24, "K")

rows = ["".join(r) for r in g]
body = ",\n".join('\t"%s"' % r for r in rows)
out = '''extends RefCounted
## The first level, 8 px squares (tools/make_level.py writes it; editing it
## here is fine too). # rock, = ledge (stand on it, jump up through it),
## C rest spot, t torch, s soldier, a archer, K knight, D boss door.

const MAP := [
%s,
]
''' % body
with open(os.path.join(ROOT, "scripts", "level_map.gd"), "w") as f:
    f.write(out)
print("\n".join(rows))
