"""Makes the side-on puppet rigs in art/ (puppet-editor .rig.json files).

  python tools/make_rigs.py

One-off starting points: once a rig has been edited in the puppet editor,
don't run this again for it (it would write over the edits). Puppets face
right; y is down; the root is between the feet, on the ground. Parts lie
along +x (arms, weapons) or +y (legs); the game turns the joints itself.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def ell(x, y, rx, ry, c, **k):
    return dict(type="ellipse", pts=[[x, y]], rx=rx, ry=ry, color=c, **k)


def rect(x0, y0, x1, y1, c, **k):
    return dict(type="rect", pts=[[x0, y0], [x1, y1]], color=c, **k)


def line(x0, y0, x1, y1, w, c, **k):
    return dict(type="line", pts=[[x0, y0], [x1, y1]], w=w, color=c, **k)


def poly(pts, c, **k):
    return dict(type="poly", pts=[list(p) for p in pts], color=c, **k)


def part(shapes, group="Body"):
    return dict(rect=[0, 0, 8, 8], pivot=[0, 0], flip=False, shapes=shapes, group=group)


def node(name, parent, part_, pos, rot=0.0, z=0):
    return dict(name=name, parent=parent, part=part_, pos=list(pos), rot=rot, vis=True, z=z)


OUT = "#141218"


def weapons(steel, dark):
    """Every weapon the hand can hold: the tip node is moved to each one's end."""
    return {
        "sword": part([line(-2.5, 0, 0.6, 0, 1.4, "#4a3424"), line(0.8, -2, 0.8, 2, 1.2, dark),
                       line(1.2, 0, 14.5, 0, 1.6, OUT), line(1.2, 0, 14.2, 0, 1.0, steel),
                       poly([(14.2, -0.8), (15.6, 0), (14.2, 0.8)], steel)], "Weapon"),
        "greatsword": part([line(-4.5, 0, 0.6, 0, 1.6, "#4a3424"), line(0.8, -3, 0.8, 3, 1.4, dark),
                            line(1.2, 0, 23.5, 0, 2.4, OUT), line(1.2, 0, 23.2, 0, 1.6, steel),
                            poly([(23.2, -1.2), (25, 0), (23.2, 1.2)], steel)], "Weapon"),
        "spear": part([line(-8, 0, 20, 0, 1.4, OUT), line(-8, 0, 20, 0, 0.9, "#8a6a44"),
                       poly([(19, -1.4), (24.5, 0), (19, 1.4)], steel)], "Weapon"),
        "bow": part([line(0, 0, 0, 0, 0.5, OUT),
                     poly([(0, -9), (2.6, -5), (3.2, 0), (2.6, 5), (0, 9), (1.4, 5), (2, 0), (1.4, -5)], "#7a5232"),
                     line(0.2, -9, 0.2, 9, 0.5, "#d8d0bc")], "Weapon"),
        "shield": part([poly([(-1, -5), (3, -5), (3.4, 0), (1.2, 5.5), (-1, 0)], OUT),
                        poly([(-0.4, -4.4), (2.5, -4.4), (2.8, 0), (1.1, 4.6), (-0.4, 0)], "#6a3a2a"),
                        line(1.1, -4.2, 1.1, 4.0, 0.7, "#c9a04a")], "Weapon"),
    }


