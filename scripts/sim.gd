extends RefCounted
## The walk itself, on a grid, 20 ticks a second. The hero walks and fights by
## themselves; you play cards onto them, and answer (pending) at a fork.
## The luck is all in the path and the order of the cards, never in a blow.
## Blows are wound up over the tiles they'll land on; be off them, behind a
## shield, or rolling when they land.

const Level = preload("res://scripts/level.gd")
const TICK := 0.05
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## wind / hit / rest: ticks to raise it, land it, recover. reach: tiles
## ahead; side: tiles either side. guard: what they do about a blow coming.
## lasts: blows landed before it breaks.
const WEAPONS := {
	"plain": {"name": "OLD SWORD", "wind": 5, "hit": 2, "rest": 7, "dmg": 12, "cost": 16, "reach": 1, "side": 0, "guard": "block", "lasts": 10},
	"club": {"name": "WOODEN CLUB", "wind": 7, "hit": 2, "rest": 8, "dmg": 19, "cost": 18, "reach": 1, "side": 0, "guard": "block", "lasts": 10, "knock": 1.6},
	"knife": {"name": "DAGGER", "wind": 3, "hit": 1, "rest": 4, "dmg": 11, "cost": 9, "reach": 1, "side": 0, "guard": "roll", "lasts": 16, "back": 2.5},
	"sword": {"name": "SWORD", "wind": 5, "hit": 2, "rest": 6, "dmg": 22, "cost": 16, "reach": 1, "side": 0, "guard": "block", "lasts": 14},
	"bow": {"name": "BOW", "wind": 9, "hit": 2, "rest": 7, "dmg": 17, "cost": 12, "reach": 6, "side": 0, "guard": "step", "lasts": 12, "bow": true},
	"daggers": {"name": "TWIN DAGGERS", "wind": 3, "hit": 1, "rest": 4, "dmg": 14, "cost": 10, "reach": 1, "side": 0, "guard": "roll", "lasts": 22, "back": 3.0},
	"spear": {"name": "SPEAR", "wind": 6, "hit": 2, "rest": 7, "dmg": 22, "cost": 16, "reach": 2, "side": 0, "guard": "step", "lasts": 15},
	"greatsword": {"name": "GREATSWORD", "wind": 12, "hit": 3, "rest": 12, "dmg": 54, "cost": 30, "reach": 1, "side": 1, "guard": "trade", "lasts": 9, "heavy": true},
}
## "wood steel" counts in a card -> the weapon it is.
const MADE := {"1 0": "club", "0 1": "knife", "1 1": "sword", "2 0": "bow", "0 2": "daggers", "2 1": "spear", "1 2": "greatsword"}
const MATERIALS := ["wood", "steel"]
const ELEMENTS := ["fire", "ice", "lightning"]
const MIXES := {"fire ice": "water", "fire lightning": "explosion", "ice lightning": "storm"}
const SLOTS := ["weapon", "shield", "dodge", "spell"]
const DECK := ["wood", "wood", "wood", "steel", "steel", "steel", "fire", "fire", "ice", "ice", "lightning", "lightning"]
const HAND := 5
const DRAW := 60  # ticks between cards
const SHIELD_LASTS := 6
const SHIELD_MADE := 8
const DODGE_LASTS := 4
const FOES := {
	"s": {"name": "SHAMBLER", "hp": 80, "walk": 9, "wake": 5, "size": 1, "turn": 3, "blows": [{"wind": 14, "hit": 2, "rest": 14, "dmg": 31, "reach": 1, "side": 0}], "wait": 6},
	"h": {"name": "HOUND", "hp": 44, "walk": 4, "wake": 6, "size": 1, "turn": 1, "blows": [{"wind": 8, "hit": 2, "rest": 11, "dmg": 24, "reach": 2, "side": 0}], "wait": 6},
	"a": {"name": "ARCHER", "hp": 38, "walk": 9, "wake": 7, "size": 1, "turn": 3, "blows": [{"wind": 17, "hit": 2, "rest": 14, "dmg": 29, "reach": 7, "side": 0, "arrow": true}], "wait": 10},
	"k": {"name": "SENTINEL", "hp": 100, "walk": 8, "wake": 5, "size": 1, "turn": 8, "shield": true, "blows": [{"wind": 15, "hit": 2, "rest": 16, "dmg": 41, "reach": 2, "side": 0}], "wait": 7},
	"B": {"name": "THE GATE WARDEN", "hp": 760, "walk": 8, "wake": 8, "size": 2, "turn": 7, "boss": true, "wait": 5, "blows": [
		{"wind": 17, "hit": 3, "rest": 15, "dmg": 43, "reach": 1, "side": 1},
		{"wind": 22, "hit": 3, "rest": 20, "dmg": 60, "reach": 3, "side": 0, "heavy": true},
		{"wind": 16, "hit": 3, "rest": 16, "dmg": 38, "reach": 0, "side": 0, "ring": true}]},
}
## RUN: the weapon's picked at the fire and kept; what's picked on the way
## goes on the weapon, the dodge or the spell for the whole walk.
const RUN_WEAPONS := ["sword", "spear", "bow", "greatsword", "daggers", "club", "knife"]
const RUN_PLACES := ["weapon", "dodge", "spell"]
const RUN_ELS := ["fire", "ice", "lightning", "water", "explosion", "storm", "wood", "steel"]
const CHARGES := 3
const HP := 100.0
const STAM := 100.0
const FLASKS := 2
const FLASKS_MAX := 3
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
	var burn := 0  # ticks left alight
	var burn_big := false
	var wet := 0
	var cold := 0  # (slowed)
	var frozen := 0  # (solid)
	var root := 0  # (held where it stands)
	var chill := 0  # (ice hits towards freezing)
	var primed := 0  # (explosion hits planted)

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


