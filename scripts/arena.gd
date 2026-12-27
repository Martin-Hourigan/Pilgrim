extends RefCounted
## The arena: a set battle screen, in real time. The army stands in lines on a
## grid; drag either end of a line and the rest trail behind it like a snake.
## A soldier falling mid-line splits it in two. Soldiers strike on their own; foes mark the cells
## they're about to hit, then hit whoever's still in them. Waves until the
## army's gone. After a blow a foe moves to a cell beside it. Cells are
## (column, row); row 0 is the row nearest the other side, on both sides.

const Sim = preload("res://scripts/sim.gd")

const COLS := 5
const ROWS := 4
const EVERY := 1.0  # seconds between a soldier's strikes
const BREATHE := 1.5  # seconds between waves
## mark: which cells it hits. wind: seconds the mark shows. rest: seconds after.
const FOES := {
	"r": {"mark": "bite", "wind": 1.0, "rest": 1.4},
	"s": {"mark": "column", "wind": 1.4, "rest": 2.0},
	"a": {"mark": "shot", "wind": 1.2, "rest": 1.8},
	"b": {"mark": "row", "wind": 2.0, "rest": 3.0},
}
## The lines at the start: [kind, cells from one end to the other].
const START := [
	["sword", [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]],
	["spear", [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]],
	["bow", [Vector2i(1, 2), Vector2i(2, 2)]],
]
## How many rows across the gap a soldier reaches, up its column. Swords also
## reach the cells either side of the one in front.
const REACH := {"sword": 1, "spear": 2, "bow": 99}


class Unit extends RefCounted:
	var kind := ""
	var hp := 1.0
	var max_hp := 1.0
	var cd := 0.0
	var id := 0


class Foe extends RefCounted:
	var kind := ""
	var hp := 1.0
	var max_hp := 1.0
	var dmg := 1.0
	var t := 0.0  # until the mark goes down, or until it hits
	var marks: Array = []  # cells marked (none: resting)
	var how := ""  # the blow coming: bite, scratch, cut, shot, smash
	var blows := 0
	var id := 0


var luck := RandomNumberGenerator.new()
var army := {}  # cell -> Unit
var lines: Array = []  # each an array of cells, end to end, joined
var foes := {}  # cell -> Foe
var wave := 0
var slain := 0
var over := false
var time := 0.0
var lull := 0.0  # until the next wave comes
var events: Array = []
var _ids := 0


func _init(seed_ := 0) -> void:
	luck.seed = seed_
	for l in START:
		for c in l[1]:
			army[c] = unit(l[0])
		lines.append((l[1] as Array).duplicate())
	lull = 0.6


func unit(kind: String) -> Unit:
	var m := Unit.new()
	m.kind = kind
	m.max_hp = Sim.KINDS[kind].hp
	m.hp = m.max_hp
	m.cd = EVERY * luck.randf_range(0.3, 1.0)
	_ids += 1
	m.id = _ids
	return m


func foe(kind: String) -> Foe:
	var f := Foe.new()
	f.kind = kind
	var k := 1.0 + 0.12 * maxi(0, wave - 1)
	f.max_hp = Sim.FOES[kind].hp * k
	f.hp = f.max_hp
	f.dmg = Sim.FOES[kind].dmg * k
	f.t = FOES[kind].rest * luck.randf_range(0.4, 1.0)
	_ids += 1
	f.id = _ids
	return f


static func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < COLS and p.y >= 0 and p.y < ROWS


# ── Dragging ─────────────────────────────────────────────────────────────────

## The line a cell is in, or -1.
func line_of(p: Vector2i) -> int:
	for i in lines.size():
		if p in lines[i]:
			return i
	return -1


## Is p an end of its line (where a finger can take hold)?
func is_end(p: Vector2i) -> bool:
	var i := line_of(p)
	return i >= 0 and (lines[i][0] == p or lines[i][-1] == p)


## Moves the end of a line at p one cell toward d, the rest following in its
## steps. Only into an empty cell (or the cell its other end is leaving).
## False if it can't go.
func drag(p: Vector2i, d: Vector2i) -> bool:
	if over or d == Vector2i.ZERO or not is_end(p):
		return false
	var i := line_of(p)
	var line: Array = lines[i]
	if line[0] != p:
		line.reverse()
	var q := p + d
	var tail_leaving: bool = line.size() > 2 and q == line[-1]
	if not inside(q) or (army.has(q) and not tail_leaving):
		return false
	var who: Array = []
	for c in line:
		who.append(army[c])
	for c in line:
		army.erase(c)
	var moved: Array = [q]
	moved.append_array(line.slice(0, line.size() - 1))
	for k in moved.size():
		army[moved[k]] = who[k]
		events.append({"what": "slide", "who": who[k], "from": line[k], "to": moved[k]})
	lines[i] = moved
	return true


## A soldier gone from cell c: its line loses it, splitting in two if it was
## in the middle.
func _cut(c: Vector2i) -> void:
	var i := line_of(c)
	if i < 0:
		return
	var line: Array = lines[i]
	var k := line.find(c)
	var a: Array = line.slice(0, k)
	var b: Array = line.slice(k + 1)
	lines.remove_at(i)
	for part in [a, b]:
		if not part.is_empty():
			lines.append(part)
	if not a.is_empty() and not b.is_empty():
		events.append({"what": "split", "at": c})


