# Babble.gd
# The cashier's voice: a short syllable for every vowel in what she says. You hear it louder when you are close.
extends AudioStreamPlayer2D

const Sfx := preload("res://Script/Sfx.gd")
const SYLLABLE_TIME := 0.11
const MAX_SYLLABLES := 14

var _left := 0
var _next := 0.0


func _ready() -> void:
	var syllables := range(1, 6).map(func(i): return load(Sfx.file_of("yap%d" % i)))
	stream = Sfx.with_random_pitch(syllables, 1.14)
	bus = &"SFX"
	volume_db = -5.0
	max_distance = 1000.0
	attenuation = 1.5
	max_polyphony = 2


func say(text: String) -> void:
	_left = 0
	for letter in text.to_lower():
		if letter in "aeiou":
			_left += 1
	_left = mini(_left, MAX_SYLLABLES)
	_next = 0.0


func _process(delta: float) -> void:
	if _left <= 0:
		return
	_next -= delta
	if _next <= 0.0:
		_next = SYLLABLE_TIME * randf_range(0.85, 1.3)
		_left -= 1
		play()