var level: Level
var luck := RandomNumberGenerator.new()
var hero: One
var foes: Array = []
var stam := STAM
var rest_t := 0  # (ticks till stamina starts coming back)
var flasks := FLASKS
var stops: Array = []  # the stops still to come
var pending: Dictionary = {}  # a question for you: {kind: card or fork, ...}
var over := ""  # "win" or "lose"
var ended := {}  # how it ended: {by, how}
var events: Array = []  # for the screen: {what, pos, ...}
var ticks := 0
var held := 0  # (ticks spent waiting for an opening)
var near: Dictionary = {}  # tile -> steps from the hero
var full: Dictionary = {}  # tile -> who's on it

# the cards: each is {id, parts} (a mix keeps the ones it was made of)
var hand: Array = []
var deck: Array = []
var spent: Array = []
var draw_t := DRAW
# what's on the hero: el the element, big a double one, left the uses to go
var weapon := {"id": "plain", "el": "", "big": false, "left": 0}
var shield := {"mat": "", "el": "", "big": false, "left": 0}
var dodge := {"el": "", "big": false, "left": 0}
var lays: Dictionary = {}  # tile -> {el, t, big}: fire, ice and water on the ground
var fuses: Array = []  # {at, t, big}
var storm := 0  # ticks of it left
var storm_big := false
var guards := 0  # (blocks less rolls, so a hero with both uses both)
var slain := 0
var run := false
var spell := {"el": "", "big": false}
var charges := CHARGES


func _init(seed_ := 1, arm := "") -> void:
	luck.seed = seed_
	run = arm != ""
	if run:
		weapon.id = arm
	level = Level.new(luck)
	hero = One.new()
	hero.pos = level.hero
	hero.from = hero.pos
	hero.hp = HP
	hero.max_hp = HP
	stops = level.stops.duplicate()
	for it in level.foes:
		var f := One.new()
		f.kind = it[0]
		f.def = FOES[it[0]]
		f.pos = it[1]
		f.from = f.pos
		f.dir = Vector2i(0, 1)
		f.size = f.def.size
		f.hp = f.def.hp
		f.max_hp = f.hp
		foes.append(f)
	deck = DECK.duplicate()
	_shuffle(deck)
	if run:
		pending = {"kind": "pick", "of": offers()}
	else:
		for i in 3:
			_draw()
	_mark()
	_spread()
	events.append({"what": "say", "text": level._pick(luck, Level.SAID.start)})


