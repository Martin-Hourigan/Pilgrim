extends Node
## Sounds made from scratch at start (no sound files): one for each kind of
## blow. play("bite") etc.

const RATE := 22050
const VOICES := 8

var sounds := {}
var players: Array = []
var _next := 0
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	_luck.seed = 7
	sounds = {
		"slash": _slash(1.0),
		"thrust": _thrust(),
		"twang": _twang(1.0),
		"bite": _bite(),
		"scratch": _scratch(),
		"cut": _slash(0.7),
		"shot": _twang(1.35),
		"smash": _smash(),
	}
	for i in VOICES:
		var a := AudioStreamPlayer.new()
		a.volume_db = -6.0
		add_child(a)
		players.append(a)


func play(name: String, pitch := 1.0) -> void:
	if not sounds.has(name):
		return
	var a: AudioStreamPlayer = players[_next]
	_next = (_next + 1) % VOICES
	a.stream = sounds[name]
	a.pitch_scale = pitch * _luck.randf_range(0.93, 1.07)
	a.play()


# ── Making them ──────────────────────────────────────────────────────────────

func _wav(x: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(x.size() * 2)
	for i in x.size():
		data.encode_s16(i * 2, int(clampf(x[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _blank(sec: float) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(int(sec * RATE))
	return x


func _n() -> float:
	return _luck.randf_range(-1.0, 1.0)


## A swish: noise through a filter sweeping down, and a faint ring of steel.
func _slash(pitch: float) -> AudioStreamWAV:
	var x := _blank(0.22)
	var lp := 0.0
	for i in x.size():
		var t := float(i) / RATE
		var k := t / 0.22
		var cut := lerpf(0.55, 0.08, k) * pitch
		lp += (_n() - lp) * cut
		var env := minf(1.0, t / 0.025) * pow(1.0 - k, 2.0)
		x[i] = lp * env * 1.6 + sin(TAU * 2400.0 * pitch * t) * 0.12 * exp(-t * 18.0)
	return _wav(x)


## A short rush of air and a knock.
func _thrust() -> AudioStreamWAV:
	var x := _blank(0.16)
	var lp := 0.0
	for i in x.size():
		var t := float(i) / RATE
		lp += (_n() - lp) * 0.25
		x[i] = lp * exp(-t * 30.0) * 1.4 + sin(TAU * 130.0 * t) * exp(-maxf(0.0, t - 0.05) * 40.0) * (0.6 if t > 0.05 else 0.0)
	return _wav(x)


## A bowstring: a plucked note falling a little, and a hiss.
func _twang(pitch: float) -> AudioStreamWAV:
	var x := _blank(0.3)
	var ph := 0.0
	for i in x.size():
		var t := float(i) / RATE
		ph += TAU * lerpf(240.0, 190.0, minf(1.0, t / 0.1)) * pitch / RATE
		var hiss := _n() * 0.25 * exp(-t * 25.0)
		x[i] = (sin(ph) * 0.6 + sin(ph * 2.0) * 0.25) * exp(-t * 14.0) + hiss
	return _wav(x)


## Two snaps of teeth with a crunch.
func _bite() -> AudioStreamWAV:
	var x := _blank(0.2)
	var lp := 0.0
	for i in x.size():
		var t := float(i) / RATE
		var n := _n()
		lp += (n - lp) * 0.3
		var hi := n - lp  # (the sharp part of the noise)
		var a := exp(-t * 90.0) + (exp(-(t - 0.08) * 70.0) if t > 0.08 else 0.0)
		x[i] = hi * a * 1.2 + lp * a * 0.8 + sin(TAU * 90.0 * t) * a * 0.3
	return _wav(x)


## Three quick rakes of claws.
func _scratch() -> AudioStreamWAV:
	var x := _blank(0.27)
	var lp := 0.0
	for i in x.size():
		var t := float(i) / RATE
		var n := _n()
		lp += (n - lp) * 0.45
		var hi := n - lp
		var stroke := fmod(t, 0.09) / 0.07
		var env := sin(PI * stroke) if stroke < 1.0 else 0.0
		x[i] = hi * env * 0.9 * (1.0 - t / 0.27 * 0.4)
	return _wav(x)


## A heavy thud.
func _smash() -> AudioStreamWAV:
	var x := _blank(0.4)
	var lp := 0.0
	var ph := 0.0
	for i in x.size():
		var t := float(i) / RATE
		lp += (_n() - lp) * 0.08
		ph += TAU * lerpf(90.0, 45.0, minf(1.0, t / 0.2)) / RATE
		x[i] = sin(ph) * exp(-t * 9.0) * 0.9 + lp * exp(-t * 14.0) * 2.0
	return _wav(x)
