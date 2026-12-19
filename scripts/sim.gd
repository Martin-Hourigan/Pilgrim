extends RefCounted
## The crawl, in turns. The army moves as one: the front rank leads and the
## others follow in its footsteps, one rank to a cell, three to a rank.
## Turning costs nothing; a step, a strafe, backing up or waiting is a turn.
## After each turn everyone who can reach a foe hits it, then the foes go.

const Dungeon = preload("res://scripts/dungeon.gd")
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  # N E S W
const WIDE := 3  # soldiers to a rank
const MOST := 30
## reach: 1 next to them; 2 also two cells off in a straight line; more: shot.
## guard: how much of a blow they take.
const KINDS := {
	"sword": {"name": "SWORD", "hp": 30, "dmg": 7, "reach": 1, "guard": 0.5},
	"spear": {"name": "SPEAR", "hp": 22, "dmg": 6, "reach": 2, "guard": 1.0},
	"bow": {"name": "BOW", "hp": 16, "dmg": 4, "reach": 5, "guard": 1.0},
}
const ORDER := ["sword", "spear", "bow"]  # front to back
## every: acts one turn in this many. cleave: hits two at once.
const FOES := {
	"r": {"name": "RAT", "hp": 10, "dmg": 3, "reach": 1, "every": 1},
	"s": {"name": "SKELETON", "hp": 30, "dmg": 6, "reach": 1, "every": 1},
	"a": {"name": "GOBLIN ARCHER", "hp": 14, "dmg": 4, "reach": 4, "every": 1},
	"b": {"name": "BRUTE", "hp": 80, "dmg": 11, "reach": 1, "every": 2, "cleave": true},
}
const SEE := 6
const START := {"sword": 4, "spear": 3, "bow": 2}


class Man extends RefCounted:
	var kind := ""
	var hp := 1.0
	var max_hp := 1.0
	var id := 0


class Foe extends RefCounted:
	var kind := ""
	var def: Dictionary
	var pos := Vector2i.ZERO
	var hp := 1.0
	var max_hp := 1.0
	var awake := false
	var id := 0


var luck := RandomNumberGenerator.new()
var floor_: Dungeon
var depth := 1
var men: Array = []  # alive, in rank order
var ranks: Array = []  # arrays of men, front first
var trail: Array = []  # cells, the leader's first; rank i stands on trail[i]
var dir := 0
var foes: Array = []
var cages: Array = []
var seen: Dictionary = {}  # cell -> true, once seen
var now_seen: Dictionary = {}
var turns := 0
var slain := 0
var over := false
var events: Array = []  # for the screen: {what, ...}
var _ids := 0


func _init(seed_ := 1) -> void:
	luck.seed = seed_
	for k in ORDER:
		for i in START[k]:
			men.append(_man(k))
	_floor(1)


func _man(kind: String) -> Man:
	var m := Man.new()
	m.kind = kind
	m.max_hp = KINDS[kind].hp
	m.hp = m.max_hp
	_ids += 1
	m.id = _ids
	return m


func _floor(d: int) -> void:
	depth = d
	floor_ = Dungeon.new(luck, d)
	trail = [floor_.start]
	foes.clear()
	for it in floor_.foes:
		var f := Foe.new()
		f.kind = it[0]
		f.def = FOES[it[0]]
		f.pos = it[1]
		f.max_hp = f.def.hp * (1.0 + 0.15 * (d - 1))
		f.hp = f.max_hp
		_ids += 1
		f.id = _ids
		foes.append(f)
	cages = floor_.cages.duplicate(true)
	seen.clear()
	dir = 0
	_form()
	_look()
	events.append({"what": "floor", "depth": d})


## The ranks again, from whoever's left: swords in front, then spears, then bows.
func _form() -> void:
	men = men.filter(func(m): return m.hp > 0.0)
	men.sort_custom(func(a, b): return ORDER.find(a.kind) < ORDER.find(b.kind) or a.kind == b.kind and a.id < b.id)
	ranks.clear()
	for i in men.size():
		if i % WIDE == 0:
			ranks.append([])
		ranks[-1].append(men[i])
	if men.is_empty():
		over = true