## One tick of the walk.
func step() -> void:
	if over != "" or not pending.is_empty():
		return
	ticks += 1
	if hand.size() < HAND and not run:
		draw_t -= 1
		if draw_t <= 0:
			_draw()
	_elements()
	_advance(hero)
	for f in foes:
		if f.state != "dead" and f.awake and not (f.cold > 0 and ticks % 2 == 0):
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


# ── The cards ────────────────────────────────────────────────────────────────

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := luck.randi() % (i + 1)
		var was: Variant = a[i]
		a[i] = a[j]
		a[j] = was


func _draw() -> void:
	draw_t = DRAW
	if deck.is_empty():
		deck = spent
		spent = []
		_shuffle(deck)
	if deck.is_empty():
		return
	var id: String = deck.pop_back()
	hand.append({"id": id, "parts": [id]})
	events.append({"what": "draw"})


## The weapon a card is: its wood and steel counted ("" if it isn't one).
static func makes(card: Dictionary) -> String:
	var wood: int = card.parts.count("wood")
	var steel: int = card.parts.count("steel")
	if wood + steel < card.parts.size():
		return ""
	return MADE.get("%d %d" % [wood, steel], "")


## What two cards in the hand make together ("" if nothing).
static func mix(a: Dictionary, b: Dictionary) -> String:
	if makes(a) != "" and makes(b) != "":
		return makes({"parts": a.parts + b.parts})
	if a.parts.size() > 1 or b.parts.size() > 1 or not a.id in ELEMENTS or not b.id in ELEMENTS:
		return ""
	if a.id == b.id:
		return a.id + "2"
	return MIXES.get(a.id + " " + b.id, MIXES.get(b.id + " " + a.id, ""))


func combine(a: int, b: int) -> bool:
	if a == b or a >= hand.size() or b >= hand.size():
		return false
	var id := mix(hand[a], hand[b])
	if id == "":
		return false
	hand[b] = {"id": id, "parts": hand[a].parts + hand[b].parts}
	hand.remove_at(a)
	return true


static func card_name(id: String) -> String:
	return WEAPONS[id].name if WEAPONS.has(id) else el_name(id)


static func el_name(id: String) -> String:
	return ("BIG " + id.trim_suffix("2") if id.ends_with("2") else id).to_upper()


## What playing this card there would give ("" if it can't go there).
func would(card: Dictionary, slot: String) -> String:
	var made := makes(card)
	if made != "":
		if slot == "weapon":
			return WEAPONS[made].name
		if slot == "shield" and card.id in MATERIALS:
			return card.id.to_upper() + " SHIELD"
		return ""
	match slot:
		"weapon":
			return el_name(card.id) + " " + WEAPONS[weapon.id].name
		"spell":
			return "CAST " + el_name(card.id) if not fighting().is_empty() else ""
	return el_name(card.id) + " " + slot.to_upper()


func play(i: int, slot: String) -> bool:
	if i < 0 or i >= hand.size() or over != "":
		return false
	var card: Dictionary = hand[i]
	if would(card, slot) == "":
		return false
	hand.remove_at(i)
	spent.append_array(card.parts)
	var el: String = card.id.trim_suffix("2")
	var big: bool = card.id.ends_with("2")
	var made := makes(card)
	if made != "":
		if slot == "weapon":  # (in place of the old one; what's on it carries over)
			weapon.id = made
			weapon.left = WEAPONS[made].lasts
		else:
			shield.mat = card.id
			shield.left = SHIELD_MADE
	elif slot == "spell":
		_cast(el, big)
	else:
		var on: Dictionary = {"weapon": weapon, "shield": shield, "dodge": dodge}[slot]
		on.el = el
		on.big = big
		if slot == "dodge":
			on.left = DODGE_LASTS
		elif on.left <= 0:
			on.left = WEAPONS.plain.lasts if slot == "weapon" else SHIELD_LASTS
	events.append({"what": "played", "slot": slot, "id": card.id, "pos": hero.pos})
	return true


