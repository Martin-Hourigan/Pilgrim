extends RefCounted
## The way from one bonfire to the next, put together from pieces, bottom to
## top. # wall, T pillar, . ground; x somewhere a foe can stand; S E the two
## fires, H where the hero stands; F the fork, L R its two ways, i what's
## lying in a way, M where they meet; G the last gate, B the warden.

const END := [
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
]
const START := [
	"######...######",
	"#####.....#####",
	"#####..H..#####",
	"#####.....#####",
	"#####..S..#####",
	"#####.....#####",
	"###############",
]
const FORK := [
	"######...######",
	"####...M...####",
	"###...###...###",
	"#.....###.....#",
	"#..x..###..x..#",
	"#.x...###...x.#",
	"#.....###.....#",
	"#...x.###.x...#",
	"#.....###.....#",
	"##...#####...##",
	"##.i.#####.i.##",
	"##...#####...##",
	"#.....###.....#",
	"#...x.###.x...#",
	"#.x...###...x.#",
	"#.....###.....#",
	"##.L.#####.R.##",
	"##...#####...##",
	"##.....F.....##",
	"####.......####",
	"######...######",
]
const ROOMS := [
	[
		"######...######",
		"####.......####",
		"###.........###",
		"###..x...x..###",
		"###.........###",
		"###..x...x..###",
		"###.........###",
		"####.......####",
		"######...######",
	],
	[
		"######...######",
		"###.........###",
		"##..x.....x..##",
		"##.T.......T.##",
		"##....x.x....##",
		"##...........##",
		"##.T.......T.##",
		"###.........###",
		"######...######",
	],
	[
		"######...######",
		"#####.....#####",
		"#####.x.x.#####",
		"#####.....#####",
		"####...x...####",
		"####.......####",
		"#####..x..#####",
		"#####.....#####",
		"######...######",
	],
	[
		"######...######",
		"##...........##",
		"##..x.....x..##",
		"##....###....##",
		"##.x..###..x.##",
		"##....###....##",
		"##...........##",
		"####.......####",
		"######...######",
	],
]
## Who's met, easy to hard.
const GROUPS := [
	["s", "h"],
	["ss", "hh", "sh"],
	["ssh", "hhh", "sa", "k"],
	["ssa", "kh", "ssss", "shh"],
	["kss", "hhhh", "kas", "kk"],
]
const WAYS := [["sss", "hhs", "ssa"], ["kssh", "hhhhs", "kkh", "aassh"]]  # (the easier way, the harder)
const SAID := {
	"start": ["The next fire is up the hill. Someone has to light it.", "The old sword, then. It has never broken.", "The wind's gone quiet. Best to be walking."],
	"room": ["They used to tend this road.", "Somebody swept here, once.", "The stones are still warm.", "Names cut in the wall. All crossed out.", "Nobody told them it was over."],
	"fork": ["The road splits around the old wall."],
	"gate": ["Something very big is breathing in there."],
}

var map: Array = []
var stops: Array = []  # {at, what: walk fork flask end, say}
var forks: Array = []  # {left: {foes, flask, stops}, right: ...}
var foes: Array = []  # [letter, tile]
var hero := Vector2i.ZERO
var from := Vector2i.ZERO  # the fire left behind
var to := Vector2i.ZERO  # the fire to light
var hall := 0  # (rows above this are the warden's hall)
var flasks: Array = []  # lying on the ground


func _init(luck: RandomNumberGenerator) -> void:
	var pieces: Array = [["end"], ["room", 4], ["fork", 1], ["room", 3], ["room", 2], ["fork", 0], ["room", 1], ["room", 0], ["start"]]
	var road := []  # (top to bottom; turned round at the end)
	var last := -1
	for piece in pieces:
		match piece[0]:
			"end":
				var s := _lay(END)
				to = s.E[0]
				foes.append(["B", s.B[0]])
				hall = map.size()
				road.append([{"at": to + Vector2i(0, 1), "what": "end"}])
				road.append([{"at": s.G[0], "what": "walk", "say": _pick(luck, SAID.gate)}])
			"start":
				var s := _lay(START)
				hero = s.H[0]
				from = s.S[0]
			"room":
				var k := luck.randi() % ROOMS.size()
				if k == last:
					k = (k + 1) % ROOMS.size()
				last = k
				var s := _lay(ROOMS[k])
				_people(luck, s.x, _pick(luck, GROUPS[piece[1]]))
				road.append([{"at": Vector2i(7, map.size() - 1), "what": "walk", "pick": true, "say": _pick(luck, SAID.room) if luck.randf() < 0.5 else ""}])
			"fork":
				var s := _lay(FORK)
				var hard := luck.randi() % 2
				var fork := {}
				for side in 2:
					var mine := func(p: Vector2i) -> bool: return (p.x > 7) == (side == 1)
					var who: String = _pick(luck, WAYS[1 if side == hard else 0])
					_people(luck, s.x.filter(mine), who)
					var i: Vector2i = s.i.filter(mine)[0]
					var go := [{"at": s.L[0] if side == 0 else s.R[0], "what": "walk"}]
					if side == hard:
						flasks.append(i)
					go.append({"at": i, "what": "flask" if side == hard else "walk"})
					go.append({"at": s.M[0], "what": "walk"})
					fork["left" if side == 0 else "right"] = {"foes": who, "flask": side == hard, "stops": go}
				road.append([{"at": s.F[0], "what": "fork", "fork": forks.size(), "say": _pick(luck, SAID.fork)}])
				forks.append(fork)
	road.reverse()
	for r in road:
		stops.append_array(r)


func _pick(luck: RandomNumberGenerator, of: Array) -> Variant:
	return of[luck.randi() % of.size()]


## Add a piece to the bottom; where its letters are.
func _lay(rows: Array) -> Dictionary:
	var found := {}
	for r in rows:
		var row: String = r
		var clean := ""
		for x in row.length():
			var ch := row[x]
			if not ch in ["#", ".", "T"]:
				if not found.has(ch):
					found[ch] = []
				found[ch].append(Vector2i(x, map.size()))
				ch = ch if ch in ["S", "E"] else "."
			clean += ch
		map.append(clean)
	return found


func _people(luck: RandomNumberGenerator, spots: Array, who: String) -> void:
	var left := spots.duplicate()
	for ch in who:
		if left.is_empty():
			return
		var i := luck.randi() % left.size()
		foes.append([ch, left[i]])
		left.remove_at(i)


func wall(p: Vector2i) -> bool:
	if p.y < 0 or p.y >= map.size() or p.x < 0 or p.x >= 15:
		return true
	return (map[p.y] as String)[p.x] != "."
