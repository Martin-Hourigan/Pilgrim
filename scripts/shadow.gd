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
const G := 1.2  # px a step, added to falling speed each step
const FALL_MAX := 9.0
const SWEEP := 6  # checks between one step and the next, so a fast blade can't skip past
const AIM_MAX := 75.0  # how far up or down an attack can be aimed

const HERO := {
	"rig": "res://art/skeleton.rig.json", "hp": 200, "w": 8.0, "h": 20.0,
	"walk": 3.0, "jump": -8.3, "jump_x": 4.0, "jump_st": 10,  # jump_x: the most sideways a jump can go, px a step
	"stamina": 100, "back": 4, "guard_back": 2,
	"hurt": 3, "push": 5.0,
	"dash": {"steps": 7, "px": [9.0, 8.0, 7.0, 5.0, 3.0, 2.0, 1.0], "safe": 4, "st": 25},
	"flasks": 3, "heal": 0.6, "drink": 4,
	"guard_cut": 0.5, "guard_st": 15,  # a blocked blow: this much of it still gets through, and this stamina
}
## Weapons: reach = the tip's distance along the hand. light: its ATTACKs in
## turn (one straight after another is the next); heavy: HEAVY's. swings: a
## summoned weapon lasts this many.
const WEAPONS := {
	"sword": {"name": "SWORD", "part": "sword", "reach": 15.6, "dmg": 20, "st": 15, "light": ["sword swipe", "sword stab"], "heavy": "sword chop"},
	"greatsword": {"name": "GREATSWORD", "part": "greatsword", "reach": 25.0, "dmg": 36, "st": 25, "light": ["greatsword chop", "greatsword stab"], "heavy": "greatsword charged", "swings": 5},
	"spear": {"name": "SPEAR", "part": "spear", "reach": 24.5, "dmg": 24, "st": 15, "light": ["spear stab"], "heavy": "spear lunge", "swings": 5},
	"bow": {"name": "BOW", "part": "bow", "reach": 2.0, "dmg": 0, "st": 10, "light": [], "heavy": "", "swings": 3, "shot": "arrow"},
}

## A POSE of the weapon arm: h = the hand, rig px from the shoulder (x ahead,
## y down); e = the blade's angle (degrees, minus up); y = how far it's
## turned round him (0 = out in the picture, 90 = toward us, 180 = behind
## him, minus = the far side); lean = the body, degrees forward. The arm
## reaches the hand by itself (an elbow), the blade's drawn shorter as it
## turns toward or away from us.
## How each weapon's held when not swinging.
const HOLDS := {
	"sword": {"h": Vector2(3.6, 5.2), "e": -58.0, "y": 30.0},  # at his side, angled up
	"greatsword": {"h": Vector2(2.2, 1.2), "e": -148.0, "y": -25.0},  # on the shoulder, back over it
	"spear": {"h": Vector2(1.2, 6.6), "e": -8.0},  # low, level
	"bow": {"h": Vector2(5.5, 3.5), "e": 0.0},
}
const GUARD_POSE := {"h": Vector2(4.2, 1.0), "e": -84.0}  # upright in front of him
const SHIELD_POSE := {"h": Vector2(0.4, 4.8), "e": -66.0, "y": -40.0}  # the sword drawn back behind the raised shield
const SHIELD_UP := Vector2(4.6, -0.2)  # the shield hand, from the back shoulder, held up

