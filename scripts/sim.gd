extends RefCounted
## The walk itself, on a grid, 20 ticks a second, with no chance in it: the
## same choices always go the same way. The hero walks and fights by
## themselves; it only stops (pending) to ask which way, or which weapon.
## Blows are wound up over the tiles they'll land on; be off them, behind a
## shield, or rolling when they land.

const Level = preload("res://scripts/level.gd")
const TICK := 0.05
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## wind / hit / rest: ticks to raise it, land it, recover. reach: tiles
## ahead; side: tiles either side. guard: what they do about a blow coming.
const WEAPONS := {
	"sword": {"name": "SWORD & SHIELD", "how": "Waits behind the shield, then strikes back.", "wind": 5, "hit": 2, "rest": 6, "dmg": 20, "cost": 18, "reach": 1, "side": 0, "guard": "block", "bars": [2, 3, 1]},
	"spear": {"name": "SPEAR", "how": "Pokes from two steps off, and backs away.", "wind": 6, "hit": 2, "rest": 7, "dmg": 19, "cost": 17, "reach": 2, "side": 0, "guard": "step", "bars": [2, 3, 3]},
	"greatsword": {"name": "GREATSWORD", "how": "Slow, wide swings. Breaks shields, knocks them flat.", "wind": 12, "hit": 3, "rest": 12, "dmg": 52, "cost": 32, "reach": 1, "side": 1, "guard": "trade", "bars": [5, 1, 2], "heavy": true},
	"daggers": {"name": "TWIN DAGGERS", "how": "Rolls past the blow and stabs them in the back.", "wind": 3, "hit": 1, "rest": 4, "dmg": 12, "cost": 10, "reach": 1, "side": 0, "guard": "roll", "bars": [1, 5, 1], "back": 3.0},
}
const FOES := {
	"s": {"name": "SHAMBLER", "hp": 55, "walk": 9, "wake": 5, "size": 1, "turn": 3, "blows": [{"wind": 14, "hit": 2, "rest": 14, "dmg": 26, "reach": 1, "side": 0}], "wait": 6},
	"h": {"name": "HOUND", "hp": 28, "walk": 4, "wake": 6, "size": 1, "turn": 1, "blows": [{"wind": 8, "hit": 2, "rest": 11, "dmg": 20, "reach": 2, "side": 0}], "wait": 6},
	"a": {"name": "ARCHER", "hp": 26, "walk": 9, "wake": 7, "size": 1, "turn": 3, "blows": [{"wind": 17, "hit": 2, "rest": 14, "dmg": 24, "reach": 7, "side": 0, "arrow": true}], "wait": 10},
	"k": {"name": "SENTINEL", "hp": 60, "walk": 8, "wake": 5, "size": 1, "turn": 8, "shield": true, "blows": [{"wind": 15, "hit": 2, "rest": 16, "dmg": 34, "reach": 2, "side": 0}], "wait": 7},
	"B": {"name": "THE GATE WARDEN", "hp": 380, "walk": 8, "wake": 8, "size": 2, "turn": 7, "boss": true, "wait": 5, "blows": [
		{"wind": 17, "hit": 3, "rest": 15, "dmg": 36, "reach": 1, "side": 1},
		{"wind": 22, "hit": 3, "rest": 20, "dmg": 50, "reach": 3, "side": 0, "heavy": true},
		{"wind": 16, "hit": 3, "rest": 16, "dmg": 32, "reach": 0, "side": 0, "ring": true}]},
}
const HP := 100.0
const STAM := 100.0
const FLASKS := 2
const FLASK := 45.0


