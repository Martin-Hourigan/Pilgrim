extends RefCounted
## SHADOW's rules (no drawing). Side on, in STEPS, everyone together, like
## Pack-hero: the world only moves while you're doing something. A swing is
## the puppet's arm turning through an arc a step at a time; the blade hits
## where the puppet's blade really is (RigArt.point), swept between steps.
## Positions are pixels: a unit's pos is the middle of its feet. Angles are
## degrees from straight ahead, minus is up. All numbers PLACEHOLDER.

const Map = preload("res://scripts/level_map.gd")
const RigArt = preload("res://scripts/rig_art.gd")
const T := 8  # px a map square
const G := 0.6  # px a step, added to falling speed each step
const FALL_MAX := 9.0
const SWEEP := 6  # checks between one step and the next, so a fast blade can't skip past
const AIM_MAX := 75.0  # how far up or down an attack can be aimed

const HERO := {
	"rig": "res://art/knight.rig.json", "hp": 200, "w": 8.0, "h": 20.0,
	"walk": 3.0, "air": 3.0, "jump": -7.2, "jump_st": 10,
	"stamina": 100, "back": 4, "guard_back": 2,
	"hurt": 3, "push": 5.0,
	"roll": {"steps": 7, "px": 5.0, "safe": 4, "st": 25},
	"flasks": 3, "heal": 0.6, "drink": 4,
	"guard_cut": 0.5, "guard_st": 15,  # a blocked blow: this much of it still gets through, and this stamina
}
## Weapons: reach = the tip's distance along the hand; arc = where the swing
## starts and ends around the aim. thrust: a stab along the aim, no arc.
## swings: a summoned weapon lasts this many.
const WEAPONS := {
	"sword": {"name": "SWORD", "part": "sword", "reach": 15.6, "dmg": 20, "st": 15, "wind": 3, "act": 3, "rec": 4, "arc": [-60.0, 50.0], "rest": 30.0},
	"greatsword": {"name": "GREATSWORD", "part": "greatsword", "reach": 25.0, "dmg": 36, "st": 25, "wind": 5, "act": 3, "rec": 6, "arc": [-80.0, 60.0], "rest": 40.0, "swings": 5},
	"spear": {"name": "SPEAR", "part": "spear", "reach": 24.5, "dmg": 24, "st": 15, "wind": 3, "act": 2, "rec": 4, "thrust": true, "rest": -10.0, "swings": 5},
}
## HEAVY (a card): the weapon's swing, harder, wider and slower, stepping in.
const HEAVY := {"dmg": 1.8, "st": 1.8, "wind": 3, "rec": 2, "arc": [-100.0, 70.0], "lunge": 2.0}

const FOES := {
	"soldier": {"rig": "res://art/soldier.rig.json", "hp": 60, "w": 8.0, "h": 20.0, "scale": 1.0, "walk": 1.5, "see": 150.0,
		"weapon": "sword", "dmg": 18, "wind": 6, "act": 3, "rec": 8, "near": 15.0, "rest": 30.0},
	"archer": {"rig": "res://art/archer.rig.json", "hp": 40, "w": 8.0, "h": 20.0, "scale": 1.0, "walk": 0.0, "see": 220.0,
		"weapon": "bow", "dmg": 15, "draw": 10, "rec": 14, "rest": 0.0},
	"boss": {"rig": "res://art/boss.rig.json", "hp": 520, "w": 14.0, "h": 34.0, "scale": 1.7, "walk": 1.6, "see": 400.0,
		"weapon": "greatsword", "dmg": 34, "near": 38.0, "rest": 40.0, "solid": true, "poise": true,
		"moves": {
			"sweep": {"arc": [-60.0, 50.0], "wind": 8, "act": 3, "rec": 10, "dmg": 1.0},
			"overhead": {"arc": [-120.0, 40.0], "wind": 10, "act": 3, "rec": 12, "dmg": 1.3},
			"low": {"arc": [20.0, 85.0], "wind": 7, "act": 3, "rec": 9, "dmg": 0.8},
		}},
}