func _wear(slot: String) -> void:
	var on: Dictionary = {"weapon": weapon, "shield": shield, "dodge": dodge}[slot]
	if on.left <= 0:
		return
	on.left -= 1
	if on.left > 0:
		return
	var broke := false
	if slot == "weapon":
		broke = weapon.id != "plain"
		weapon = {"id": "plain", "el": "", "big": false, "left": 0}
	else:
		on.el = ""
		on.big = false
		if slot == "shield":
			broke = shield.mat != ""
			shield.mat = ""
	events.append({"what": "worn", "slot": slot, "broke": broke, "pos": hero.pos})


## Three to pick from, one for each place: a new one, or a bigger one of what's there.
func offers() -> Array:
	var out := []
	for place in RUN_PLACES:
		var on: Dictionary = {"weapon": weapon, "dodge": dodge, "spell": spell}[place]
		var all := []
		for el in RUN_ELS:
			if not (place == "weapon" and el in MATERIALS) and not (on.el == el and on.big):
				all.append(el)
		out.append({"place": place, "el": all[luck.randi() % all.size()]})
	return out


## The spell, cast now; it takes a charge.
func cast() -> bool:
	if not run or charges <= 0 or spell.el == "" or over != "" or not pending.is_empty() or fighting().is_empty():
		return false
	charges -= 1
	_cast(spell.el, spell.big)
	events.append({"what": "played", "slot": "spell", "id": spell.el, "pos": hero.pos})
	return true


## Answer the question: the card wanted, "left"/"right" at the fork, or which pick.
func choose(answer: String) -> void:
	if pending.is_empty():
		return
	if pending.kind == "pick":
		var o: Dictionary = pending.of[int(answer)]
		var on: Dictionary = {"weapon": weapon, "dodge": dodge, "spell": spell}[o.place]
		on.big = on.el == o.el
		on.el = o.el
		charges = mini(CHARGES, charges + 1)
		pending = {"kind": "fork", "fork": pending.fork} if pending.has("fork") else {}
		return
	if pending.kind == "card":
		deck.append(answer)  # (on top: it turns up next)
		pending = {"kind": "fork", "fork": pending.fork}
		return
	stops = (level.forks[pending.fork][answer].stops as Array) + stops
	pending = {}


# ── The elements ─────────────────────────────────────────────────────────────

func _far(a: Vector2i, f: One) -> int:  # (counting corners as one)
	var best := 99
	for q in f.body():
		best = mini(best, maxi(absi(a.x - q.x), absi(a.y - q.y)))
	return best


func _within(at: Vector2i, r: int) -> Array:
	return foes.filter(func(f): return f.state != "dead" and _far(at, f) <= r)


## Everything alight, wet, cold or on the ground, a tick on.
func _elements() -> void:
	for f in foes:
		if f.state == "dead":
			continue
		f.wet = maxi(0, f.wet - 1)
		f.cold = maxi(0, f.cold - 1)
		f.frozen = maxi(0, f.frozen - 1) if f.state == "stun" else 0
		f.root = maxi(0, f.root - 1)
		if f.burn > 0:
			f.burn -= 1
			if f.burn % 10 == 0:
				_harm(f, 7.0 if f.burn_big else 4.0, "fire")
				if f.state == "dead":
					continue
		for q in f.body():
			if lays.has(q):
				var l: Dictionary = lays[q]
				match l.el:
					"fire":
						if f.burn <= 10:
							_touch(f, "fire", l.big)
					"water":
						f.wet = 80
						f.burn = 0
					"wood":
						lays.erase(q)
						f.root = 50 if l.big else 34
						f.cold = 50
					"steel":
						lays.erase(q)
						_harm(f, 16.0 if l.big else 11.0, "steel")
						if f.state == "dead":
							break
					"ice":
						lays.erase(q)
						if f.size == 1:
							_stun(f, 26 if l.big else 16)
						f.cold = 50
				f.awake = true
	for q in lays.keys():
		lays[q].t -= 1
		if lays[q].t <= 0:
			lays.erase(q)
	for x in fuses.duplicate():
		x.t -= 1
		if x.t <= 0:
			fuses.erase(x)
			_blast(x.at, 2 if x.big else 1, 26.0)
	if storm > 0:
		storm -= 1
		if storm % 10 == 0:
			var about := fighting().filter(func(f): return _far(hero.pos, f) <= 5)
			about.sort_custom(func(a, b): return _far(hero.pos, a) < _far(hero.pos, b))
			if not about.is_empty():
				var f: One = about[(storm / 10) % mini(2, about.size())]
				events.append({"what": "strike", "pos": f.pos, "who": f})
				_zap(f, 20.0 if storm_big else 13.0, 0)