class One extends RefCounted:
	var kind := ""  # "" the hero, else a letter in FOES
	var def: Dictionary
	var pos := Vector2i.ZERO
	var from := Vector2i.ZERO  # (where it's stepping from)
	var dir := Vector2i(0, -1)
	var size := 1
	var hp := 1.0
	var max_hp := 1.0
	var state := "idle"  # idle walk wind hit rest block roll drink stun turn dead
	var t := 0  # ticks left in it
	var len := 1
	var awake := false
	var blow: Dictionary
	var tiles: Array = []  # (where the blow will land)
	var wait := 0
	var shove := 0.0  # (how near it is to being knocked off balance)
	var blows_done := 0

	func go(s: String, ticks: int) -> void:
		state = s
		t = ticks
		len = maxi(1, ticks)

	func body() -> Array:
		var out := []
		for y in size:
			for x in size:
				out.append(pos + Vector2i(x, y))
		return out

	func ready() -> bool:
		return state == "idle"


var hero: One
var foes: Array = []
var weapon := "sword"
var stam := STAM
var rest_t := 0  # (ticks till stamina starts coming back)
var flasks := FLASKS
var found: Array = []  # weapons seen on this walk
var stops: Array = []  # the stops still to come
var pending: Dictionary = {}  # a question for you: {kind, id}
var way := ""  # left or right, once picked
var over := ""  # "win" or "lose"
var ended := {}  # how it ended: {by, how}
var events: Array = []  # for the screen: {what, pos, ...}
var ticks := 0
var held := 0  # (ticks spent waiting for an opening)
var near: Dictionary = {}  # tile -> steps from the hero


func _init(start_weapon := "sword") -> void:
	weapon = start_weapon
	hero = One.new()
	hero.pos = Level.find("H")
	hero.from = hero.pos
	hero.hp = HP
	hero.max_hp = HP
	stops = Level.ROAD.duplicate()
	for y in Level.MAP.size():
		var row: String = Level.MAP[y]
		for x in row.length():
			if FOES.has(row[x]):
				var f := One.new()
				f.kind = row[x]
				f.def = FOES[row[x]]
				f.pos = Vector2i(x, y)
				f.from = f.pos
				f.dir = Vector2i(0, 1)
				f.size = f.def.size
				f.hp = f.def.hp
				f.max_hp = f.hp
				foes.append(f)
	_spread()
	events.append({"what": "say", "id": "start"})


## One tick of the walk.
func step() -> void:
	if over != "" or not pending.is_empty():
		return
	ticks += 1
	_advance(hero)
	for f in foes:
		if f.state != "dead":
			_advance(f)
	if over != "":
		return
	rest_t -= 1
	if rest_t <= 0 and not hero.state in ["wind", "hit", "roll"]:
		stam = minf(STAM, stam + (0.5 if hero.state == "block" else 1.9))
	for f in foes:
		if not f.awake and f.state != "dead" and near.get(f.pos, 99) <= f.def.wake:
			f.awake = true
			f.wait = 6
			events.append({"what": "wake", "pos": f.pos, "who": f})
	if hero.ready():
		_hero()
	for f in foes:
		if f.awake and f.ready():
			_foe(f)


## Answer the question: "left"/"right" at the fork, "take"/"keep" at a weapon.
func choose(answer: String) -> void:
	if pending.is_empty():
		return
	if pending.kind == "fork":
		way = answer
		stops = (Level.LEFT if answer == "left" else Level.RIGHT) + Level.LAST
	elif answer == "take":
		weapon = pending.id
		events.append({"what": "take", "pos": hero.pos})
	pending = {}


func fighting() -> Array:
	return foes.filter(func(f): return f.awake and f.state != "dead")


# ── The grid ─────────────────────────────────────────────────────────────────

func taken(p: Vector2i, but = null) -> bool:
	if hero != but and hero.pos == p:
		return true
	for f in foes:
		if f != but and f.state != "dead" and p in f.body():
			return true
	return false


func fits(a: One, p: Vector2i, through := false) -> bool:
	for y in a.size:
		for x in a.size:
			var q := p + Vector2i(x, y)
			if Level.wall(q) or (not through and taken(q, a)):
				return false
	return true