## Where rank i stands (the ranks not yet strung out wait on the last cell).
func at(i: int) -> Vector2i:
	return trail[mini(i, trail.size() - 1)]


## Which way rank i faces: toward the rank in front of it.
func facing(i: int) -> Vector2i:
	for k in range(i, 0, -1):
		var d := at(k - 1) - at(k)
		if d != Vector2i.ZERO:
			return d
	return DIRS[dir]


func army_cells() -> Dictionary:
	var out := {}
	for i in ranks.size():
		out[at(i)] = i
	return out


func foe_at(p: Vector2i) -> Foe:
	for f in foes:
		if f.pos == p:
			return f
	return null


func open_at(p: Vector2i) -> bool:
	return not floor_.wall(p) and foe_at(p) == null


# ── What you do ──────────────────────────────────────────────────────────────

func turn(by: int) -> void:
	if over:
		return
	dir = (dir + by + 4) % 4
	events.append({"what": "turn"})


func forward() -> bool:
	return _step(DIRS[dir])


func strafe(side: int) -> bool:
	return _step(DIRS[(dir + side + 4) % 4], true)


func back() -> bool:
	if over:
		return false
	var n := ranks.size()
	var behind: Vector2i = trail[n] if trail.size() > n else at(n - 1) - facing(n - 1)
	if not open_at(behind) or army_cells().has(behind):
		return _bump()
	if trail.size() <= n:
		trail.append(behind)
	trail.pop_front()
	_tick()
	return true


func wait() -> void:
	if not over:
		_tick()


func _step(d: Vector2i, side := false) -> bool:
	if over:
		return false
	var to: Vector2i = trail[0] + d
	if floor_.wall(to):
		return _bump()
	if foe_at(to) != null:  # (pressing into them: a turn of fighting)
		_tick()
		return true
	var mine := army_cells()
	if mine.has(to):
		if side or ranks.size() < 2:
			return _bump()
		# about face: the column turns round and the front rank goes to the other end
		var cells := []
		for i in ranks.size():
			cells.append(at(i))
		cells.reverse()
		trail = cells
		dir = DIRS.find(trail[0] - trail[1]) if trail.size() > 1 and trail[0] != trail[1] else (dir + 2) % 4
		events.append({"what": "about"})
		_tick()
		return true
	trail.push_front(to)
	if trail.size() > MOST + 4:
		trail.resize(MOST + 4)
	_tick()
	return true


func _bump() -> bool:
	events.append({"what": "bump"})
	return false


# ── A turn ───────────────────────────────────────────────────────────────────

func _tick() -> void:
	turns += 1
	_take()
	if over:
		return
	_look()
	_strike()
	_foes()
	_form()
	_look()


## Cages opened and stairs taken, by the front rank.
func _take() -> void:
	for c in cages.duplicate():
		if c.at == trail[0]:
			cages.erase(c)
			var n := mini(c.count, MOST - men.size())
			for i in n:
				men.append(_man(c.kind))
			_form()
			events.append({"what": "join", "kind": c.kind, "count": n, "pos": c.at})
	if trail[0] == floor_.stairs:
		for m in men:  # (a breather on the stairs)
			m.hp = minf(m.max_hp, m.hp + m.max_hp * 0.25)
		_floor(depth + 1)


func _strike() -> void:
	for i in ranks.size():
		var c := at(i)
		if i > 0 and c == at(i - 1):
			continue  # (still filing in)
		for m in ranks[i]:
			var f := _target(c, KINDS[m.kind].reach, facing(i))
			if f == null:
				continue
			f.hp -= KINDS[m.kind].dmg
			f.awake = true
			events.append({"what": "hit", "by": m, "who": f, "from": c, "to": f.pos, "kind": m.kind, "dmg": KINDS[m.kind].dmg})
			if f.hp <= 0.0:
				foes.erase(f)
				slain += 1
				events.append({"what": "die", "who": f, "pos": f.pos})