const CARDS := {
	"heavy": {"name": "HEAVY", "aim": true},
	"greatsword": {"name": "GREATSWORD", "weapon": "greatsword"},
	"spear": {"name": "SPEAR", "weapon": "spear"},
	"shield": {"name": "SHIELD", "blocks": 5},
	"fire": {"name": "FIRE", "flame": "fire"},
	"poison": {"name": "POISON", "flame": "poison"},
	"bow": {"name": "BOW", "aim": true, "shot": "arrow"},
	"bolt": {"name": "BOLT", "aim": true, "shot": "bolt"},
}
const DECK := ["heavy", "heavy", "heavy", "greatsword", "spear", "shield", "fire", "poison", "bow", "bolt"]
const HAND_MAX := 5
const DEAL := 3
const CAST := 4  # steps to loose a shot or throw a flame
const COAT := 3  # hits a flame on the blade lasts
## Shots: px a step, falling a step, damage, burn/poison.
const SHOTS := {
	"arrow": {"speed": 9.0, "drop": 0.12, "dmg": 40},
	"bolt": {"speed": 7.0, "drop": 0.0, "dmg": 28},
	"fire": {"speed": 5.5, "drop": 0.3, "dmg": 18, "status": "burn"},
	"poison": {"speed": 5.5, "drop": 0.3, "dmg": 8, "status": "poison"},
	"foe arrow": {"speed": 6.0, "drop": 0.0, "dmg": 15},
}
## Lasting harm: damage every `every` steps, for `steps`.
const STATUS := {"burn": {"steps": 24, "every": 2, "dmg": 2}, "poison": {"steps": 60, "every": 3, "dmg": 2}}


class Unit extends RefCounted:
	var kind := ""
	var rig := ""
	var pos := Vector2.ZERO
	var was := Vector2.ZERO
	var vel := Vector2.ZERO
	var w := 8.0
	var h := 20.0
	var scale := 1.0
	var face := 1
	var was_face := 1
	var hp := 1.0
	var most := 1.0
	var st := 100.0
	var cur := {}  # what it's doing: {k, s (steps done), ...}; {} idle
	var air := false
	var hurt := 0
	var aware := false
	var home := Vector2.ZERO
	var walked := 0.0  # (for the legs)
	var moving := false
	var arm := 30.0  # the front arm's angle now, and a step ago
	var was_arm := 30.0
	var grip := 1.0  # 1 = held at guard (arm low, elbow bent, wrist tips the blade up); 0 = the arm out behind the blade
	var was_grip := 1.0
	var reach_off := 0.0  # (a thrust pushes the hand out)
	var drop := 0  # steps left falling through ledges
	var status := {}  # name -> steps left
	var hit_flash := 0
	var dead := false

	func alive() -> bool:
		return not dead

	func box() -> Rect2:
		return Rect2(pos.x - w / 2.0, pos.y - h, w, h)

	func mid() -> Vector2:
		return pos - Vector2(0, h * 0.55)


var luck := RandomNumberGenerator.new()
var grid: Array = []  # rows of chars
var cols := 0
var rows := 0
var hero: Unit
var foes: Array = []
var shots: Array = []  # {kind, pos, was, vel, hero (bool), dmg, status}
var step_n := 0
var hold := 0  # -1 / 0 / 1: walk held this step
var guard := false
var flasks := 3
var weapon := "sword"
var swings := 0  # left on a summoned weapon
var blocks := 0  # left on a shield
var flame := ""  # held in the off hand
var coat := ""  # on the blade
var coat_hits := 0
var deck: Array = []
var hand: Array = []
var used: Array = []
var rest_at := Vector2.ZERO
var torches: Array = []
var door_x := 0.0
var door_shut := false
var boss_slain := false
var events: Array = []  # for the view: {what, ...}
var dead_at := -1  # step the hero fell, or -1


func _init(seed_ := 0) -> void:
	luck.seed = seed_
	grid = []
	for r in Map.MAP:
		grid.append(String(r))
	rows = grid.size()
	cols = grid[0].length()
	for y in rows:
		for x in cols:
			var c: String = grid[y][x]
			var at := Vector2(x * T + T / 2.0, (y + 1) * T)
			match c:
				"C":
					rest_at = at
				"t":
					torches.append(Vector2(x * T + T / 2.0, y * T + T / 2.0))
				"D":
					door_x = x * T
	hero = Unit.new()
	hero.kind = "hero"
	hero.rig = HERO.rig
	hero.w = HERO.w
	hero.h = HERO.h
	hero.most = HERO.hp
	rest()


# ── The map ──────────────────────────────────────────────────────────────────

func cell(x: int, y: int) -> String:
	if y < 0 or y >= rows or x < 0 or x >= cols:
		return "#"
	if door_shut and x == int(door_x / T) - 1 and y >= 19 and y <= 24:
		return "#"
	return grid[y][x]


func solid_at(p: Vector2) -> bool:
	return cell(floori(p.x / T), floori(p.y / T)) == "#"


func ledge_at(x: int, y: int) -> bool:
	return cell(x, y) == "="