## How far everything is from the hero, on foot.
func _spread() -> void:
	near = {hero.pos: 0}
	var line := [hero.pos]
	while not line.is_empty():
		var p: Vector2i = line.pop_front()
		if near[p] >= 10:
			continue
		for d in DIRS:
			var q: Vector2i = p + d
			if not near.has(q) and not Level.wall(q):
				near[q] = near[p] + 1
				line.append(q)


## The first step of the shortest way to somewhere that's good(tile).
## ZERO: already there, or no way.
func _toward(a: One, good: Callable, through := false) -> Vector2i:
	if good.call(a.pos):
		return Vector2i.ZERO
	var seen := {a.pos: Vector2i.ZERO}
	var line := [a.pos]
	while not line.is_empty():
		var p: Vector2i = line.pop_front()
		for d in DIRS:
			var q: Vector2i = p + d
			if seen.has(q) or not fits(a, q, through):
				continue
			var first: Vector2i = d if p == a.pos else seen[p]
			if good.call(q):
				return first
			seen[q] = first
			line.append(q)
	return Vector2i.ZERO


## The tiles a blow lands on, struck from p facing d.
func lands(p: Vector2i, size: int, d: Vector2i, b: Dictionary) -> Array:
	var out := []
	if b.get("ring", false):
		for y in range(-1, size + 1):
			for x in range(-1, size + 1):
				if (x < 0 or y < 0 or x >= size or y >= size) and not Level.wall(p + Vector2i(x, y)):
					out.append(p + Vector2i(x, y))
		return out
	var across := Vector2i(absi(d.y), absi(d.x))
	var edge := p + Vector2i(maxi(0, d.x), maxi(0, d.y)) * (size - 1)
	for s in range(-int(b.side), size + int(b.side)):
		for r in range(1, int(b.reach) + 1):
			var q := edge + across * s + d * r
			if Level.wall(q) or b.get("arrow", false) and _foe_on(q):  # (no shooting through a friend)
				break
			out.append(q)
	return out


func _foe_on(p: Vector2i) -> bool:
	for f in foes:
		if f.state != "dead" and p in f.body():
			return true
	return false


func _facing(p: Vector2i, size: int, b: Dictionary, at: Array) -> Vector2i:
	for d in DIRS:
		for q in lands(p, size, d, b):
			if q in at:
				return d
	return Vector2i.ZERO


func _look(a: One, b: One) -> Vector2i:
	var to := Vector2(b.pos - a.pos) + Vector2.ONE * (b.size - a.size) * 0.5
	if absf(to.x) > absf(to.y):
		return Vector2i(1 if to.x > 0 else -1, 0)
	return Vector2i(0, 1 if to.y > 0 else -1)


func _gap(a: One, b: One) -> int:
	var best := 99
	for p in a.body():
		for q in b.body():
			best = mini(best, absi(p.x - q.x) + absi(p.y - q.y))
	return best


func _walk(a: One, d: Vector2i, ticks_: int, how := "walk", face := true) -> void:
	a.from = a.pos
	a.pos += d
	if face:
		a.dir = d
	a.go(how, ticks_)
	if a == hero:
		_spread()


# ── Blows ────────────────────────────────────────────────────────────────────

func _swing(a: One, b: Dictionary, d: Vector2i) -> void:
	a.dir = d
	a.blow = b
	a.tiles = lands(a.pos, a.size, d, b)
	var wind: int = b.wind
	if a.kind == "B" and a.hp < a.max_hp * 0.5:  # (hurt: it hurries)
		wind = int(wind * 0.8)
	a.go("wind", wind)
	if a == hero:
		stam -= b.cost
		rest_t = 10
		held = 0


func _advance(a: One) -> void:
	if a.state == "idle":
		a.wait = maxi(0, a.wait - 1)
		return
	a.t -= 1
	if a.t > 0:
		return
	match a.state:
		"wind":
			a.go("hit", a.blow.hit)
			_land(a)
			if a.state == "hit":
				a.blows_done += 1
		"hit":
			a.go("rest", a.blow.rest)
		"rest":
			a.tiles = []
			a.wait = 0 if a == hero else int(a.def.wait)
			a.go("idle", 0)
		"drink":
			hero.hp = minf(HP, hero.hp + FLASK)
			events.append({"what": "heal", "pos": a.pos})
			a.go("idle", 0)
		_:
			a.from = a.pos
			a.go("idle", 0)