## Hurt that isn't a blade: shields don't stop it.
func _harm(f: One, dmg: float, by: String) -> void:
	if f.state == "dead":
		return
	f.awake = true
	f.hp -= dmg
	events.append({"what": "cut", "pos": f.pos, "who": f, "dmg": int(dmg), "el": by})
	if f.hp <= 0.0:
		f.tiles = []
		f.go("dead", 1)
		slain += 1
		_mark()
		events.append({"what": "die", "pos": f.pos, "who": f})


func _stun(f: One, n: int) -> void:
	if f.state == "dead":
		return
	f.tiles = []
	f.go("stun", n / 2 if f.size > 1 else n)


func _freeze(f: One, n: int) -> void:
	if f.state == "dead":
		return
	if f.wet > 0:
		n = int(n * 1.7)
		f.wet = 0
	f.burn = 0
	_stun(f, n)
	f.frozen = f.t
	events.append({"what": "freeze", "pos": f.pos, "who": f})


## What an element does to someone it's just touched.
func _touch(f: One, el: String, big: bool) -> void:
	if f.state == "dead":
		return
	f.awake = true
	match el:
		"fire":
			if f.root > 0:  # (the roots go up)
				f.root = 0
				_harm(f, 16.0 if big else 10.0, "fire")
			if f.wet > 0:
				f.wet = 0
			else:
				f.burn = 90 if big else 60
				f.burn_big = big
			f.cold = 0
		"ice":
			if f.wet > 0:
				_freeze(f, 24 if big else 18)
			f.cold = 90 if big else 50
		"lightning":
			_zap(f, 14.0 if big else 8.0, 2 if big else 1)
		"water":
			_soak(f, 1)
		"explosion":
			_blast(f.pos, 1, 12.0)
		"storm":
			storm = maxi(storm, 40)


func _soak(f: One, n: int) -> void:
	f.burn = 0
	f.wet = 120
	events.append({"what": "splash", "pos": f.pos, "who": f})
	_push(f, hero.pos, n)


func _push(f: One, off: Vector2i, n: int) -> void:
	if f.size > 1 or f.state == "dead":
		return
	var d := f.pos - off
	var dir := Vector2i(signi(d.x), 0) if absi(d.x) > absi(d.y) else Vector2i(0, signi(d.y))
	var was := f.pos
	for i in n:
		if dir != Vector2i.ZERO and fits(f, f.pos + dir):
			f.pos += dir
	if f.pos != was:
		f.from = was
		f.tiles = []
		f.go("shoved", 6)
		_mark()


func _blast(at: Vector2i, r: int, dmg: float) -> void:
	events.append({"what": "blast", "pos": at, "r": r})
	for f in _within(at, r):
		_harm(f, dmg, "explosion")
		if f.state != "dead":
			_push(f, at if f.pos != at else hero.pos, 1)
			_knock(f, dmg * 1.4)


func _knock(f: One, much: float) -> void:
	f.shove += much
	var boss: bool = f.def.get("boss", false)
	if f.shove >= (130.0 if boss else 40.0) and f.state != "stun":
		f.shove = 0.0
		_stun(f, 44 if boss else 14)
		events.append({"what": "break", "pos": f.pos, "dir": f.dir})