## MOVES: keys [steps, pose (null = the hold), part]: w = wind-up (drawn back
## quickly, slowing to a stop), s = the strike (the blade live, fast), r =
## the way back. lunge: px forward each strike step. dmg / st: times the
## weapon's. A move's aimed by turning its poses round the shoulder.
const MOVES := {
	"sword swipe": {"keys": [
		[4, {"h": Vector2(-2.6, 3.0), "e": 8.0, "y": 150.0, "lean": -8.0}, "w"],
		[1, {"h": Vector2(2.6, 2.0), "e": 4.0, "y": 75.0, "lean": 2.0}, "s"],
		[1, {"h": Vector2(6.8, 2.4), "e": 0.0, "y": 0.0, "lean": 8.0}, "s"],
		[1, {"h": Vector2(4.4, 3.4), "e": 4.0, "y": -70.0, "lean": 6.0}, "r"],
		[3, null, "r"]], "lunge": 1.5},
	"sword stab": {"keys": [
		[3, {"h": Vector2(-1.6, 4.2), "e": -4.0, "lean": -8.0}, "w"],
		[2, {"h": Vector2(7.6, 2.0), "e": -2.0, "lean": 10.0}, "s"],
		[3, null, "r"]], "lunge": 3.0},
	"sword chop": {"keys": [
		[6, {"h": Vector2(-0.6, -5.6), "e": -155.0, "lean": -10.0}, "w"],
		[1, {"h": Vector2(5.0, -3.0), "e": -45.0, "lean": 4.0}, "s"],
		[1, {"h": Vector2(6.2, 3.2), "e": 38.0, "lean": 12.0}, "s"],
		[4, null, "r"]], "lunge": 2.0, "dmg": 1.8, "st": 1.8},
	"greatsword chop": {"keys": [
		[4, {"h": Vector2(0.4, -5.2), "e": -165.0, "y": -5.0, "lean": -8.0}, "w"],
		[1, {"h": Vector2(5.4, -2.2), "e": -50.0, "lean": 4.0}, "s"],
		[1, {"h": Vector2(6.0, 3.6), "e": 50.0, "lean": 12.0}, "s"],
		[5, null, "r"]], "lunge": 1.5},
	"greatsword charged": {"keys": [
		[7, {"h": Vector2(-1.0, -6.0), "e": -176.0, "y": -5.0, "lean": -14.0}, "w"],
		[2, {"h": Vector2(-1.3, -6.1), "e": -180.0, "y": -5.0, "lean": -15.0}, "w"],
		[1, {"h": Vector2(5.6, -2.0), "e": -45.0, "lean": 6.0}, "s"],
		[1, {"h": Vector2(6.4, 4.0), "e": 60.0, "lean": 16.0}, "s"],
		[6, null, "r"]], "lunge": 3.0, "dmg": 1.8, "st": 1.8},
	"greatsword stab": {"keys": [
		[4, {"h": Vector2(-1.2, 6.0), "e": -6.0, "lean": -6.0}, "w"],
		[3, {"h": Vector2(7.6, 3.0), "e": -4.0, "lean": 12.0}, "s"],
		[5, null, "r"]], "lunge": 4.0},
	"greatsword low": {"keys": [
		[5, {"h": Vector2(-2.6, 6.0), "e": 20.0, "y": 150.0, "lean": -6.0}, "w"],
		[1, {"h": Vector2(3.0, 6.0), "e": 25.0, "y": 75.0}, "s"],
		[1, {"h": Vector2(6.6, 6.0), "e": 22.0, "y": 0.0, "lean": 6.0}, "s"],
		[1, {"h": Vector2(4.0, 6.4), "e": 25.0, "y": -70.0}, "r"],
		[5, null, "r"]], "lunge": 1.0},
	"spear stab": {"keys": [
		[3, {"h": Vector2(-2.0, 6.0), "e": -6.0, "lean": -6.0}, "w"],
		[2, {"h": Vector2(7.6, 4.0), "e": -6.0, "lean": 10.0}, "s"],
		[3, null, "r"]], "lunge": 2.0},
	"spear lunge": {"keys": [
		[5, {"h": Vector2(-2.6, 6.4), "e": -6.0, "lean": -10.0}, "w"],
		[3, {"h": Vector2(7.6, 4.0), "e": -6.0, "lean": 14.0}, "s"],
		[4, null, "r"]], "lunge": 5.0, "dmg": 1.8, "st": 1.8},
}

const FOES := {
	"soldier": {"rig": "res://art/soldier.rig.json", "hp": 60, "w": 8.0, "h": 20.0, "scale": 1.0, "walk": 1.5, "see": 150.0,
		"weapon": "sword", "dmg": 18, "near": 15.0, "slow": 2, "moves": {"swipe": {"move": "sword swipe"}, "stab": {"move": "sword stab"}}},
	"archer": {"rig": "res://art/archer.rig.json", "hp": 40, "w": 8.0, "h": 20.0, "scale": 1.0, "walk": 0.0, "see": 220.0,
		"weapon": "bow", "dmg": 15, "draw": 10, "rec": 14},
	"boss": {"rig": "res://art/boss.rig.json", "hp": 520, "w": 14.0, "h": 34.0, "scale": 1.7, "walk": 1.6, "see": 400.0,
		"weapon": "greatsword", "dmg": 34, "near": 38.0, "solid": true, "poise": true,
		## slow: steps more wind-up than the hero's; dmg: times the knight's
		"moves": {
			"chop": {"move": "greatsword chop", "slow": 4, "dmg": 1.0},
			"charged": {"move": "greatsword charged", "slow": 1, "dmg": 1.3 / 1.8},
			"stab": {"move": "greatsword stab", "slow": 3, "dmg": 1.0},
			"low": {"move": "greatsword low", "slow": 2, "dmg": 0.8},
		}},
}

