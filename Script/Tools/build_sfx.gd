# build_sfx.gd
# Makes the game's short sounds from scratch (waves, noise and filters) and saves them in Assets/Audio/Sfx/.
# Nothing is recorded or downloaded, so the sounds are ours. Re-run after changing something here:
#   godot --headless --path . -s res://Script/Tools/build_sfx.gd
# To use your own recording instead, save it in that folder as an .ogg or .mp3 with the same name
# (burp.ogg is used before burp.wav, see Script/Sfx.gd).
extends SceneTree

const OUT := "res://Assets/Audio/Sfx/"
const RATE := 44100

# Mouth shapes: the three frequencies a vowel is made of.
const VOWELS := {
	"a": [750.0, 1200.0, 2600.0],
	"e": [500.0, 1800.0, 2600.0],
	"i": [300.0, 2300.0, 3000.0],
	"o": [480.0, 850.0, 2500.0],
	"u": [320.0, 750.0, 2400.0],
	"m": [250.0, 1000.0, 2200.0], # closed mouth
}

var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 7 # the same sounds every time
	DirAccess.make_dir_recursive_absolute(OUT)
	_player()
	_people()
	_shop_and_level()
	_menus()
	quit()


# ---------------------------------------------------------------- the sounds
func _player() -> void:
	# whoosh of a can
	var whoosh := fade(filtered(noise(0.17), "band", [700, 2300, 1100], 1.6), 0.05, 12.0)
	save("throw", add(whoosh, fade(tone(0.03, [2600, 2100], "triangle"), 0.001, 120.0), 0.0, 0.25))
	# bigger, with the can fizzing
	whoosh = fade(filtered(noise(0.34), "band", [350, 1300, 600], 1.4), 0.09, 6.0)
	save("throw_heavy", add(whoosh, fade(filtered(noise(0.3), "high", [5000], 0.7), 0.02, 9.0), 0.05, 0.2))
	# click of the tab, then "pšššt"
	var can := fade(tone(0.03, [1900, 1300], "square"), 0.001, 160.0)
	can = add(can, fade(noise(0.02), 0.001, 250.0), 0.0, 0.8)
	save("reload", add(can, fade(filtered(noise(0.5), "high", [3800, 6500], 0.8), 0.015, 8.0), 0.045, 0.6))
	save("dash", fade(filtered(noise(0.22), "band", [2600, 900, 400], 0.9), 0.02, 11.0))
	# BUUUURP!
	var burp := voice(0.95, [58, 88, 76, 62, 44], ["m", "o", "a", "o", "u"], 0.3, 0.12)
	burp = filtered(drive(swell(burp, 0.07, 0.22), 3.0), "low", [2600, 2200, 900], 0.7)
	save("burp", burp)
	# cork, two gulps, "aaah"
	var rakija := fade(tone(0.05, [380, 1000]), 0.002, 55.0)
	for i in 2:
		rakija = add(rakija, fade(tone(0.11, [210, 480]), 0.012, 16.0), 0.13 + i * 0.15, 0.9)
	save("rakija", add(rakija, swell(voice(0.5, [150, 165, 115], ["a", "a", "o"], 0.04, 0.35), 0.06, 0.3), 0.47, 0.8))
	# "au!" and a thump
	var hurt := swell(voice(0.24, [235, 215, 130], ["a", "a", "u"], 0.05, 0.08), 0.01, 0.12)
	save("hurt", add(hurt, fade(tone(0.12, [150, 55]), 0.002, 24.0), 0.0, 0.9))
	# the bag takes the hit: rustling
	var bag := fade(tone(0.1, [190, 90]), 0.002, 30.0)
	for i in 9:
		bag = add(bag, fade(filtered(noise(0.035), "band", [rng.randf_range(2500, 6000)], 2.0), 0.002, 90.0), i * 0.018, rng.randf_range(0.4, 1.0))
	save("block", bag)
	# power chord
	var chord := string_pluck(1.1, 82.4)
	chord = add(add(chord, string_pluck(1.1, 123.5), 0.008), string_pluck(1.1, 164.8), 0.016)
	save("guitar", fade(filtered(drive(chord, 7.0), "low", [3200, 2200], 0.8), 0.002, 2.2))