## Lightning: into f, then on to whoever's nearest. It runs through the wet.
func _zap(f: One, dmg: float, jumps: int, from = null) -> void:
	var done := [f]
	var at := f
	events.append({"what": "bolt", "pos": f.pos, "who": f, "from": from})
	_harm(f, dmg * (1.4 if f.wet > 0 else 1.0), "lightning")
	while true:
		var next: One = null
		var best := 99
		for o in foes:
			if o.state == "dead" or o in done:
				continue
			var g := _far(at.pos, o)
			var through: bool = o.wet > 0 and at.wet > 0 and g <= 5
			if (through or g <= 3 and jumps > 0) and g < best:
				next = o
				best = g
		if next == null:
			return
		if not (next.wet > 0 and at.wet > 0):
			jumps -= 1
		events.append({"what": "bolt", "pos": next.pos, "who": next, "from": at})
		_harm(next, dmg * (1.4 if next.wet > 0 else 0.8), "lightning")
		done.append(next)
		at = next


## Where a spell's best thrown: the one with most company, the nearest of those.
func _mark_for(r: int) -> One:
	var best: One = null
	var score := -999
	for f in fighting():
		var s := _within(f.pos, r).size() * 10 - _far(hero.pos, f)
		if s > score:
			score = s
			best = f
	return best


func _cast(el: String, big: bool) -> void:
	var r := 2 if big else 1
	var at := _mark_for(r)
	match el:
		"fire":
			events.append({"what": "ball", "pos": at.pos, "who": at, "el": el, "r": r})
			for f in _within(at.pos, r):
				_harm(f, 36.0 if big else 24.0, "fire")
				_touch(f, "fire", big)
		"ice":
			events.append({"what": "ball", "pos": at.pos, "who": at, "el": el, "r": r})
			for f in _within(at.pos, r):
				_harm(f, 14.0 if big else 8.0, "ice")
				_freeze(f, 50 if big else 32)
				f.cold = 100
		"lightning":
			_zap(at, 40.0 if big else 26.0, 5 if big else 3, hero)
		"water":
			events.append({"what": "wave", "pos": hero.pos, "r": 4})
			for f in _within(hero.pos, 4):
				_harm(f, 6.0, "water")
				_soak(f, 2)
			if _far(hero.pos, at) > 4:  # (all too far off: it goes to them)
				_harm(at, 6.0, "water")
				_soak(at, 2)
		"explosion":
			events.append({"what": "ball", "pos": at.pos, "who": at, "el": "fire", "r": 0})
			_blast(at.pos, 2, 48.0)
		"storm":
			storm = 130
			storm_big = true
		"wood":
			events.append({"what": "ball", "pos": at.pos, "who": at, "el": el, "r": r})
			for f in _within(at.pos, r):
				_harm(f, 6.0, "wood")
				f.root = 130 if big else 90
		"steel":  # (a fan of knives)
			var d := _look(hero, at)
			hero.dir = d
			for f in fighting():
				var v: Vector2i = f.pos + Vector2i.ONE * (f.size / 2) - hero.pos
				var ahead := v.x * d.x + v.y * d.y
				var side := absi(v.x * d.y - v.y * d.x)
				if ahead > 0 and ahead <= (7 if big else 5) and side <= ahead:
					events.append({"what": "ball", "pos": f.pos, "who": f, "el": "steel", "r": 0})
					_harm(f, 30.0 if big else 20.0, "steel")


## A roll leaves something where it started.
func _leave(p: Vector2i) -> void:
	var big: bool = dodge.big
	match dodge.el:
		"fire", "ice", "wood", "steel":
			var on := [p]
			if big:
				for q in DIRS:
					on.append(p + q)
			for q in on:
				if not level.wall(q) and q != hero.pos:
					lays[q] = {"el": dodge.el, "t": 90, "big": big}
		"lightning":
			for f in _within(p, 2 if big else 1):
				_zap(f, 15.0, 0, hero)
		"water":
			events.append({"what": "wave", "pos": p, "r": 1})
			lays[p] = {"el": "water", "t": 90, "big": big}
			for f in _within(p, 1):
				_soak(f, 1)
		"explosion":
			fuses.append({"at": p, "t": 7, "big": big})
		"storm":
			for f in _within(p, 3 if big else 2):
				_zap(f, 12.0, 0, hero)
	_wear("dodge")


func fighting() -> Array:
	return foes.filter(func(f): return f.awake and f.state != "dead")


# ── The grid ─────────────────────────────────────────────────────────────────