const CARDS := {
	"heavy": {"name": "HEAVY", "aim": true, "text": "Your weapon's heavy attack, aimed where you tap."},
	"greatsword": {"name": "GREATSWORD", "weapon": "greatsword", "text": "A greatsword in your hand for 5 swings, then back to your sword."},
	"spear": {"name": "SPEAR", "weapon": "spear", "text": "A spear in your hand for 5 swings, then back to your sword."},
	"shield": {"name": "SHIELD", "blocks": 5, "text": "A shield on your arm. Guard to block 5 blows."},
	"fire": {"name": "FIRE", "flame": "fire", "text": "Fire in your off hand. Throw it, or put it on your blade for 3 hits. Burns."},
	"poison": {"name": "POISON", "flame": "poison", "text": "Poison in your off hand. Throw it, or put it on your blade for 3 hits. Poisons."},
	"bow": {"name": "BOW", "weapon": "bow", "text": "A bow in your hand with 3 arrows. Attack shoots them where you tap, then back to your sword."},
	"bolt": {"name": "BOLT", "aim": true, "shot": "bolt", "text": "Loose a bolt where you tap."},
}
const DECK := ["heavy", "heavy", "heavy", "greatsword", "spear", "shield", "fire", "poison", "bow", "bolt"]
const HAND_MAX := 5
const DEAL := 3
const CAST := 4  # steps to loose a shot or throw a flame
const BOW_DRAW := 14  # steps to draw the bow right back (held longer it stays drawn)
const BOW_LEAST := 0.25  # an arrow loosed at once does this much of its damage; fully drawn, all of it
const BOW_SLOWEST := 0.5  # and flies this fast (of the arrow's speed); fully drawn, full speed
const DUCK_H := 14.0  # his height ducked (standing: HERO.h)
const DUCK_DROP := 6.0  # px his hip comes down ducked
const COAT := 3  # hits a flame on the blade lasts
## Shots: px a step, falling a step, damage, burn/poison.
const SHOTS := {
	"arrow": {"speed": 18.0, "drop": 0.12, "dmg": 40},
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
	var pace := 0.0  # px it walked this step
	var strides := 0  # steps walked (a quick stride swaps legs every step)
	var land := 0  # steps left crouched from landing
	var jolt := 0  # steps left of the shield knocked back by a blocked blow
	var pose := {}  # the weapon arm now (see HOLDS), and a step ago
	var was_pose := {}
	var gear := ""  # its weapon, when not the usual (the animations demo)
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
var duck := false  # ducked down: lower, so high blows and arrows pass over
var guard := false
var flasks := 3
var weapon := "sword"
var swings := 0  # left on a summoned weapon
var combo := -1  # the light move just done (the next ATTACK straight after is the one after it)
var combo_at := -9  # the step it ended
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


## The stair surface's y at x, in cell (cx, cy) (INF: no stair there). / rises to the right, \ to the left.
func stair_y(cx: int, cy: int, x: float) -> float:
	var c := cell(cx, cy)
	var f := clampf(x / T - cx, 0.0, 1.0)
	if c == "/":
		return (cy + 1) * T - f * T
	if c == "\\":
		return cy * T + f * T
	return INF


## The stair surface nearest p's feet, within reach px up or down (INF: none).
func stair_under(p: Vector2, reach: float) -> float:
	var cx := floori(p.x / T)
	var best := INF
	for cy in range(floori((p.y - reach) / T), floori((p.y + reach) / T) + 1):
		var y := stair_y(cx, cy, p.x)
		if y != INF and absf(y - p.y) <= reach and (best == INF or absf(y - p.y) < absf(best - p.y)):
			best = y
	return best


func ledge_at(x: int, y: int) -> bool:
	return cell(x, y) == "="


## Is there ground (rock or a ledge) just under p?
func ground_under(p: Vector2) -> bool:
	var x := floori(p.x / T)
	var y := floori((p.y + 0.5) / T)
	return cell(x, y) == "#" or ledge_at(x, y) or stair_under(p, 0.6) != INF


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
	hero.pose = HOLDS.sword.duplicate()
	hero.was_pose = hero.pose
	combo = -1
	guard = false
	set_duck(false)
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
			f.pose = hold_of(f)
			f.was_pose = f.pose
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
	return u.pos + Vector2(-0.4 * u.face, -10.2 - 6.8 + (DUCK_DROP if u == hero and duck else 0.0)) * u.scale


## The aim (degrees, minus up) toward a point, and whether it's behind.
func aim_to(u: Unit, at: Vector2) -> Array:
	var d := at - shoulder(u)
	var behind := d.x * u.face < -2.0
	var a := rad_to_deg(atan2(d.y, absf(d.x) + 0.001))
	return [clampf(a, -AIM_MAX, AIM_MAX), behind]


## ATTACK toward a point: the weapon's light move (the next one if straight
## after another), or HEAVY's, aimed. A point behind turns him first (a step).
func attack(at: Vector2, heavy := false) -> bool:
	if not idle():
		return false
	var spec := weapon_spec()
	if hero.st <= 0.0:
		return false
	if spec.has("shot"):
		# a bow: ATTACK draws and shoots (HEAVY has nothing with it)
		if heavy:
			return false
		var ab := aim_to(hero, at)
		if ab[1]:
			hero.face = -hero.face
		hero.cur = {"k": "draw", "s": -1 if ab[1] else 0, "n": BOW_DRAW, "aim": clampf(float(ab[0]), -80.0, 80.0), "shot": spec.shot, "held": true}
		hero.st -= float(spec.st)
		guard = false
		return true
	var am := aim_to(hero, at)
	var turn := 1 if am[1] else 0
	if am[1]:
		hero.face = -hero.face
	var m := ""
	if heavy:
		m = spec.heavy
	else:
		var lights: Array = spec.light
		var i := 0
		if combo >= 0 and step_n - combo_at <= 1 and turn == 0:
			i = (combo + 1) % lights.size()
		m = lights[i]
		combo = i
	start_move(hero, m, float(am[0]) if turn == 0 else float(am[0]), float(spec.dmg), heavy)
	hero.cur.s = -turn
	hero.cur["st"] = float(spec.st) * float(MOVES[m].get("st", 1.0))
	guard = false
	return true


## Starts move m on u, aimed at a (degrees), base damage dmg; slow = more
## wind-up steps.
func start_move(u: Unit, m: String, a: float, dmg: float, heavy := false, slow := 0) -> void:
	var mv: Dictionary = MOVES[m]
	var keys: Array = []
	var wind := 0
	var last_w := -1
	for i in mv["keys"].size():
		var k: Array = mv["keys"][i]
		keys.append([int(k[0]), k[1], k[2]])
		if k[2] == "w":
			last_w = i
	if last_w >= 0:
		keys[last_w][0] = int(keys[last_w][0]) + slow
	for k in keys:
		if k[2] == "w":
			wind += int(k[0])
	u.cur = {"k": "swing", "s": 0, "m": m, "keys": keys, "aim": a, "wind": wind, "from": u.pose.duplicate(),
		"dmg": dmg * float(mv.get("dmg", 1.0)), "lunge": float(mv.get("lunge", 0.0)), "heavy": heavy, "hit": [], "st": 0.0}


## A shot (BOW, BOLT) or the held flame, thrown toward a point.
func loose(kind: String, at: Vector2) -> bool:
	if not idle():
		return false
	var am := aim_to(hero, at)
	if am[1]:
		hero.face = -hero.face
	hero.cur = {"k": "cast", "s": -1 if am[1] else 0, "n": CAST, "shot": kind, "aim": float(am[0])}
	guard = false
	return true


## Jumps toward at (straight up without one): the angle's set now, and
## there's no steering once he's off the ground. At a point below him while
## he's on a ledge, he drops through it instead (drifting that way).
func jump(at := Vector2.INF) -> bool:
	if not hero.alive() or hero.air or hero.hurt > 0 or not (hero.cur.is_empty() or hero.cur.k == "walk"):
		return false
	var vx := jump_x(at)
	if at != Vector2.INF and at.y > hero.pos.y + T and on_ledge():
		if not drop_down():
			return false
		hero.vel.x = clampf(vx, -HERO.walk, HERO.walk)
		return true
	if hero.st < HERO.jump_st:
		return false
	set_duck(false)
	hero.st -= HERO.jump_st
	hero.vel = Vector2(vx, HERO.jump)
	if vx != 0.0:
		hero.face = int(signf(vx))
	hero.air = true
	hero.cur = {}
	events.append({"what": "jump"})
	return true


## Sideways px a step for a jump aimed at `at` (to land about there).
func jump_x(at: Vector2) -> float:
	if at == Vector2.INF:
		return 0.0
	var air := 2.0 * absf(HERO.jump) / G  # steps to come back down to the same height
	return clampf((at.x - hero.pos.x) / air, -HERO.jump_x, HERO.jump_x)


func on_ledge() -> bool:
	return ledge_at(floori(hero.pos.x / T), floori((hero.pos.y + 0.5) / T))


## Where a jump aimed at `at` would go: points, a step apart, till it lands.
func jump_path(at: Vector2) -> Array:
	var g := Unit.new()
	g.pos = hero.pos
	g.w = hero.w
	g.h = hero.h
	g.vel = Vector2(jump_x(at), HERO.jump)
	g.air = true
	if at.y > hero.pos.y + T and on_ledge():
		g.vel = Vector2(clampf(g.vel.x, -HERO.walk, HERO.walk), 0.0)
		g.drop = 6
		g.pos.y += 1.0
	var pts := [g.pos]
	for i in 60:
		_move_x(g, g.vel.x)
		_fall(g)
		pts.append(g.pos)
		if not g.air:
			break
	return pts


## Where walking to x would take him: along the ground, up and down stairs,
## off an edge and down (until he's there or something stops him).
func walk_path(x: float) -> Array:
	var g := Unit.new()
	g.pos = hero.pos
	g.w = hero.w
	g.h = hero.h
	g.air = hero.air
	var pts := [g.pos]
	for i in 300:
		var dx := clampf(x - g.pos.x, -HERO.walk, HERO.walk)
		if absf(dx) < 0.01 and not g.air:
			break
		var was := g.pos
		if not g.air:
			_move_x(g, dx)
		_fall(g)
		if g.pos.distance_to(pts[-1]) >= 2.0 or i % 4 == 0:
			pts.append(g.pos)
		if g.pos.distance_to(was) < 0.01:
			break  # (a wall)
	if pts[-1] != g.pos:
		pts.append(g.pos)
	return pts


## The tip's path, if he attacked toward at now (heavy: HEAVY's).
func attack_path(at: Vector2, heavy := false) -> Array:
	var keep := [hero.cur, hero.face, combo, combo_at, guard, hero.st, events.size()]
	var pts: Array = []
	if attack(at, heavy):
		pts = strike_path(hero)
	hero.cur = keep[0]
	hero.face = keep[1]
	combo = keep[2]
	combo_at = keep[3]
	guard = keep[4]
	hero.st = keep[5]
	events.resize(keep[6])
	return pts


## Lets the drawn bow go: the arrow flies on the next step, as strong as it was drawn.
func let_go() -> bool:
	if hero.cur.get("k", "") != "draw" or not hero.cur.get("held", false):
		return false
	hero.cur["held"] = false
	hero.cur["let"] = maxi(0, int(hero.cur.s))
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


## A low slide along the ground, facing kept (away from the foe = a backdash).
func dash(dir: int) -> bool:
	if not idle() or hero.st < HERO.dash.st:
		return false
	hero.st -= HERO.dash.st
	set_duck(false)
	hero.cur = {"k": "dash", "s": 0, "n": HERO.dash.steps, "dir": dir if dir != 0 else -hero.face}
	guard = false
	events.append({"what": "dash"})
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


## Ducks down, or stands up (no steps, like GUARD). Walking, jumping or dashing stands him up.
func toggle_duck() -> void:
	if hero.alive() and not hero.air:
		set_duck(not duck)


func set_duck(on: bool) -> void:
	duck = on
	hero.h = DUCK_H if on else float(HERO.h)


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
		u.was_pose = u.pose
		u.moving = false
		u.land = maxi(0, u.land - 1)
		u.jolt = maxi(0, u.jolt - 1)
		u.hit_flash = maxi(0, u.hit_flash - 1)
	for s in shots:
		s.was = s.pos
	# the hero
	if hero.cur.is_empty() and hero.hurt == 0 and hold != 0 and not hero.air:
		if duck:
			set_duck(false)
		hero.face = hold
		_move_x(hero, hold * HERO.walk)
		hero.walked += HERO.walk
		hero.pace = HERO.walk
		hero.strides += 1
		hero.moving = true
	elif hero.air:
		_move_x(hero, hero.vel.x)  # (set when he jumped)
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
		var want: Dictionary = hold_of(u)
		if u == hero and guard:
			want = SHIELD_POSE if blocks > 0 else GUARD_POSE
		u.pose = lerp_pose(u.pose, want, 0.5)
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
		"dash":
			var px: Array = HERO.dash.px
			c["trail"] = (c.get("trail", []) as Array) + [u.pos]
			_move_x(u, int(c.dir) * float(px[clampi(int(c.s) - 1, 0, px.size() - 1)]))
			if c.s >= c.n:
				u.cur = {}
		"swing":
			_swing_step(u, c)
		"cast":
			u.pose = lerp_pose(u.pose, aimed_pose(float(c.aim), 6.6), 0.6)
			if c.s >= c.n:
				_shoot(u, String(c.shot), float(c.aim))
				u.cur = {"k": "wait", "s": 0, "n": 2}
		"draw":  # (an archer drawing, or him with a bow: drawn as long as it's held)
			u.pose = aimed_pose(float(c.aim), 7.4)
			if c.get("held", false):
				if c.s > c.n:
					c.s = c.n  # (fully drawn: held there)
			elif c.s >= c.n or c.has("let"):
				var f := clampf(float(c.get("let", c.s)) / float(c.n), 0.0, 1.0)
				if u == hero:
					_shoot(u, String(c.get("shot", "foe arrow")), float(c.aim), lerpf(BOW_LEAST, 1.0, f), lerpf(BOW_SLOWEST, 1.0, f))
				else:
					_shoot(u, String(c.get("shot", "foe arrow")), float(c.aim))
				if u == hero:
					u.cur = {"k": "wait", "s": 0, "n": 2}
					swings -= 1
					if swings <= 0:
						weapon = "sword"
						combo = -1
						events.append({"what": "weapon gone"})
				else:
					u.cur = {"k": "wait", "s": 0, "n": int(FOES[u.kind].rec)}
		"walk":
			u.cur = {}


## A step of a move: the pose from its keys, the blade live while striking,
## stepping forward as it strikes.
func _swing_step(u: Unit, c: Dictionary) -> void:
	var s: int = c.s
	if s == 1 and u == hero:
		hero.st -= float(c.st)
		if swings > 0:
			swings -= 1
			c["last"] = swings == 0
	var at := move_at(u, c, float(s))
	u.pose = at[0]
	c["live"] = at[1] == "s"
	if at[1] == "s" and float(c.lunge) > 0.0:
		_move_x(u, u.face * float(c.lunge))
	if s >= int(at[2]):
		u.cur = {}
		if u == hero and not bool(c.heavy):
			combo_at = step_n
		if u == hero and c.get("last", false):
			weapon = "sword"
			combo = -1
			events.append({"what": "weapon gone"})


## The pose s steps into move c (a fraction between steps), which part it's
## in, and the move's length: [pose, part, steps].
func move_at(u: Unit, c: Dictionary, s: float) -> Array:
	var prev: Dictionary = c["from"]
	var t0 := 0
	var total := 0
	for k in c["keys"]:
		total += int(k[0])
	for k in c["keys"]:
		var n := int(k[0])
		var to: Dictionary = hold_of(u) if k[1] == null else turned(k[1], float(c.aim))
		if s <= t0 + n or t0 + n >= total:
			var x := clampf((s - t0) / float(n), 0.0, 1.0)
			match String(k[2]):
				"w": x = 1.0 - (1.0 - x) * (1.0 - x)
				"r": x = smoothstep(0.0, 1.0, x)
			var part: String = k[2]
			if s <= t0:
				part = "w"
			return [lerp_pose(prev, to, x), part, total]
		prev = to
		t0 += n
	return [prev, "r", total]


## A pose turned round the shoulder by the aim (degrees).
func turned(p: Dictionary, a: float) -> Dictionary:
	var o := p.duplicate()
	o["h"] = (p.h as Vector2).rotated(deg_to_rad(a))
	o["e"] = float(p.e) + a
	return o


func aimed_pose(a: float, reach: float) -> Dictionary:
	return {"h": Vector2(reach, 0).rotated(deg_to_rad(a)), "e": a}


## How u holds its weapon when it isn't swinging.
func hold_of(u: Unit) -> Dictionary:
	return HOLDS.get(gear_of(u), HOLDS.sword)


func gear_of(u: Unit) -> String:
	if u.gear != "":
		return u.gear
	if u == hero:
		return weapon
	return String(FOES[u.kind].weapon) if FOES.has(u.kind) else "sword"


static func dash_reach() -> float:
	var n := 0.0
	for v in HERO.dash.px:
		n += float(v)
	return n


static func lerp_pose(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	if a.is_empty():
		return b.duplicate()
	return {"h": (a.get("h", Vector2.ZERO) as Vector2).lerp(b.get("h", Vector2.ZERO), t), "e": lerpf(float(a.get("e", 0.0)), float(b.get("e", 0.0)), t),
		"y": lerpf(float(a.get("y", 0.0)), float(b.get("y", 0.0)), t), "lean": lerpf(float(a.get("lean", 0.0)), float(b.get("lean", 0.0)), t)}


func _move_x(u: Unit, dx: float) -> void:
	if dx == 0.0:
		return
	var nx := u.pos.x + dx
	var side := nx + signf(dx) * u.w / 2.0
	var probes := [u.pos.y - 1.0, u.pos.y - u.h / 2.0, u.pos.y - u.h + 1.0]
	if not u.air and stair_under(u.pos, 1.0) != INF:
		probes.pop_front()  # (on stairs his feet rise to the floor at the top)
	for yy in probes:
		if solid_at(Vector2(side, yy)):
			var edge := floorf(side / T) * T if dx > 0 else (floorf(side / T) + 1) * T
			nx = edge - signf(dx) * (u.w / 2.0 + 0.01)
			break
	u.pos.x = nx
	if not u.air:
		# on stairs: up or down them with the step
		var sy := stair_under(u.pos, absf(dx) + 1.5)
		if sy != INF:
			u.pos.y = sy
		elif solid_at(u.pos - Vector2(0, 0.5)):
			# off the top of the stairs: up onto the floor there
			var top := floorf((u.pos.y - 0.5) / T) * T
			if u.pos.y - top <= absf(dx) + 1.5:
				u.pos.y = top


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
		if u.air:
			# landing on stairs
			var sy := stair_under(Vector2(u.pos.x, ny), ny - u.pos.y + 1.0)
			if sy != INF and sy >= u.pos.y - 0.01 and sy <= ny + 0.01:
				ny = sy
				u.vel.y = 0.0
				u.air = false
	else:
		for x in xs:
			if solid_at(Vector2(x, ny - u.h)):
				ny = (floori((ny - u.h) / T) + 1) * T + u.h
				u.vel.y = 0.0
	u.pos.y = ny
	if not u.air:
		u.land = 2
		u.vel.x = 0.0
	if not u.air and u == hero:
		events.append({"what": "land"})


## Bodies don't pass through each other, except dashing through one that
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
		var dashing := String(hero.cur.get("k", "")) == "dash"
		if dashing and not FOES[f.kind].get("solid", false):
			continue
		var push := (a.size.x + b.size.x) / 2.0 - absf(hero.pos.x - f.pos.x)
		var dir := signf(hero.pos.x - f.pos.x)
		if dir == 0.0:
			dir = -float(f.face)
		_move_x(hero, dir * (push + 0.1))


# ── Blades ───────────────────────────────────────────────────────────────────

const UPPER := 4.0  # the arm's bones, rig px
const FORE := 3.8


## The rig's options for drawing u (and finding its blade) in pose p: the arm
## bent to reach the hand, the blade at its angle, shortened as it turns.
func look(u: Unit, p: Dictionary = {}) -> Dictionary:
	var pz: Dictionary = u.pose if p.is_empty() else p
	if pz.is_empty():
		pz = hold_of(u)
	var lean := float(pz.get("lean", 0.0))
	var rot := {}
	rot["torso"] = deg_to_rad(lean)
	var hand: Vector2 = pz.get("h", Vector2(4, 4))
	var arm := _reach(hand, true)
	rot["arm_f"] = arm[0] + deg_to_rad(50.0)
	rot["fore_f"] = arm[1] - arm[0]
	# the blade: e (in the picture) turned y round him
	var e := deg_to_rad(float(pz.get("e", 0.0)))
	var yaw := deg_to_rad(float(pz.get("y", 0.0)))
	var v := Vector2(cos(e) * cos(yaw), sin(e))
	var len := maxf(0.12, v.length())
	rot["hand"] = v.angle() - deg_to_rad(lean) - arm[1]
	var o := {"rot": rot, "scale": {"hand": Vector2(len, 1.0)}}
	if sin(yaw) < -0.1:
		o["z"] = {"weapon": 2}  # turned away: behind him
	var g := gear_of(u)
	var part: String = WEAPONS[g].part if WEAPONS.has(g) else g
	var reach := float(WEAPONS[g].reach) if WEAPONS.has(g) else 2.0
	if part == "bow" and u.cur.get("k", "") == "draw":
		# drawn: the string's drawn to the hand (by the view), the limbs bent further
		part = "bow_drawn"
		o["scale"]["weapon"] = Vector2(1.0 + 0.6 * draw_k(u), 1.0 - 0.08 * draw_k(u))
	o["swap"] = {"sword": part, "greatsword": part, "bow": part}
	o["off"] = {"tip": Vector2(reach - 15.6, 0)}
	if u == hero and blocks > 0:
		# the shield: low at his side, or raised in front of him, knocked
		# back a moment by a blow
		o["pose"] = {"off_item": {"vis": true}}
		var k := smoothstep(0.0, 1.0, float(pz.get("cover", 0.0)))
		var to := SHIELD_UP - (Vector2(1.4, -0.4) if u.jolt > 0 else Vector2.ZERO)
		var b := _reach(to, true)
		var up := b[0] as float
		var fore := lerpf(deg_to_rad(-10.0), b[1] - b[0], k)
		up = lerpf(deg_to_rad(40.0), up, k)
		var face := lerpf(deg_to_rad(-40.0), deg_to_rad(-14.0 if u.jolt > 0 else 4.0), k)
		rot["arm_b"] = up - deg_to_rad(70.0)
		rot["fore_b"] = fore + deg_to_rad(20.0)
		rot["off_item"] = face - up - fore + deg_to_rad(70.0)
		rot["torso"] = float(rot["torso"]) + deg_to_rad(6.0) * k
		o["scale"]["off_item"] = Vector2(1.0 + 0.7 * k, 1.0)  # turned to face the blow, so wider
		if k > 0.5:
			var zs: Dictionary = o.get("z", {})
			zs.merge({"arm_b": 6, "fore_b": 6, "off_item": 6})
			o["z"] = zs
	elif u.cur.get("k", "") == "draw":
		# the other hand draws the string back from the bow to his chin
		var k := draw_k(u)
		var sb := Vector2(0.8, 0.0)  # (the back shoulder, from the front one)
		var aim := deg_to_rad(float(u.cur.aim))
		var to: Vector2 = (hand - sb).lerp(Vector2(-0.6, 0.9).rotated(aim), k)
		var b := _reach(to, false)
		rot["arm_b"] = b[0] - deg_to_rad(70.0)
		rot["fore_b"] = b[1] - b[0] + deg_to_rad(20.0)
	return o


## How far u's bow is drawn (0..1): eased back over most of the draw, held at the end.
func draw_k(u: Unit, t := 1.0) -> float:
	if u.cur.get("k", "") != "draw":
		return 0.0
	var s := float(u.cur.s) - 1.0 + t
	if u.cur.get("held", false) or u.cur.has("let"):
		s = minf(s, float(u.cur.get("let", u.cur.n)))  # (held at full; or let go where it was)
	var f := clampf(s / maxf(1.0, float(u.cur.n)), 0.0, 1.0)
	return smoothstep(0.0, 1.0, f)


## The upper arm's and forearm's angles (radians, in the body) reaching the
## hand at h from the shoulder; low = the elbow below the line, else above.
func _reach(h: Vector2, low: bool) -> Array:
	var d := clampf(h.length(), 0.6, UPPER + FORE - 0.01)
	var th := h.angle()
	var c := clampf((UPPER * UPPER + d * d - FORE * FORE) / (2.0 * UPPER * d), -1.0, 1.0)
	var al := acos(c)
	var up := th + al if low else th - al
	var elbow := Vector2(UPPER, 0).rotated(up)
	var hand := h.normalized() * d
	return [up, (hand - elbow).angle()]


func root(u: Unit, at: Vector2 = Vector2.INF, face := 0) -> Transform2D:
	var p := u.pos if at == Vector2.INF else at
	var f := u.face if face == 0 else face
	if u == hero and duck:
		p += Vector2(0, DUCK_DROP)
	return Transform2D(0.0, Vector2(f * u.scale, u.scale), 0.0, p)


## The blade (hand to tip) in pose pz, the body at p.
func blade(u: Unit, pz: Dictionary, p: Vector2, face: int) -> Array:
	var o := look(u, pz)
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


## Where u's blade tip will sweep in its current move's strike (n points).
func strike_path(u: Unit, n := 12) -> Array:
	var c: Dictionary = u.cur
	var pts: Array = []
	var a := -1.0
	var b := -1.0
	var t0 := 0
	for k in c["keys"]:
		if k[2] == "s":
			if a < 0.0:
				a = t0
			b = t0 + int(k[0])
		t0 += int(k[0])
	if a < 0.0:
		return pts
	var p := u.pos
	for i in n + 1:
		var s := lerpf(a, b, float(i) / n)
		var at := move_at(u, c, s)
		var ahead := p + Vector2(u.face * float(c.lunge) * maxf(0.0, s - a), 0)
		pts.append(blade(u, at[0], ahead, u.face)[1])
	return pts


## Does u's blade pass through v this step (swept from last step's pose)?
func _swept(u: Unit, v: Unit) -> bool:
	var box := v.box()
	for k in SWEEP + 1:
		var t := float(k) / SWEEP
		var b := blade(u, lerp_pose(u.was_pose, u.pose, t), u.was.lerp(u.pos, t), u.face)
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
	if String(hero.cur.get("k", "")) == "dash" and int(hero.cur.s) <= int(HERO.dash.safe):
		events.append({"what": "dodged"})
		return
	var ux: float = u.pos.x if u is Unit else float(u.x)
	var from_front: bool = signf(ux - hero.pos.x) == float(hero.face) or absf(ux - hero.pos.x) < 1.0
	if guard and from_front and hero.cur.is_empty():
		if blocks > 0:
			blocks -= 1
			hero.jolt = 2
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

func _shoot(u: Unit, kind: String, aim: float, power := 1.0, speed := 1.0) -> void:
	var spec: Dictionary = SHOTS[kind]
	var dir := Vector2(cos(deg_to_rad(aim)) * u.face, sin(deg_to_rad(aim)))
	var from := shoulder(u) + dir * 8.0 * u.scale
	shots.append({"kind": kind, "pos": from, "was": from, "vel": dir * float(spec.speed) * speed, "hero": u == hero,
		"dmg": float(spec.dmg) * power, "status": spec.get("status", ""), "full": power >= 0.999 and u == hero})
	if u == hero and kind in ["fire", "poison"]:
		flame = ""
	events.append({"what": "shot", "kind": kind, "ref": shots[-1]})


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
			events.append({"what": "splash", "at": s.pos, "kind": s.kind, "ref": s})


func _lasting() -> void:
	for u in [hero] + foes:
		if not u.alive():
			continue
		for k in u.status.keys():
			u.status[k] -= 1
			if u.status[k] % int(STATUS[k].every) == 0:
				u.hp -= float(STATUS[k].dmg)
				events.append({"what": "tick", "at": u.mid(), "kind": k, "dmg": float(STATUS[k].dmg)})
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
	if k in ["swing", "dash", "cast", "draw"]:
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
				var a: float = clampf(aim_to(f, hero.mid())[0], -45.0, 45.0)
				var names: Array = d.moves.keys()
				var m: String = names[luck.randi() % names.size()]
				start_move(f, d.moves[m].move, a, float(d.dmg), false, int(d.slow))
				f.cur["name"] = m
			elif absf(dx) > float(d.near):
				_walk(f, float(d.walk))
		"archer":
			if clear(shoulder(f), hero.mid()) and absf(dx) < float(d.see):
				f.cur = {"k": "draw", "s": 0, "n": int(d.draw), "aim": clampf(aim_to(f, hero.pos - Vector2(0, hero.h * 0.8))[0], -80.0, 80.0)}
		"boss":
			if absf(dx) <= float(d.near) and absf(dy) < 40.0:
				var names: Array = d.moves.keys()
				if hero.air or dy < -16.0:
					names = ["chop", "charged"]
				var m: String = names[luck.randi() % names.size()]
				var mv: Dictionary = d.moves[m]
				start_move(f, mv.move, 0.0, float(d.dmg) * float(mv.dmg), false, int(mv.slow))
				f.cur["name"] = m
			else:
				_walk(f, float(d.walk))


func _walk(f: Unit, px: float) -> void:
	var ahead := f.pos + Vector2(f.face * (f.w / 2.0 + px), 0)
	if not ground_under(ahead):
		return  # (won't walk off an edge)
	_move_x(f, f.face * px)
	f.walked += px
	f.pace = px
	f.strides += 1
	f.moving = true