func _on(a: One, tiles: Array) -> bool:
	for p in a.body():
		if p in tiles:
			return true
	return a.state == "walk" and a.t > a.len / 2 and a.from in tiles  # (half out of it isn't out)


func _land(a: One) -> void:
	events.append({"what": "swing", "pos": a.pos, "who": a, "tiles": a.tiles})
	if a == hero:
		for f in foes:
			if f.state != "dead" and _on(f, a.tiles):
				_hurt_foe(f)
		return
	if hero.state == "dead" or not _on(hero, a.tiles):
		return
	if hero.state == "roll":
		events.append({"what": "miss", "pos": hero.pos})
		return
	var dmg: float = a.blow.dmg
	if hero.state == "block" and hero.dir == _look(hero, a):
		stam -= dmg * 0.9
		rest_t = 8
		events.append({"what": "block", "pos": hero.pos, "dir": hero.dir})
		if a.blow.get("heavy", false):
			dmg *= 0.4
		elif stam >= 0.0:
			hero.go("idle", 0)
			return
		else:
			dmg *= 0.5
		if stam < 0.0:
			stam = 0.0
			_wound(a, dmg, "guard")
			if hero.state != "dead":
				hero.go("stun", 14)
			return
		_wound(a, dmg, "guard")
		return
	_wound(a, dmg, "")


func _wound(by: One, dmg: float, how: String) -> void:
	var was := hero.state
	hero.hp -= dmg
	events.append({"what": "hurt", "pos": hero.pos, "dmg": int(dmg)})
	if hero.hp <= 0.0:
		hero.hp = 0.0
		if how == "guard":
			how = "through the shield"
		elif was == "wind" or was == "hit":
			how = "in the middle of a swing"
		elif was == "rest":
			how = "while recovering from a swing"
		elif was == "drink":
			how = "while drinking"
		elif was == "stun":
			how = "while off balance"
		elif stam < 25.0:
			how = "out of breath"
		elif hero.dir != _look(hero, by):
			how = "from a side they weren't watching"
		else:
			how = "with nowhere to go"
		ended = {"by": by.def.name, "how": how}
		hero.go("dead", 1)
		over = "lose"
	elif dmg >= 24.0 and hero.state != "wind":
		hero.tiles = []
		hero.go("stun", 7)


func _hurt_foe(f: One) -> void:
	var w: Dictionary = WEAPONS[weapon]
	var dmg: float = w.dmg
	var behind := f.dir == hero.dir
	f.awake = true
	if f.def.get("shield", false) and f.state in ["idle", "walk", "turn"] and f.dir == -hero.dir:
		if w.get("heavy", false):
			f.go("stun", 22)
			f.tiles = []
			events.append({"what": "break", "pos": f.pos, "dir": f.dir})
			dmg *= 0.6
		else:
			events.append({"what": "block", "pos": f.pos, "dir": f.dir})
			f.hp -= dmg * 0.1
			dmg = 0.0
	if behind and w.has("back"):
		dmg *= w.back
		events.append({"what": "back", "pos": f.pos})
	if dmg > 0.0:
		f.hp -= dmg
		events.append({"what": "cut", "pos": f.pos, "who": f, "dmg": int(dmg)})
	if f.hp <= 0.0:
		f.tiles = []
		f.go("dead", 1)
		events.append({"what": "die", "pos": f.pos, "who": f})
		return
	f.shove += dmg
	var need := 130.0 if f.def.get("boss", false) else 40.0
	if f.shove >= need and f.state != "stun":
		f.shove = 0.0
		f.tiles = []
		f.go("stun", 26 if f.def.get("boss", false) else 14)
		events.append({"what": "break", "pos": f.pos, "dir": f.dir})


# ── The hero's own mind ──────────────────────────────────────────────────────