func _mark() -> void:
	full = {}
	for f in foes:
		if f.state != "dead":
			for q in f.body():
				full[q] = f
	full[hero.pos] = hero


func taken(p: Vector2i, but = null) -> bool:
	return full.has(p) and full[p] != but


func fits(a: One, p: Vector2i, through := false) -> bool:
	for y in a.size:
		for x in a.size:
			var q := p + Vector2i(x, y)
			if level.wall(q) or (not through and taken(q, a)):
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
			if not near.has(q) and not level.wall(q):
				near[q] = near[p] + 1
				line.append(q)


## The first step of the shortest way to somewhere that's good(tile).
## ZERO: already there, or no way.
func _toward(a: One, good: Callable, through := false) -> Vector2i:
	if good.call(a.pos):
		return Vector2i.ZERO
	var seen := {a.pos: Vector2i.ZERO}
	var line := [a.pos]
	while not line.is_empty() and seen.size() < 450:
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
				if (x < 0 or y < 0 or x >= size or y >= size) and not level.wall(p + Vector2i(x, y)):
					out.append(p + Vector2i(x, y))
		return out
	var across := Vector2i(absi(d.y), absi(d.x))
	var edge := p + Vector2i(maxi(0, d.x), maxi(0, d.y)) * (size - 1)
	for s in range(-int(b.side), size + int(b.side)):
		for r in range(1, int(b.reach) + 1):
			var q := edge + across * s + d * r
			if level.wall(q) or b.get("arrow", false) and _foe_on(q):  # (no shooting through a friend)
				break
			out.append(q)
			if b.get("bow", false) and _foe_on(q):
				break
	return out


func _foe_on(p: Vector2i) -> bool:
	return full.has(p) and full[p] != hero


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
	_mark()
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
			if a.blow.get("bow", false):
				a.tiles = lands(a.pos, a.size, a.dir, a.blow)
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
	events.append({"what": "swing", "pos": a.pos, "who": a, "tiles": a.tiles, "el": weapon.el if a == hero else ""})
	if a == hero:
		var landed := false
		for f in foes:
			if f.state != "dead" and _on(f, a.tiles):
				landed = true
				_hurt_foe(f, a.blow)
		if landed:
			_wear("weapon")
		return
	if hero.state == "dead" or not _on(hero, a.tiles):
		return
	if hero.state == "roll":
		events.append({"what": "miss", "pos": hero.pos})
		return
	var dmg: float = a.blow.dmg
	if hero.state == "block" and hero.dir == _look(hero, a):
		var eats: float = {"": 0.9, "wood": 0.55, "steel": 0.3}[shield.mat]
		stam -= dmg * eats
		guards += 1
		if shield.el == "storm":
			_zap(a, 14.0 if shield.big else 10.0, 1)
		elif shield.el != "":
			_touch(a, shield.el, shield.big)
			if shield.el == "ice":
				_freeze(a, 20 if shield.big else 14)
			elif shield.el == "lightning":
				_stun(a, 16)
		_wear("shield")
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


func _hurt_foe(f: One, w: Dictionary) -> void:
	var dmg: float = w.dmg
	var behind := f.dir == hero.dir
	f.awake = true
	if f.def.get("shield", false) and f.state in ["idle", "walk", "turn"] and f.dir == -hero.dir:
		if w.get("heavy", false):
			_stun(f, 22)
			events.append({"what": "break", "pos": f.pos, "dir": f.dir})
			dmg *= 0.6
		else:
			events.append({"what": "block", "pos": f.pos, "dir": f.dir})
			dmg = 0.0
	if behind and w.has("back"):
		dmg *= w.back
	if dmg > 0.0:
		_harm(f, dmg, "")
		if f.state != "dead":
			_knock(f, dmg * w.get("knock", 1.0))
	_struck(f)