def human(style):
    s = style
    steel, light, dark = s["steel"], s["light"], s["dark"]
    parts = {
        "thigh": part([rect(-1.8, -0.4, 1.8, 5.4, OUT), rect(-1.3, 0, 1.3, 5, s["leg"])]),
        "shin": part([rect(-1.6, -0.2, 1.6, 4.6, OUT), rect(-1.1, 0, 1.1, 4.4, s["leg2"]),
                      rect(-1.6, 3.6, 3.4, 5.6, OUT), rect(-1.1, 4.0, 3.0, 5.2, s["foot"])]),
        "torso": part([poly([(-3.6, 0.5), (3.4, 0.5), (4.0, -4.5), (3.0, -8.6), (-3.2, -8.6), (-4.0, -4)], OUT),
                       poly([(-3.0, 0), (2.9, 0), (3.4, -4.5), (2.5, -8), (-2.7, -8), (-3.4, -4)], s["chest"]),
                       poly([(0.6, -1), (2.4, -1.5), (2.8, -4.5), (2.0, -7.2), (0.8, -6.5)], s["chest_hi"])]),
        "fauld": part([poly([(-3.6, -1), (3.6, -1), (4.2, 2.6), (-4.0, 2.6)], OUT),
                       poly([(-3.1, -0.6), (3.1, -0.6), (3.6, 2.1), (-3.5, 2.1)], s["fauld"]),
                       line(-3.3, 0.8, 3.4, 0.8, 0.5, dark)]),
        "upper": part([line(0, 0, 4.2, 0, 2.8, OUT), line(0, 0, 4.0, 0, 2.0, s["arm"]), ell(0, 0, 1.8, 1.8, s["arm_hi"])]),
        "fore": part([line(0, 0, 3.8, 0, 2.6, OUT), line(0, 0, 3.6, 0, 1.8, s["arm"]), ell(3.8, 0, 1.5, 1.4, s["hand"])]),
        "head": part(s["head"]),
    }
    parts.update(weapons(steel if s.get("blade") is None else s["blade"], dark))
    nodes = [
        node("root", None, "", (0, 0)),
        node("hip", "root", "", (0, -10.2)),
        node("thigh_b", "hip", "thigh", (-0.6, 0), 0, 1),
        node("shin_b", "thigh_b", "shin", (0, 5), 0, 1),
        node("arm_b", "torso", "upper", (0.4, -6.8), 70, 2),
        node("fore_b", "arm_b", "fore", (4, 0), -20, 2),
        node("off", "fore_b", "", (3.8, 0), 0, 2),
        node("torso", "hip", "torso", (0, 0), 0, 3),
        node("fauld", "hip", "fauld", (0, 0), 0, 4),
        node("thigh_f", "hip", "thigh", (0.6, 0), 0, 5),
        node("shin_f", "thigh_f", "shin", (0, 5), 0, 5),
        node("head", "torso", "head", (0.4, -8.4), 0, 6),
        node("arm_f", "torso", "upper", (-0.4, -6.8), -50, 7),
        node("fore_f", "arm_f", "fore", (4, 0), 0, 7),
        node("hand", "fore_f", "", (3.8, 0), 0, 8),
        node("weapon", "hand", s["weapon"], (0, 0), 0, 8),
        node("tip", "hand", "", (15.6, 0), 0, 8),
    ]
    shield = node("off_item", "off", "shield", (0, 0), -70, 2)
    shield["vis"] = False  # (shown while a shield is held)
    nodes.insert(7, shield)
    return {"format": "puppet-rig", "version": 1, "sheet": "", "sheet_size": [64, 64], "shape_res": 1,
            "parts": parts, "nodes": nodes, "clips": {}}


def sallet(steel, light, dark):
    """A sallet, side on, facing right: a rounded skull, a long tail flaring
    out behind over the neck, a slit across the front, a bevor at the chin."""
    return [
        poly([(3.4, 1.6), (3.5, -2.6), (2.2, -4.9), (-0.6, -5.6), (-3.0, -4.6), (-4.0, -2.6),
              (-6.9, 0.2), (-6.2, 1.4), (-3.0, 0.9), (-1.4, 1.6)], OUT),
        poly([(2.9, 1.0), (3.0, -2.5), (1.9, -4.4), (-0.6, -5.0), (-2.7, -4.1), (-3.6, -2.3),
              (-6.2, 0.3), (-5.8, 0.8), (-2.8, 0.4), (-1.2, 1.0)], steel),
        poly([(1.2, -4.4), (-0.6, -4.8), (-2.4, -4.0), (-1.0, -3.6)], light),
        line(0.6, -1.2, 3.4, -1.2, 0.9, OUT),
        poly([(0.4, 0.9), (3.6, 0.6), (3.0, 3.2), (0.2, 2.8)], OUT),
        poly([(0.8, 1.2), (3.1, 1.0), (2.6, 2.7), (0.6, 2.4)], dark),
    ]