func _people() -> void:
	save("angry", swell(voice(0.22, [165, 190, 120], ["e", "e", "i"], 0.06, 0.1), 0.012, 0.1)) # "ej!"
	save("lunge", fade(filtered(tone(0.3, [240, 300, 720], "square"), "low", [1800], 0.8), 0.03, 1.0))
	# bonk
	var bonk := fade(tone(0.16, [520, 400]), 0.001, 30.0)
	bonk = add(bonk, fade(tone(0.12, [830, 700]), 0.001, 45.0), 0.0, 0.6)
	save("knockout", add(bonk, fade(noise(0.02), 0.001, 260.0), 0.0, 0.5))
	# the cashier's syllables (Script/Babble.gd puts them together)
	var syllables := [["m", "a", "a"], ["i", "e", "e"], ["u", "a", "a"], ["m", "o", "o"], ["i", "a", "e"]]
	for i in syllables.size():
		var pitch := 245.0 + i * 9.0
		save("yap%d" % (i + 1), swell(voice(0.125, [pitch, pitch * 1.08, pitch * 0.9], syllables[i], 0.03, 0.06), 0.012, 0.04))
	# barcode scanner, then the laser
	save("beep", fade(filtered(tone(0.13, [2100], "square"), "low", [5000], 0.7), 0.002, 2.0))
	var laser := filtered(add(tone(0.32, [190, 85], "saw"), tone(0.32, [193, 88], "square")), "low", [5200, 900], 1.1)
	save("laser", fade(drive(add(laser, noise(0.32), 0.0, 0.35), 2.0), 0.002, 7.0))
	var shove := fade(tone(0.24, [130, 45]), 0.002, 14.0)
	save("shove", add(shove, fade(filtered(noise(0.22), "band", [1500, 350], 0.9), 0.015, 13.0), 0.0, 0.8))


func _shop_and_level() -> void:
	save("coin", notes([988, 1319], [0.06, 0.26], "triangle", 9.0))
	save("pickup", notes([523, 659, 784], [0.06, 0.06, 0.2], "triangle", 10.0))
	save("door", add(bell(0.7, 880.0), bell(0.9, 698.0), 0.24))
	save("cleared", notes([523, 659, 784, 1047], [0.09, 0.09, 0.09, 0.42], "saw", 4.5))
	var win := notes([523, 523, 523, 659, 784, 659, 784, 1047], [0.1, 0.1, 0.1, 0.14, 0.14, 0.1, 0.1, 0.75], "saw", 3.0)
	save("win", add(win, notes([330, 330, 330, 392, 523, 392, 523, 659], [0.1, 0.1, 0.1, 0.14, 0.14, 0.1, 0.1, 0.75], "saw", 3.0), 0.0, 0.7))
	# sad trombone
	var sad := PackedFloat32Array()
	var at := 0.0
	for step in [[233.0, 0.32], [220.0, 0.32], [208.0, 0.32], [196.0, 1.0]]:
		sad = add(sad, trombone(step[1], step[0]), at)
		at += step[1]
	save("game_over", sad)


func _menus() -> void:
	save("click", fade(tone(0.03, [1500, 900], "triangle"), 0.001, 130.0))
	save("tick", fade(tone(0.05, [1150, 1050], "triangle"), 0.001, 80.0))
	# ka-ching
	var buy := fade(filtered(noise(0.05), "band", [2500], 1.0), 0.002, 60.0)
	buy = add(buy, fade(filtered(noise(0.05), "band", [3500], 1.0), 0.002, 60.0), 0.07)
	save("buy", add(add(buy, bell(0.7, 2093.0), 0.1, 0.8), bell(0.7, 2637.0), 0.13, 0.7))


# ---------------------------------------------------------------- building blocks
# Everywhere below: a list like [200, 400, 100] means "start at 200, go up to 400, then down to 100".

func tone(seconds: float, pitches: Array, shape := "sine") -> PackedFloat32Array:
	var out := _silence(seconds)
	var phase := 0.0
	for i in out.size():
		phase = fmod(phase + _along(pitches, i, out.size()) / RATE, 1.0)
		match shape:
			"sine": out[i] = sin(phase * TAU)
			"saw": out[i] = 1.0 - 2.0 * phase
			"square": out[i] = 1.0 if phase < 0.5 else -1.0
			"triangle": out[i] = 4.0 * absf(phase - 0.5) - 1.0
	return out