# ── Time ─────────────────────────────────────────────────────────────────────

func step(dt: float) -> void:
	if over:
		return
	time += dt
	if foes.is_empty():
		lull -= dt
		if lull <= 0.0:
			_wave()
		return
	for p in army.keys():
		var m: Unit = army[p]
		m.cd -= dt
		if m.cd <= 0.0:
			var at = target(p)
			if at != null:
				m.cd = EVERY
				_strike(p, at)
			else:
				m.cd = 0.0
	for p in foes.keys():
		if not foes.has(p):
			continue
		var f: Foe = foes[p]
		f.t -= dt
		if f.t > 0.0:
			continue
		if f.marks.is_empty():
			f.marks = _aim(p, f)
			f.how = {"r": "bite" if f.blows % 2 == 0 else "scratch", "s": "cut", "a": "shot", "b": "smash"}[f.kind]
			f.t = FOES[f.kind].wind
			events.append({"what": "mark", "who": f, "at": p, "cells": f.marks, "how": f.how})
		else:
			_land(p, f)
			f.blows += 1
			f.marks = []
			f.t = FOES[f.kind].rest
			if not over:
				_wander(p)
	if foes.is_empty() and not over:
		lull = BREATHE
		for m in army.values():
			m.hp = minf(m.max_hp, m.hp + m.max_hp * 0.25)


## How far a soldier at p is from a foe cell q: across the gap, in its column.
static func reach_to(p: Vector2i, q: Vector2i) -> int:
	return p.y + q.y + 1 if p.x == q.x else 99


## The nearest foe in its column within its reach (a sword: or either side of
## the one in front), or null.
func target(p: Vector2i):
	var m: Unit = army[p]
	for r in ROWS:
		var q := Vector2i(p.x, r)
		if foes.has(q) and reach_to(p, q) <= REACH[m.kind]:
			return q
	if m.kind == "sword" and p.y == 0:
		for dx in [-1, 1]:
			var q := Vector2i(p.x + dx, 0)
			if foes.has(q):
				return q
	return null


func _strike(p: Vector2i, q: Vector2i) -> void:
	var m: Unit = army[p]
	var f: Foe = foes[q]
	var dmg: float = Sim.KINDS[m.kind].dmg
	f.hp -= dmg
	events.append({"what": "hit", "who": m, "from": p, "to": q, "dmg": dmg, "kind": m.kind})
	if f.hp <= 0.0:
		foes.erase(q)
		slain += 1
		events.append({"what": "die", "who": f, "at": q})


## The cells a foe at p marks.
func _aim(p: Vector2i, f: Foe) -> Array:
	match FOES[f.kind].mark:
		"bite":
			return [Vector2i(p.x, 0)]
		"column":
			var out: Array = []
			for r in ROWS:
				out.append(Vector2i(p.x, r))
			return out
		"shot":
			var who: Array = army.keys()
			return [who[luck.randi() % who.size()]] if not who.is_empty() else [Vector2i(p.x, 0)]
		"row":
			var best := 0
			var most := -1
			for r in ROWS:
				var n := 0
				for c in COLS:
					n += 1 if army.has(Vector2i(c, r)) else 0
				if n > most:
					most = n
					best = r
			var out: Array = []
			for c in COLS:
				out.append(Vector2i(c, best))
			return out
	return []


func _land(p: Vector2i, f: Foe) -> void:
	events.append({"what": "land", "who": f, "at": p, "cells": f.marks, "how": f.how})
	for c in f.marks:
		if not army.has(c):
			continue
		var m: Unit = army[c]
		var dmg: float = f.dmg * Sim.KINDS[m.kind].guard
		m.hp -= dmg
		events.append({"what": "hurt", "who": m, "at": c, "dmg": dmg})
		if m.hp <= 0.0:
			army.erase(c)
			_cut(c)
			events.append({"what": "fall", "who": m, "at": c})
	if army.is_empty():
		over = true


## After a blow: to an empty cell beside it, if there is one.
func _wander(p: Vector2i) -> void:
	var open: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = p + d
		if inside(q) and not foes.has(q):
			open.append(q)
	if open.is_empty():
		return
	var q: Vector2i = open[luck.randi() % open.size()]
	foes[q] = foes[p]
	foes.erase(p)
	events.append({"what": "move", "who": foes[q], "from": p, "to": q})


## A foe whose cell ahead (toward the army) is empty steps up into it.
func _close_up() -> void:
	for r in range(1, ROWS):
		for c in COLS:
			var p := Vector2i(c, r)
			var q := Vector2i(c, r - 1)
			if foes.has(p) and not foes.has(q) and foes[p].marks.is_empty():
				foes[q] = foes[p]
				foes.erase(p)
				events.append({"what": "move", "who": foes[q], "from": p, "to": q})


func _wave() -> void:
	wave += 1
	var bag := "rrrsa"
	if wave >= 3:
		bag += "ssab"
	if wave >= 5:
		bag += "bbas"
	var open: Array = []
	for r in ROWS:
		for c in COLS:
			open.append(Vector2i(c, r))
	var n := mini(open.size(), 1 + wave)
	for i in n:
		var k: String = bag[luck.randi() % bag.length()]
		var at: Vector2i = open.pop_at(luck.randi() % open.size())
		foes[at] = foe(k)
	_close_up()
	events.append({"what": "wave", "wave": wave})