## The blow about to land on tile p soonest: [who, ticks]; [] if none.
func _coming(p: Vector2i) -> Array:
	var best := []
	for f in foes:
		if f.state == "wind" and p in f.tiles and (best.is_empty() or f.t < best[1]):
			best = [f, f.t]
	return best


func _safe_step(a: One, want_back = null) -> Vector2i:
	var best := Vector2i.ZERO
	var score := -99.0
	for d in DIRS:
		var q: Vector2i = a.pos + d
		if not fits(a, q) or not _coming(q).is_empty():
			continue
		var s := 0.0
		for f in fighting():
			var g := 99
			for c in f.body():
				g = mini(g, absi(c.x - q.x) + absi(c.y - q.y))
			s += minf(g, 4.0)
			if f == want_back and q - f.pos == -f.dir:
				s += 20.0
		if s > score:
			score = s
			best = d
	return best


func _roll(cost: float, at = null) -> bool:
	if stam < cost:
		return false
	if at != null and at.size == 1 and _gap(hero, at) == 1:  # right past them, if there's room behind
		var d := _look(hero, at)
		var past: Vector2i = hero.pos + d * 2
		if fits(hero, past) and _coming(past).is_empty():
			stam -= cost
			rest_t = 8
			_walk(hero, d * 2, 7, "roll")
			return true
	var d2 := _safe_step(hero, at)
	if d2 == Vector2i.ZERO:
		return false
	stam -= cost
	rest_t = 8
	var two: Vector2i = hero.pos + d2 * 2
	var far: bool = fits(hero, two) and _coming(two).is_empty() and at != null and at.size > 1
	_walk(hero, d2 * (2 if far else 1), 7, "roll")
	return true


func _hero() -> void:
	var w: Dictionary = WEAPONS[weapon]
	var about := fighting()
	if about.is_empty():
		_travel()
		return
	var blow := _coming(hero.pos)
	if not blow.is_empty():
		var by: One = blow[0]
		var left: int = blow[1]
		var can := _facing(hero.pos, 1, w, by.body())
		if can != Vector2i.ZERO and w.guard == "trade" and w.wind < left and stam >= w.cost and not by.def.get("boss", false):
			_swing(hero, w, can)  # (it lands first)
			return
		if left > 9 and w.guard != "step":
			if can != Vector2i.ZERO and w.wind + w.hit + w.rest < left and stam >= w.cost + 20.0:
				_swing(hero, w, can)
			return
		match w.guard:
			"block":
				if by.blow.get("heavy", false) and _roll(28.0, by):
					return
				if stam >= 8.0:
					hero.dir = _look(hero, by)
					hero.go("block", left + 2)
					return
			"step":
				var d := _safe_step(hero)
				if d != Vector2i.ZERO and left >= 4:
					_walk(hero, d, 5, "walk", false)
					return
				if _roll(26.0, by):
					return
			"roll":
				if _roll(16.0, by):
					return
			"trade":
				if _roll(34.0, by):
					return
		return
	# a drink, when there's a moment for it
	var close := 99
	for f in about:
		var g := _gap(hero, f)
		if f.state == "stun" or f.state == "rest" and f.t > 10:
			g += 2
		close = mini(close, g)
	if flasks > 0 and hero.hp < HP * 0.5 and (close >= 3 or hero.hp < HP * 0.3 and close >= 2):
		_drink()
		return
	if hero.hp < HP * 0.4 and flasks > 0 and close < 3 and held < 50:
		var away := _safe_step(hero)
		held += 5
		if away != Vector2i.ZERO:
			_walk(hero, away, 5, "walk", false)
			return
	# who to go for: the nearest, the weakest of those
	about.sort_custom(func(a, b):
		var ga := _gap(hero, a)
		var gb := _gap(hero, b)
		return ga < gb if ga != gb else a.hp < b.hp)
	var at: One = about[0]
	var keep := {"block": 20.0, "step": 10.0, "roll": 16.0, "trade": 0.0}
	var spare: float = keep[w.guard]
	if at.state in ["rest", "stun"] and at.t >= w.wind:  # (an opening: spend it all)
		spare = 0.0
	var tired: bool = stam < w.cost + spare
	var d := _facing(hero.pos, 1, w, at.body())
	if d != Vector2i.ZERO:
		var shut: bool = at.def.get("shield", false) and at.state in ["idle", "walk", "turn"] and at.dir == -d and not w.get("heavy", false)
		if not tired and (not shut or held > 45):
			_swing(hero, w, d)
			return
		held += 1
		hero.dir = _look(hero, at)
		if tired and w.guard != "block" and at.state != "stun":  # get some room to breathe
			var off := _safe_step(hero)
			if off != Vector2i.ZERO and _gap(hero, at) < 2:
				_walk(hero, off, 6, "walk", false)
		return
	if tired and _gap(hero, at) <= 3:
		hero.dir = _look(hero, at)
		return
	var body := at.body()
	var good := func(p: Vector2i) -> bool: return _facing(p, 1, w, body) != Vector2i.ZERO
	var go := _toward(hero, good)
	if go == Vector2i.ZERO:
		go = _toward(hero, good, true)
	var next := hero.pos + go
	if go != Vector2i.ZERO and fits(hero, next):
		var there := _coming(next)
		if there.is_empty() or there[1] > 12:  # (not into a blow)
			_walk(hero, go, 5)
			return
	hero.dir = _look(hero, at)