## Is there ground (rock or a ledge) just under p?
func ground_under(p: Vector2) -> bool:
	var x := floori(p.x / T)
	var y := floori((p.y + 0.5) / T)
	return cell(x, y) == "#" or ledge_at(x, y)


## Nothing solid between a and b.
func clear(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 4.0) + 1
	for i in n + 1:
		if solid_at(a.lerp(b, float(i) / n)):
			return false
	return true


# ── Starting over ────────────────────────────────────────────────────────────

## At the rest spot: healed, flasks back, the deck shuffled and dealt, every
## enemy back where it started (a slain boss stays slain).
func rest() -> void:
	hero.pos = rest_at
	hero.was = hero.pos
	hero.vel = Vector2.ZERO
	hero.hp = hero.most
	hero.st = HERO.stamina
	hero.cur = {}
	hero.dead = false
	hero.hurt = 0
	hero.status = {}
	hero.face = 1
	hero.arm = WEAPONS.sword.rest
	hero.was_arm = hero.arm
	guard = false
	flasks = HERO.flasks
	weapon = "sword"
	swings = 0
	blocks = 0
	flame = ""
	coat = ""
	shots.clear()
	door_shut = false
	dead_at = -1
	deck = DECK.duplicate()
	_shuffle(deck)
	hand.clear()
	used.clear()
	for i in DEAL:
		draw()
	foes.clear()
	for y in rows:
		for x in cols:
			var k: String = {"s": "soldier", "a": "archer", "K": "boss"}.get(grid[y][x], "")
			if k == "" or (k == "boss" and boss_slain):
				continue
			var f := Unit.new()
			var d: Dictionary = FOES[k]
			f.kind = k
			f.rig = d.rig
			f.w = d.w
			f.h = d.h
			f.scale = d.scale
			f.most = d.hp
			f.hp = f.most
			f.pos = Vector2(x * T + T / 2.0, (y + 1) * T)
			f.was = f.pos
			f.home = f.pos
			f.face = -1
			f.was_face = -1
			f.arm = d.rest
			f.was_arm = f.arm
			foes.append(f)
	events.append({"what": "rest"})


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := luck.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func draw() -> bool:
	if hand.size() >= HAND_MAX:
		return false
	if deck.is_empty():
		deck = used.duplicate()
		used.clear()
		_shuffle(deck)
	if deck.is_empty():
		return false
	hand.append(deck.pop_back())
	return true


func boss():
	for f in foes:
		if f.kind == "boss":
			return f
	return null


func near_rest() -> bool:
	return hero.alive() and absf(hero.pos.x - rest_at.x) < 14.0 and absf(hero.pos.y - rest_at.y) < 8.0 and not _foe_awake()


func _foe_awake() -> bool:
	for f in foes:
		if f.alive() and f.aware:
			return true
	return false


# ── What the hero does ───────────────────────────────────────────────────────

## Is anything going on that needs time to pass (so steps keep coming)?
func busy() -> bool:
	if not hero.alive():
		return false
	return not hero.cur.is_empty() or hero.air or hero.hurt > 0 or hold != 0


func idle() -> bool:
	return hero.alive() and hero.cur.is_empty() and hero.hurt == 0 and not hero.air


func weapon_spec() -> Dictionary:
	return WEAPONS[weapon]


## The shoulder, in the world (where aims are measured from).
func shoulder(u: Unit) -> Vector2:
	return u.pos + Vector2(-0.4 * u.face, -10.2 - 6.8) * u.scale


## The aim (degrees, minus up) toward a point, and whether it's behind.
func aim_to(u: Unit, at: Vector2) -> Array:
	var d := at - shoulder(u)
	var behind := d.x * u.face < -2.0
	var a := rad_to_deg(atan2(d.y, absf(d.x) + 0.001))
	return [clampf(a, -AIM_MAX, AIM_MAX), behind]


## ATTACK toward a point: the weapon's swing (or HEAVY's, or a thrust), the
## arc laid round the aim. A point behind turns him first (a step).
func attack(at: Vector2, heavy := false) -> bool:
	if not idle():
		return false
	var spec := weapon_spec()
	var cost := float(spec.st) * (HEAVY.st if heavy else 1.0)
	if hero.st <= 0.0:
		return false
	var am := aim_to(hero, at)
	var turn := 1 if am[1] else 0
	if am[1]:
		hero.face = -hero.face
	var a: float = am[0]
	var arc: Array = HEAVY.arc if heavy else spec.get("arc", [0.0, 0.0])
	hero.cur = {"k": "swing", "s": -turn, "aim": a, "from": a + float(arc[0]), "to": a + float(arc[1]),
		"wind": int(spec.wind) + (HEAVY.wind if heavy else 0), "act": int(spec.act), "rec": int(spec.rec) + (HEAVY.rec if heavy else 0),
		"dmg": float(spec.dmg) * (HEAVY.dmg if heavy else 1.0), "rest": float(spec.rest), "thrust": spec.get("thrust", false),
		"lunge": HEAVY.lunge if heavy else 0.0, "heavy": heavy, "hit": [], "st": cost}
	guard = false
	return true