def great_helm(steel, light, dark):
    return [
        rect(-3.6, -5.8, 3.8, 2.4, OUT), rect(-3.1, -5.3, 3.3, 1.9, steel),
        poly([(-3.1, -5.3), (3.3, -5.3), (2.6, -6.2), (-2.4, -6.2)], light),
        line(0.4, -1.8, 3.9, -1.8, 0.9, OUT), line(2.4, -0.4, 2.4, 1.6, 0.5, OUT),
        line(-3.1, 0.6, 3.3, 0.6, 0.5, dark),
    ]


def kettle_hat(skin):
    return [
        ell(0.6, -1.6, 2.8, 3.0, OUT), ell(0.6, -1.6, 2.3, 2.5, skin),
        rect(2.2, -2.2, 2.8, -1.6, OUT),
        poly([(-5, -2.2), (6, -2.2), (4.4, -3.4), (2.8, -5.6), (-1.6, -5.6), (-3.4, -3.4)], OUT),
        poly([(-4.2, -2.6), (5.2, -2.6), (3.8, -3.4), (2.4, -5.0), (-1.2, -5.0), (-2.8, -3.4)], "#7c7f86"),
    ]


def hood(skin):
    return [
        ell(0.4, -1.8, 3.4, 3.6, OUT), ell(0.4, -1.8, 2.9, 3.1, "#3e5a34"),
        ell(1.9, -1.2, 1.4, 1.8, "#141218"), rect(2.4, -1.6, 2.9, -1.0, skin),
        poly([(-2.4, 0.5), (-4.6, 2.8), (-1.0, 1.6)], "#3e5a34"),
    ]


STEEL = dict(steel="#8f959e", light="#c7ccd3", dark="#4e5259")
HERO = dict(STEEL, leg="#7d838c", leg2="#8f959e", foot="#6e737b", chest="#8f959e", chest_hi="#b4bac2",
            fauld="#7d838c", arm="#858b94", arm_hi="#a7adb5", hand="#6e737b", weapon="sword")
HERO["head"] = sallet(HERO["steel"], HERO["light"], HERO["dark"])

SOLDIER = dict(steel="#8f959e", light="#b9bec5", dark="#4e5259", leg="#4a3f36", leg2="#3e352e", foot="#2e2822",
               chest="#7a2e2a", chest_hi="#9a4038", fauld="#5e2420", arm="#6a5a4c", arm_hi="#7e6c5c", hand="#c49a78",
               weapon="sword")
SOLDIER["head"] = kettle_hat("#c49a78")

ARCHER = dict(steel="#8f959e", light="#b9bec5", dark="#4e5259", leg="#3e3a30", leg2="#34302a", foot="#2a2620",
              chest="#4a6a3c", chest_hi="#5e8250", fauld="#3e5a34", arm="#5a4a3a", arm_hi="#6e5c4a", hand="#c49a78",
              weapon="bow")
ARCHER["head"] = hood("#c49a78")

BOSS = dict(steel="#5a5560", light="#8a8490", dark="#2e2a32", leg="#4e4954", leg2="#5a5560", foot="#3e3a44",
            chest="#5a5560", chest_hi="#757080", fauld="#4e4954", arm="#55505c", arm_hi="#6e6876", hand="#3e3a44",
            weapon="greatsword", blade="#a8adb5")
BOSS["head"] = great_helm(BOSS["steel"], BOSS["light"], BOSS["dark"])


def main():
    for name, style in [("knight", HERO), ("soldier", SOLDIER), ("archer", ARCHER), ("boss", BOSS)]:
        path = os.path.join(ROOT, "art", name + ".rig.json")
        with open(path, "w") as f:
            json.dump(human(style), f, indent=1)
        print("wrote", path)


if __name__ == "__main__":
    main()