## What's on the weapon, done to whoever it hit; only to them.
func _struck(f: One) -> void:
	var big: bool = weapon.big
	if weapon.el == "explosion":  # (planted; the third sets them off, or their end)
		f.primed += 1
		if f.primed >= (2 if big else 3) or f.state == "dead":
			f.primed = 0
			_blast(f.pos, 2 if big else 1, 26.0)
		return
	if f.state == "dead":
		return
	match weapon.el:
		"fire":
			_touch(f, "fire", big)
		"ice":
			f.cold = 90 if big else 50
			f.chill += 1
			if f.wet > 0 or f.chill >= (2 if big else 3):
				f.chill = 0
				_freeze(f, 24 if big else 18)
		"lightning":  # (stops what they were winding up)
			if f.state in ["wind", "turn"]:
				_stun(f, 16 if big else 10)
			_zap(f, 8.0 if big else 5.0, 0)
		"storm":  # (on to one other)
			_zap(f, 12.0 if big else 8.0, 2 if big else 1)
		"water":
			_soak(f, 0)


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
			_tumble(d * 2)
			return true
	var d2 := _safe_step(hero, at)
	if d2 == Vector2i.ZERO:
		return false
	stam -= cost
	rest_t = 8
	var two: Vector2i = hero.pos + d2 * 2
	var far: bool = fits(hero, two) and _coming(two).is_empty() and at != null and (at.size > 1 or dodge.el == "lightning")
	_tumble(d2 * (2 if far else 1))
	return true


func _tumble(d: Vector2i) -> void:
	var was := hero.pos
	guards -= 1
	_walk(hero, d, 7, "roll")
	hero.dir = d.sign()
	if dodge.el != "":
		_leave(was)


## What they'll do about a blow: what's been loaded, else the weapon's way.
func _way(w: Dictionary, by: One) -> String:
	var s: bool = shield.el != "" or shield.mat != ""
	var d: bool = dodge.el != ""
	if s and d:
		return "block" if guards <= 0 and not by.blow.get("heavy", false) else "roll"
	if s:
		return "block"
	if d:
		return "roll"
	return w.guard


func _hero() -> void:
	var w: Dictionary = WEAPONS[weapon.id]
	var about := fighting()
	if about.is_empty():
		_travel()
		return
	var blow := _coming(hero.pos)
	if not blow.is_empty():
		var by: One = blow[0]
		var left: int = blow[1]
		var can := _facing(hero.pos, 1, w, by.body())
		var way := _way(w, by)
		if can != Vector2i.ZERO and way == "trade" and w.wind < left and stam >= w.cost and not by.def.get("boss", false):
			_swing(hero, w, can)  # (it lands first)
			return
		if left > 9 and way != "step":
			if can != Vector2i.ZERO and w.wind + w.hit + w.rest < left and stam >= w.cost + 20.0:
				_swing(hero, w, can)
			return
		match way:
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
				if _roll(16.0 if w.has("back") else 22.0, by):
					return
				if stam >= 8.0:  # (no room to: the shield, then)
					hero.dir = _look(hero, by)
					hero.go("block", left + 2)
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
	var stop: Dictionary = stops[0]
	if hero.pos == stop.at:
		stops.pop_front()
		if stop.get("say", "") != "":
			events.append({"what": "say", "text": stop.say})
		match stop.what:
			"end":
				over = "win"
				hero.dir = Vector2i(0, -1)
				events.append({"what": "lit", "pos": level.to})
			"walk":
				if run and stop.get("pick", false):
					pending = {"kind": "pick", "of": offers()}
			"fork":
				if run:
					pending = {"kind": "pick", "of": offers(), "fork": stop.fork}
					return
				var all := (MATERIALS + ELEMENTS).duplicate()  # (a copy: the sum itself is shared)
				_shuffle(all)
				pending = {"kind": "card", "of": all.slice(0, 3), "fork": stop.fork}
			"flask":
				if stop.at in level.flasks:
					level.flasks.erase(stop.at)
					flasks = mini(FLASKS_MAX, flasks + 1)
					events.append({"what": "flask", "pos": hero.pos})
		return
	var go := _toward(hero, func(p: Vector2i) -> bool: return p == stop.at)
	if go == Vector2i.ZERO:
		go = _toward(hero, func(p: Vector2i) -> bool: return p == stop.at, true)
	if go != Vector2i.ZERO and fits(hero, hero.pos + go):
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
	if f.root > 0:
		f.wait = 2
		return
	_walk(f, go, f.def.walk)