## A shot (BOW, BOLT) or the held flame, thrown toward a point.
func loose(kind: String, at: Vector2) -> bool:
	if not idle():
		return false
	var am := aim_to(hero, at)
	if am[1]:
		hero.face = -hero.face
	hero.cur = {"k": "cast", "s": -1 if am[1] else 0, "n": CAST, "shot": kind, "aim": float(am[0]), "rest": weapon_spec().rest}
	guard = false
	return true


func jump() -> bool:
	if not hero.alive() or hero.air or hero.hurt > 0 or not (hero.cur.is_empty() or hero.cur.k == "walk"):
		return false
	if hero.st < HERO.jump_st:
		return false
	hero.st -= HERO.jump_st
	hero.vel.y = HERO.jump
	hero.air = true
	hero.cur = {}
	events.append({"what": "jump"})
	return true


## Falls through the ledge he's standing on.
func drop_down() -> bool:
	if not idle():
		return false
	var x := floori(hero.pos.x / T)
	var y := floori((hero.pos.y + 0.5) / T)
	if not ledge_at(x, y):
		return false
	hero.drop = 6
	hero.pos.y += 1.0
	hero.air = true
	return true


func roll(dir: int) -> bool:
	if not idle() or hero.st < HERO.roll.st:
		return false
	if dir != 0:
		hero.face = dir
	hero.st -= HERO.roll.st
	hero.cur = {"k": "roll", "s": 0, "n": HERO.roll.steps}
	guard = false
	events.append({"what": "roll"})
	return true


func drink() -> bool:
	if not idle() or flasks <= 0 or hero.hp >= hero.most:
		return false
	flasks -= 1
	hero.cur = {"k": "drink", "s": 0, "n": HERO.drink}
	guard = false
	return true


func wait() -> bool:
	if not idle():
		return false
	hero.cur = {"k": "wait", "s": 0, "n": 1}
	return true


func toggle_guard() -> void:
	if hero.alive():
		guard = not guard


## Puts the held flame on the blade.
func coat_blade() -> bool:
	if flame == "" or not idle():
		return false
	coat = flame
	coat_hits = COAT
	flame = ""
	hero.cur = {"k": "wait", "s": 0, "n": 2}
	events.append({"what": "coat", "kind": coat})
	return true


## Plays a card that needs no aim (a weapon, the shield, a flame). Aimed ones
## (HEAVY, BOW, BOLT) go through use_aimed once a point's picked.
func play(i: int) -> bool:
	if i < 0 or i >= hand.size() or not idle():
		return false
	var c: Dictionary = CARDS[hand[i]]
	if c.get("aim", false):
		return false
	if c.has("weapon"):
		weapon = c.weapon
		swings = int(WEAPONS[weapon].swings)
		hero.cur = {"k": "wait", "s": 0, "n": 2}
	elif c.has("blocks"):
		blocks = int(c.blocks)
		hero.cur = {"k": "wait", "s": 0, "n": 2}
	elif c.has("flame"):
		flame = c.flame
		hero.cur = {"k": "wait", "s": 0, "n": 3}
	events.append({"what": "card", "card": hand[i]})
	used.append(hand[i])
	hand.remove_at(i)
	return true


func use_aimed(i: int, at: Vector2) -> bool:
	if i < 0 or i >= hand.size():
		return false
	var c: Dictionary = CARDS[hand[i]]
	var ok := false
	if hand[i] == "heavy":
		ok = attack(at, true)
	elif c.has("shot"):
		ok = loose(c.shot, at)
	if ok:
		events.append({"what": "card", "card": hand[i]})
		used.append(hand[i])
		hand.remove_at(i)
	return ok


# ── A step ───────────────────────────────────────────────────────────────────

