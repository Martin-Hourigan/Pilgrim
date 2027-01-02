"""Writes the first level's map into scripts/level_map.gd.

  python tools/make_level.py

8 px squares. # rock, = a ledge you can stand on and jump up through,
/ and \\ stairs (walked up and down, rising to the right / left), : rock
behind stairs (not solid),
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
fill(34, 22, 41, 23)            # a low rise, stairs up and down
put(32, 23, "/"); put(33, 22, "/"); put(33, 23, ":")
put(42, 22, "\\"); put(43, 23, "\\"); put(42, 23, ":")
fill(52, 26, 57, H - 1)         # a shallow pit
fill(58, 24, 95, H - 1)         # floor on
fill(71, 22, 74, 22, "=")       # a step up to the archer's ledge
fill(62, 20, 69, 20, "=")       # the archer's ledge
put(65, 19, "a")
put(59, 19, "t")
put(80, 23, "s")
for i in range(4):              # stairs up onto the raised ground
    put(92 + i, 23 - i, "/")
    for y in range(24 - i, 24):
        put(92 + i, y, ":")
fill(96, 20, 104, H - 1)        # raised ground
put(100, 19, "s")
put(92, 14, "t")
fill(110, 25, W - 1, H - 1)     # the arena's floor
fill(105, 4, W - 1, 8)          # (the arena's roof, higher up)
fill(105, 4, 106, 15)           # the arena's left wall, high enough to walk under
for i in range(5):              # stairs down into the arena
    put(105 + i, 20 + i, "\\")
    for y in range(21 + i, 25):
        put(105 + i, y, ":")
    fill(105 + i, 25, 105 + i, H - 1)
put(113, 24, "D")
fill(118, 19, 122, 19, "=")
fill(132, 19, 136, 19, "=")
put(114, 18, "t")
put(141, 18, "t")
put(134, 24, "K")

rows = ["".join(r) for r in g]
body = ",\n".join('\t"%s"' % r.replace("\\", "\\\\") for r in rows)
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
