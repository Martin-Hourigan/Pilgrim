extends RefCounted
## The way from one bonfire to the next. # wall, T pillar, . ground;
## S the fire you leave, H where the hero stands, E the fire to reach;
## 1 2 3 weapons lying there, F the fork, L R the two ways, M where they meet,
## G the last gate; s shambler, h hound, a archer, k sentinel, B the warden.

const MAP := [
	"###############",
	"#####.....#####",
	"#####..E..#####",
	"#####.....#####",
	"######...######",
	"##...........##",
	"#.............#",
	"#.............#",
	"#..T..B....T..#",
	"#.............#",
	"#.............#",
	"#.............#",
	"#..T.......T..#",
	"##...........##",
	"####.......####",
	"######.G.######",
	"######...######",
	"####...M...####",
	"###...###...###",
	"#.....###.....#",
	"#..h..###...a.#",
	"#.....###.....#",
	"#.h...###..k..#",
	"#.....###.....#",
	"##...#####...##",
	"##.2.#####.3.##",
	"##...#####...##",
	"#.....###.....#",
	"#..s..###..k..#",
	"#.....###.....#",
	"#.h...###...s.#",
	"#.....###.....#",
	"##.L.#####.R.##",
	"##...#####...##",
	"##.....F.....##",
	"####.......####",
	"######...######",
	"####.......####",
	"###....s....###",
	"###.........###",
	"###.s.......###",
	"###.........###",
	"####.......####",
	"######.1.######",
	"######...######",
	"####.......####",
	"###.........###",
	"###....s....###",
	"###.........###",
	"####.......####",
	"######...######",
	"#####.....#####",
	"#####..H..#####",
	"#####.....#####",
	"#####..S..#####",
	"#####.....#####",
	"###############",
]

## The stops along the way, in order; the fork picks between two of them.
const ROAD := ["1", "F"]
const LEFT := ["L", "2", "M"]
const RIGHT := ["R", "3", "M"]
const LAST := ["G", "E"]
const ITEMS := {"1": "spear", "2": "greatsword", "3": "daggers"}

## What's said as they pass.
const SAID := {
	"start": "The next fire is up the hill. Someone has to light it.",
	"1": "A spear, stood up in the dirt. Nobody came back for it.",
	"F": "The road splits around the old wall.",
	"L": "Claw marks on the stone. Deep ones.",
	"R": "Boots, marching on the spot. They never stopped guarding it.",
	"M": "Both roads end here. There is only the gate now.",
	"G": "Something very big is breathing in there.",
}
const FORK := {
	"left": ["THE KENNELS", "Claw marks and howling. Something heavy glints at the far end."],
	"right": ["THE BARRACKS", "Shields and marching boots. Two small blades hang on a hook."],
}


static func find(ch: String) -> Vector2i:
	for y in MAP.size():
		var x: int = (MAP[y] as String).find(ch)
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


static func wall(p: Vector2i) -> bool:
	if p.y < 0 or p.y >= MAP.size() or p.x < 0 or p.x >= (MAP[0] as String).length():
		return true
	return (MAP[p.y] as String)[p.x] in ["#", "T", "S", "E"]