func step() -> void:
	if not hero.alive():
		return
	step_n += 1
	for u in [hero] + foes:
		u.was = u.pos
		u.was_face = u.face
		u.was_arm = u.arm
		u.was_grip = u.grip
		u.moving = false
		u.hit_flash = maxi(0, u.hit_flash - 1)
	for s in shots:
		s.was = s.pos
	# the hero
	if hero.cur.is_empty() and hero.hurt == 0 and hold != 0 and not hero.air:
		hero.face = hold
		_move_x(hero, hold * HERO.walk)
		hero.walked += HERO.walk
		hero.moving = true
	elif hero.air and hero.cur.is_empty() and hold != 0:
		hero.face = hold
		_move_x(hero, hold * HERO.air)
	_act(hero)
	# the enemies
	for f in foes:
		if f.alive():
			_think(f)
			_act(f)
	for u in [hero] + foes:
		if u.alive():
			_fall(u)
	_keep_apart()
	_blades()
	_fly()
	_lasting()
	_stamina()
	_door()
	if hero.hp <= 0.0 and hero.alive():
		hero.dead = true
		hero.cur = {}
		dead_at = step_n
		events.append({"what": "died"})


## Advances what a unit's doing by a step.
func _act(u: Unit) -> void:
	if u.hurt > 0:
		u.hurt -= 1
		return
	if u.cur.is_empty():
		var rest_a: float = (weapon_spec().rest if u == hero else float(FOES[u.kind].rest))
		u.arm = lerpf(u.arm, rest_a, 0.5)
		u.grip = lerpf(u.grip, 1.0, 0.5)
		return
	var c := u.cur
	c.s = int(c.s) + 1
	if int(c.s) <= 0:
		return  # (turning round)
	match String(c.k):
		"wait":
			if c.s >= c.n:
				u.cur = {}
		"drink":
			if c.s >= c.n:
				u.hp = minf(u.most, u.hp + u.most * HERO.heal)
				events.append({"what": "healed"})
				u.cur = {}
		"roll":
			_move_x(u, u.face * HERO.roll.px)
			if c.s >= c.n:
				u.cur = {}
		"swing":
			_swing_step(u, c)
		"cast":
			u.arm = lerpf(u.arm, float(c.aim), 0.6)
			u.grip = lerpf(u.grip, 0.0, 0.6)
			if c.s >= c.n:
				_shoot(u, String(c.shot), float(c.aim))
				u.cur = {"k": "wait", "s": 0, "n": 2}
		"draw":  # (an archer drawing)
			u.arm = float(c.aim)
			u.grip = 0.0
			if c.s >= c.n:
				_shoot(u, "foe arrow", float(c.aim))
				u.cur = {"k": "wait", "s": 0, "n": int(FOES[u.kind].rec)}
		"walk":
			u.cur = {}


## The arm through the swing: wind-up to the arc's start, through the arc
## (the blade live), back to rest.
func _swing_step(u: Unit, c: Dictionary) -> void:
	var s: int = c.s
	var wind: int = c.wind
	var act: int = c.act
	var rec: int = c.rec
	if s == 1 and u == hero:
		hero.st -= float(c.st)
		if swings > 0:
			swings -= 1
			c["last"] = swings == 0
	var e := func(x: float) -> float: return smoothstep(0.0, 1.0, x)
	if s <= wind:
		u.grip = 1.0 - e.call(float(s) / wind)
	elif s <= wind + act:
		u.grip = 0.0
	else:
		u.grip = e.call(float(s - wind - act) / rec)
	if c.thrust:
		u.arm = float(c.aim)
		if s <= wind:
			u.reach_off = lerpf(0.0, -4.0, float(s) / wind)
		elif s <= wind + act:
			u.reach_off = lerpf(-4.0, 7.0, float(s - wind) / act)
		else:
			u.reach_off = lerpf(7.0, 0.0, float(s - wind - act) / rec)
	elif s <= wind:
		u.arm = lerpf(float(c.rest), float(c.from), e.call(float(s) / wind))
	elif s <= wind + act:
		u.arm = lerpf(float(c.from), float(c.to), e.call(float(s - wind) / act))
		if float(c.get("lunge", 0.0)) > 0.0:
			_move_x(u, u.face * float(c.lunge))
	else:
		u.arm = lerpf(float(c.to), float(c.rest), e.call(float(s - wind - act) / rec))
	c["live"] = s > wind and s <= wind + act
	if s >= wind + act + rec:
		u.cur = {}
		u.reach_off = 0.0
		if u == hero and c.get("last", false):
			weapon = "sword"
			events.append({"what": "weapon gone"})