func _drink() -> void:
	flasks -= 1
	hero.go("drink", 14)
	events.append({"what": "drink", "pos": hero.pos})


func _travel() -> void:
	held = 0
	if hero.hp < HP * 0.6 and flasks > 0:
		_drink()
		return
	if stops.is_empty():
		return
	var stop: String = stops[0]
	var at := Level.find(stop)
	if stop == "E":
		at += Vector2i(0, 1)
	if hero.pos == at:
		stops.pop_front()
		if stop == "E":
			over = "win"
			hero.dir = Vector2i(0, -1)
			events.append({"what": "lit", "pos": Level.find("E")})
			return
		if Level.SAID.has(stop):
			events.append({"what": "say", "id": stop})
		if Level.ITEMS.has(stop):
			var id: String = Level.ITEMS[stop]
			if not id in found:
				found.append(id)
			if id != weapon:
				pending = {"kind": "weapon", "id": id}
		elif stop == "F":
			pending = {"kind": "fork"}
		return
	var go := _toward(hero, func(p: Vector2i) -> bool: return p == at)
	if go != Vector2i.ZERO:
		_walk(hero, go, 6)


# ── The others ───────────────────────────────────────────────────────────────

func _foe(f: One) -> void:
	if f.wait > 0:
		if f.def.turn <= 3:
			f.dir = _look(f, hero)
		return
	var want := Vector2i.ZERO
	var with: Dictionary = {}
	var blows: Array = f.def.blows
	for k in blows.size():
		var b: Dictionary = blows[(k + f.blows_done) % blows.size()]
		var d := _facing(f.pos, f.size, b, [hero.pos])
		if d == Vector2i.ZERO:
			continue
		if b.get("ring", false):  # (only for someone round the side or back of it)
			if _look(f, hero) == f.dir:
				continue
			d = f.dir
		want = d
		with = b
		break
	if want != Vector2i.ZERO:
		if want != f.dir and f.def.turn > 3:
			f.dir = want
			f.go("turn", f.def.turn)
			return
		_swing(f, with, want)
		return
	var good := func(p: Vector2i) -> bool:
		for b in blows:
			if not b.get("ring", false) and _facing(p, f.size, b, [hero.pos]) != Vector2i.ZERO:
				return true
		return false
	var go := _toward(f, good)
	if go == Vector2i.ZERO:
		go = _toward(f, good, true)
	if go == Vector2i.ZERO or not fits(f, f.pos + go):
		f.wait = 4
		return
	_walk(f, go, f.def.walk)