## Who a soldier on cell c can hit: next to them first (the one ahead if
## there's a choice), then two off in a line, then the nearest in sight.
func _target(c: Vector2i, reach: int, ahead: Vector2i) -> Foe:
	var f := foe_at(c + ahead)
	if f != null:
		return f
	for d in DIRS:
		f = foe_at(c + d)
		if f != null:
			return f
	if reach >= 2:
		for d in [ahead] + DIRS:
			if not floor_.wall(c + d):
				f = foe_at(c + d * 2)
				if f != null:
					return f
	if reach > 2:
		var best: Foe = null
		for o in foes:
			var g := _far(c, o.pos)
			if g <= reach and (best == null or g < _far(c, best.pos)) and clear(c, o.pos):
				best = o
		return best
	return null


func _foes() -> void:
	var mine := army_cells()
	for f in foes.duplicate():
		if not f.awake or not f in foes:
			continue
		if turns % f.def.every != 0:
			continue
		var hit := -1
		for d in DIRS:
			if mine.has(f.pos + d):
				hit = mine[f.pos + d]
				break
		if hit < 0 and f.def.reach > 1:
			for p in mine:
				if _far(f.pos, p) <= f.def.reach and clear(f.pos, p):
					hit = mine[p]
					break
		if hit >= 0:
			_hurt(f, hit)
			if over:
				return
			continue
		var go := _toward(f, mine)
		if go != Vector2i.ZERO:
			f.pos += go
			events.append({"what": "move", "who": f})


func _hurt(f: Foe, rank: int) -> void:
	var row: Array = ranks[rank].filter(func(m): return m.hp > 0.0)
	if row.is_empty():
		return
	var n := 2 if f.def.get("cleave", false) else 1
	for k in mini(n, row.size()):
		var m: Man = row[(luck.randi() + k) % row.size()]
		var dmg: float = f.def.dmg * (1.0 + 0.1 * (depth - 1)) * KINDS[m.kind].guard
		m.hp -= dmg
		events.append({"what": "hurt", "by": f, "who": m, "from": f.pos, "to": at(rank), "dmg": int(ceil(dmg)), "shot": f.def.reach > 1})
		if m.hp <= 0.0:
			events.append({"what": "fall", "who": m, "pos": at(rank)})
	if men.all(func(m): return m.hp <= 0.0):
		_form()


## One step nearer the army, round walls and each other.
func _toward(f: Foe, mine: Dictionary) -> Vector2i:
	var best := Vector2i.ZERO
	var far: int = _dist_to(mine).get(f.pos, 99)
	for d in DIRS:
		var q: Vector2i = f.pos + d
		if not open_at(q) or mine.has(q):
			continue
		var g: int = _last_dist.get(q, 99)
		if g < far:
			far = g
			best = d
	return best


var _last_dist := {}
var _last_turn := -1


func _dist_to(mine: Dictionary) -> Dictionary:
	if _last_turn == turns:
		return _last_dist
	_last_turn = turns
	var out := {}
	var todo := []
	for p in mine:
		out[p] = 0
		todo.append(p)
	while not todo.is_empty():
		var p: Vector2i = todo.pop_front()
		if out[p] > 16:
			continue
		for d in DIRS:
			var q: Vector2i = p + d
			if not floor_.wall(q) and not out.has(q):
				out[q] = out[p] + 1
				todo.append(q)
	_last_dist = out
	return out


# ── Seeing ───────────────────────────────────────────────────────────────────

func _far(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Nothing solid between two cells.
func clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(1, n):
		var p := Vector2i(Vector2(a).lerp(Vector2(b), i / float(n)).round())
		if floor_.wall(p):
			return false
	return true


func _look() -> void:
	now_seen.clear()
	var from: Vector2i = trail[0]
	for y in range(-SEE, SEE + 1):
		for x in range(-SEE, SEE + 1):
			var p := from + Vector2i(x, y)
			if x * x + y * y <= SEE * SEE + 2 and clear(from, p):
				now_seen[p] = true
				for d in DIRS:  # (the wall faces round what's seen)
					now_seen[p + d] = true
	for p in now_seen:
		seen[p] = true
	for f in foes:
		if now_seen.has(f.pos) and not floor_.wall(f.pos) and clear(from, f.pos):
			if not f.awake:
				f.awake = true
				events.append({"what": "wake", "who": f})