func _move_x(u: Unit, dx: float) -> void:
	if dx == 0.0:
		return
	var nx := u.pos.x + dx
	var side := nx + signf(dx) * u.w / 2.0
	for yy in [u.pos.y - 1.0, u.pos.y - u.h / 2.0, u.pos.y - u.h + 1.0]:
		if solid_at(Vector2(side, yy)):
			var edge := floorf(side / T) * T if dx > 0 else (floorf(side / T) + 1) * T
			nx = edge - signf(dx) * (u.w / 2.0 + 0.01)
			break
	u.pos.x = nx


## Gravity, landing on rock or ledges, bumping heads.
func _fall(u: Unit) -> void:
	u.drop = maxi(0, u.drop - 1)
	if not u.air and not ground_under(u.pos):
		u.air = true
	if not u.air:
		u.vel.y = 0.0
		return
	u.vel.y = minf(FALL_MAX, u.vel.y + G)
	var ny := u.pos.y + u.vel.y
	var xs := [u.pos.x - u.w / 2.0 + 0.5, u.pos.x, u.pos.x + u.w / 2.0 - 0.5]
	if u.vel.y > 0.0:
		for x in xs:
			var cx := floori(x / T)
			for cy in range(floori(u.pos.y / T), floori(ny / T) + 1):
				var top := cy * T
				var c: String = cell(cx, cy)
				if (c == "#" and top >= u.pos.y - 0.01) or (c == "=" and u.drop == 0 and top >= u.pos.y - 0.01):
					if ny >= top:
						ny = top
						u.vel.y = 0.0
						u.air = false
	else:
		for x in xs:
			if solid_at(Vector2(x, ny - u.h)):
				ny = (floori((ny - u.h) / T) + 1) * T + u.h
				u.vel.y = 0.0
	u.pos.y = ny
	if not u.air and u == hero:
		events.append({"what": "land"})


## Bodies don't pass through each other, except rolling through one that
## isn't solid.
func _keep_apart() -> void:
	if not hero.alive():
		return
	for f in foes:
		if not f.alive():
			continue
		var a := hero.box()
		var b: Rect2 = f.box()
		if not a.intersects(b):
			continue
		var rolling := String(hero.cur.get("k", "")) == "roll"
		if rolling and not FOES[f.kind].get("solid", false):
			continue
		var push := (a.size.x + b.size.x) / 2.0 - absf(hero.pos.x - f.pos.x)
		var dir := signf(hero.pos.x - f.pos.x)
		if dir == 0.0:
			dir = -float(f.face)
		_move_x(hero, dir * (push + 0.1))


# ── Blades ───────────────────────────────────────────────────────────────────

## How the puppet's drawn: joint turns, swaps and shown parts.
## The rig's options for drawing u (and finding its blade) with the blade at
## angle arm and the grip at g. The blade points along arm whatever the grip;
## the grip only moves the arm under it: at guard the upper arm hangs, the
## forearm comes forward and the wrist tips the blade up; swinging, the arm
## reaches out behind the blade but less far, so the wrist cocks at the ends.
func look(u: Unit, arm: float = INF, g: float = INF) -> Dictionary:
	var a := u.arm if arm == INF else arm
	var gr := u.grip if g == INF else g
	var rot := {}
	var torso := 0.0
	if u.cur.get("k", "") == "swing" and bool(u.cur.get("live", false)):
		torso = 8.0
	var up := lerpf(a * 0.7 + 15.0, 65.0, gr)  # upper arm, degrees (minus up)
	var fore := lerpf(a * 0.85 + 5.0, -10.0, gr)  # forearm
	if u == hero and guard and blocks <= 0 and u.cur.is_empty():
		up = 35.0
		fore = -35.0
		a = -85.0
	rot["torso"] = deg_to_rad(torso)
	rot["arm_f"] = deg_to_rad(up + 50.0 - torso)
	rot["fore_f"] = deg_to_rad(fore - up)
	rot["hand"] = deg_to_rad(a - fore)
	var o := {"rot": rot}
	var part := "sword"
	var reach := 15.6
	if u == hero:
		part = WEAPONS[weapon].part
		reach = float(WEAPONS[weapon].reach)
	else:
		var wk: String = FOES[u.kind].weapon
		part = WEAPONS[wk].part if WEAPONS.has(wk) else wk
		reach = float(WEAPONS[wk].reach) if WEAPONS.has(wk) else 2.0
	o["swap"] = {"sword": part, "greatsword": part, "bow": part}
	o["off"] = {"tip": Vector2(reach - 15.6, 0), "hand": Vector2(u.reach_off, 0)}
	if u == hero and blocks > 0:
		o["pose"] = {"off_item": {"vis": true}}
		rot["arm_b"] = deg_to_rad(-60.0 if guard else -30.0)
		rot["fore_b"] = deg_to_rad(10.0)
	return o