func noise(seconds: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	for i in out.size():
		out[i] = rng.randf_range(-1.0, 1.0)
	return out


# A throat that buzzes (pitches) behind a mouth that changes shape (vowels).
# roughness: how uneven the buzzing is, breath: how much air you hear
func voice(seconds: float, pitches: Array, vowels: Array, roughness: float, breath: float) -> PackedFloat32Array:
	var throat := _silence(seconds)
	var phase := 0.0
	var uneven := 1.0
	var loud := 1.0
	for i in throat.size():
		phase += _along(pitches, i, throat.size()) * uneven / RATE
		if phase >= 1.0:
			phase -= 1.0
			uneven = 1.0 + rng.randf_range(-roughness, roughness)
			loud = 1.0 - rng.randf() * roughness
		throat[i] = (exp(-phase * 7.0) - 0.14) * loud + rng.randf_range(-breath, breath)
	var out := _silence(seconds)
	for part in 3:
		var resonance := filtered(throat, "band", vowels.map(func(v): return VOWELS[v][part]), [7.0, 9.0, 11.0][part])
		out = add(out, resonance, 0.0, [1.0, 0.75, 0.35][part])
	return out


# A plucked string: a bit of noise that goes around in a loop and gets softer.
func string_pluck(seconds: float, pitch: float) -> PackedFloat32Array:
	var loop := noise(1.0 / pitch)
	var out := _silence(seconds)
	for i in out.size():
		var k := i % loop.size()
		out[i] = loop[k]
		loop[k] = (loop[k] + loop[(k + 1) % loop.size()]) * 0.498
	return out


func bell(seconds: float, pitch: float) -> PackedFloat32Array:
	var out := fade(tone(seconds, [pitch]), 0.002, 6.0)
	out = add(out, fade(tone(seconds, [pitch * 2.01]), 0.002, 9.0), 0.0, 0.4)
	return add(out, fade(tone(seconds, [pitch * 3.02]), 0.002, 14.0), 0.0, 0.2)


func trombone(seconds: float, pitch: float) -> PackedFloat32Array:
	var slides: Array = [pitch * 0.97, pitch, pitch]
	if seconds > 0.5: # the last one wobbles and sinks
		slides = [pitch * 0.97, pitch]
		for i in 8:
			slides.append(pitch * (1.0 - 0.012 * i + (0.018 if i % 2 == 0 else -0.018)))
	return swell(filtered(tone(seconds * 0.95, slides, "saw"), "low", [500, 1500, 700], 1.4), 0.03, 0.1)


func notes(pitches: Array, lengths: Array, shape: String, fall: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var at := 0.0
	for i in pitches.size():
		var n := tone(lengths[i] + 0.05, [pitches[i]], shape)
		if shape == "saw":
			n = filtered(n, "low", [3200, 1500], 0.8)
		out = add(out, fade(n, 0.004, fall), at)
		at += lengths[i]
	return out


# Only lets some frequencies through: "low", "band" (around it) or "high". q: how narrow.
func filtered(sound: PackedFloat32Array, kind: String, frequencies: Array, q: float) -> PackedFloat32Array:
	var out := sound.duplicate()
	var s1 := 0.0
	var s2 := 0.0
	for i in sound.size():
		var g := tan(PI * _along(frequencies, i, sound.size()) / RATE)
		var a := 1.0 / (1.0 + g * (g + 1.0 / q))
		var band := a * (s1 + g * (sound[i] - s2))
		var low := s2 + g * band
		s1 = 2.0 * band - s1
		s2 = 2.0 * low - s2
		match kind:
			"low": out[i] = low
			"band": out[i] = band
			"high": out[i] = sound[i] - band / q - low
	return out


# Starts quickly and dies away (bigger `fall` = faster).
func fade(sound: PackedFloat32Array, attack: float, fall: float) -> PackedFloat32Array:
	var out := sound.duplicate()
	for i in out.size():
		var t := float(i) / RATE
		out[i] *= minf(1.0, t / attack) * exp(-t * fall) * minf(1.0, (out.size() - i) / (RATE * 0.008))
	return out


# Stays loud from the start to the end, with a soft beginning and ending (in seconds).
func swell(sound: PackedFloat32Array, attack: float, release: float) -> PackedFloat32Array:
	var out := sound.duplicate()
	for i in out.size():
		out[i] *= minf(1.0, i / (RATE * attack)) * minf(1.0, (out.size() - i) / (RATE * release))
	return out


# Distortion.
func drive(sound: PackedFloat32Array, amount: float) -> PackedFloat32Array:
	var out := _loudest(sound, 1.0)
	for i in out.size():
		out[i] = tanh(out[i] * amount)
	return out


# Puts sound b on top of sound a, starting at `at` seconds.
func add(a: PackedFloat32Array, b: PackedFloat32Array, at := 0.0, volume := 1.0) -> PackedFloat32Array:
	var out := a.duplicate()
	var start := int(at * RATE)
	if out.size() < start + b.size():
		var longer := PackedFloat32Array()
		longer.resize(start + b.size() - out.size())
		longer.fill(0.0)
		out.append_array(longer)
	for i in b.size():
		out[start + i] += b[i] * volume
	return out


func save(sound_name: String, sound: PackedFloat32Array) -> void:
	sound = _loudest(sound, 0.9)
	var bytes := PackedByteArray()
	bytes.resize(sound.size() * 2)
	for i in sound.size():
		bytes.encode_s16(i * 2, int(sound[i] * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	var err := wav.save_to_wav(OUT + sound_name + ".wav")
	print("%-12s %.2f s%s" % [sound_name, float(sound.size()) / RATE, "" if err == OK else "  ERROR %d" % err])


func _loudest(sound: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var loudest := 0.0001
	for v in sound:
		loudest = maxf(loudest, absf(v))
	var out := sound.duplicate()
	for i in out.size():
		out[i] *= peak / loudest
	return out


func _silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	out.fill(0.0)
	return out


# The value of a list like [200, 400, 100] at step i of n.
func _along(points: Array, i: int, n: int) -> float:
	if points.size() == 1:
		return points[0]
	var x := float(i) / n * (points.size() - 1)
	return lerpf(points[int(x)], points[int(x) + 1], x - int(x))