func root(u: Unit, at: Vector2 = Vector2.INF, face := 0) -> Transform2D:
	var p := u.pos if at == Vector2.INF else at
	var f := u.face if face == 0 else face
	return Transform2D(0.0, Vector2(f * u.scale, u.scale), 0.0, p)


## The blade (hand to tip) with the arm at angle a, the body at p.
func blade(u: Unit, a: float, p: Vector2, face: int, g: float = INF) -> Array:
	var o := look(u, a, g)
	var r := root(u, p, face)
	return [RigArt.point(u.rig, "hand", r, o), RigArt.point(u.rig, "tip", r, o)]


func _blades() -> void:
	for u in [hero] + foes:
		if not u.alive() or u.cur.get("k", "") != "swing" or not bool(u.cur.get("live", false)):
			continue
		var targets: Array = foes if u == hero else [hero]
		for v in targets:
			if not v.alive() or v in u.cur.hit:
				continue
			if _swept(u, v):
				u.cur.hit.append(v)
				_struck(u, v, float(u.cur.dmg))


## Does u's blade pass through v this step (swept from last step's pose)?
func _swept(u: Unit, v: Unit) -> bool:
	var box := v.box()
	for k in SWEEP + 1:
		var t := float(k) / SWEEP
		var b := blade(u, lerpf(u.was_arm, u.arm, t), u.was.lerp(u.pos, t), u.face, lerpf(u.was_grip, u.grip, t))
		for j in 5:
			if box.has_point((b[0] as Vector2).lerp(b[1], 0.2 + 0.2 * j)):
				return true
	return false


## A blow from u lands on v.
func _struck(u: Unit, v: Unit, dmg: float, status := "") -> void:
	if v == hero:
		_hurt_hero(u, dmg)
		return
	if u == hero and coat != "" and coat_hits > 0:
		status = coat
		coat_hits -= 1
		if coat_hits <= 0:
			coat = ""
	v.hp -= dmg
	v.hit_flash = 3
	v.aware = true
	events.append({"what": "hit", "at": v.mid(), "dmg": dmg, "foe": true})
	if status != "":
		v.status[status] = STATUS[status].steps
	if not FOES[v.kind].get("poise", false):
		v.hurt = 2
		v.cur = {}
	if u == hero and not bool(u.cur.get("heavy", false)) and u.cur.get("k", "") == "swing":
		if draw():
			events.append({"what": "drew"})
	if v.hp <= 0.0:
		v.dead = true
		v.cur = {}
		events.append({"what": "slain", "at": v.mid(), "kind": v.kind})
		if v.kind == "boss":
			boss_slain = true
			door_shut = false
			events.append({"what": "boss slain"})


func _hurt_hero(u, dmg: float) -> void:
	if String(hero.cur.get("k", "")) == "roll" and int(hero.cur.s) <= int(HERO.roll.safe):
		events.append({"what": "dodged"})
		return
	var ux: float = u.pos.x if u is Unit else float(u.x)
	var from_front: bool = signf(ux - hero.pos.x) == float(hero.face) or absf(ux - hero.pos.x) < 1.0
	if guard and from_front and hero.cur.is_empty():
		if blocks > 0:
			blocks -= 1
			events.append({"what": "blocked", "at": hero.mid()})
			return
		dmg *= HERO.guard_cut
		hero.st -= HERO.guard_st
		events.append({"what": "blocked", "at": hero.mid()})
	hero.hp -= dmg
	hero.hit_flash = 3
	hero.hurt = HERO.hurt
	hero.cur = {}
	var away := -1.0 if ux > hero.pos.x else 1.0
	_move_x(hero, away * HERO.push)
	events.append({"what": "hit", "at": hero.mid(), "dmg": dmg, "foe": false})


# ── Shots ────────────────────────────────────────────────────────────────────

func _shoot(u: Unit, kind: String, aim: float) -> void:
	var spec: Dictionary = SHOTS[kind]
	var dir := Vector2(cos(deg_to_rad(aim)) * u.face, sin(deg_to_rad(aim)))
	var from := shoulder(u) + dir * 8.0 * u.scale
	shots.append({"kind": kind, "pos": from, "was": from, "vel": dir * float(spec.speed), "hero": u == hero,
		"dmg": float(spec.dmg), "status": spec.get("status", "")})
	if u == hero and kind in ["fire", "poison"]:
		flame = ""
	events.append({"what": "shot", "kind": kind})


func _fly() -> void:
	for s in shots.duplicate():
		var spec: Dictionary = SHOTS[s.kind]
		s.vel.y += float(spec.drop)
		var gone := false
		for k in 4:
			s.pos += s.vel / 4.0
			if solid_at(s.pos) or s.pos.x < 0 or s.pos.x > cols * T:
				gone = true
				break
			var targets: Array = foes if s.hero else [hero]
			for v in targets:
				if v.alive() and v.box().has_point(s.pos):
					if s.hero:
						_struck(hero, v, s.dmg, s.status)
					else:
						_hurt_hero({"x": s.pos.x - s.vel.x}, s.dmg)
					gone = true
					break
			if gone:
				break
		if gone:
			shots.erase(s)
			events.append({"what": "splash", "at": s.pos, "kind": s.kind})


func _lasting() -> void:
	for u in [hero] + foes:
		if not u.alive():
			continue
		for k in u.status.keys():
			u.status[k] -= 1
			if u.status[k] % int(STATUS[k].every) == 0:
				u.hp -= float(STATUS[k].dmg)
				if u != hero and u.hp <= 0.0:
					u.dead = true
					events.append({"what": "slain", "at": u.mid(), "kind": u.kind})
					if u.kind == "boss":
						boss_slain = true
						door_shut = false
			if u.status[k] <= 0:
				u.status.erase(k)


func _stamina() -> void:
	var k := String(hero.cur.get("k", ""))
	if k in ["swing", "roll", "cast"]:
		return
	hero.st = minf(HERO.stamina, hero.st + (HERO.guard_back if guard else HERO.back))


func _door() -> void:
	if not boss_slain and not door_shut and hero.pos.x > door_x + 2 * T and hero.alive():
		door_shut = true
		var b = boss()
		if b:
			b.aware = true
		events.append({"what": "door"})


# ── Enemies ──────────────────────────────────────────────────────────────────

func _think(f: Unit) -> void:
	var d: Dictionary = FOES[f.kind]
	if not f.aware:
		var dist := f.mid().distance_to(hero.mid())
		if f.kind == "boss":
			f.aware = door_shut
		elif dist < float(d.see) and clear(f.mid() - Vector2(0, 4), hero.mid() - Vector2(0, 4)):
			f.aware = true
		if not f.aware:
			return
	if not f.cur.is_empty() or f.hurt > 0 or f.air or not hero.alive():
		return
	var dx := hero.pos.x - f.pos.x
	var dy := hero.pos.y - f.pos.y
	f.face = 1 if dx > 0 else -1
	match f.kind:
		"soldier":
			if absf(dx) <= float(d.near) + 4.0 and absf(dy) < 24.0:
				var a: float = clampf(aim_to(f, hero.mid())[0], -60.0, 60.0)
				_foe_swing(f, a, [-60.0, 50.0], int(d.wind), int(d.act), int(d.rec), float(d.dmg))
			elif absf(dx) > float(d.near):
				_walk(f, float(d.walk))
		"archer":
			if clear(shoulder(f), hero.mid()) and absf(dx) < float(d.see):
				f.cur = {"k": "draw", "s": 0, "n": int(d.draw), "aim": clampf(aim_to(f, hero.mid())[0], -80.0, 80.0)}
		"boss":
			if absf(dx) <= float(d.near) and absf(dy) < 40.0:
				var names: Array = d.moves.keys()
				if hero.air or dy < -16.0:
					names = ["overhead", "sweep"]
				var m: String = names[luck.randi() % names.size()]
				var mv: Dictionary = d.moves[m]
				_foe_swing(f, 0.0, mv.arc, int(mv.wind), int(mv.act), int(mv.rec), float(d.dmg) * float(mv.dmg), m)
			else:
				_walk(f, float(d.walk))


func _walk(f: Unit, px: float) -> void:
	var ahead := f.pos + Vector2(f.face * (f.w / 2.0 + px), 0)
	if not ground_under(ahead):
		return  # (won't walk off an edge)
	_move_x(f, f.face * px)
	f.walked += px
	f.moving = true


func _foe_swing(f: Unit, aim: float, arc: Array, wind: int, act: int, rec: int, dmg: float, name := "") -> void:
	f.cur = {"k": "swing", "s": 0, "aim": aim, "from": aim + float(arc[0]), "to": aim + float(arc[1]), "wind": wind, "act": act,
		"rec": rec, "dmg": dmg, "rest": float(FOES[f.kind].rest), "thrust": false, "lunge": 0.0, "heavy": false, "hit": [], "move": name}
