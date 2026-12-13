# Sfx.gd (created by GameState, reach it with GameState.sfx)
# Plays the short sounds: GameState.sfx.play("burp"). The files are in res://Assets/Audio/Sfx/.
# Most of them are made by Script/Tools/build_sfx.gd. To use your own recording, put an .ogg or .mp3 with the
# same name in that folder (burp.ogg), it is used instead of the .wav.
extends Node

signal played(sound_name: String)

const FOLDER := "res://Assets/Audio/Sfx/"
# name: [volume in dB, how much the pitch changes from one time to the next, seconds before it can play again]
const SOUNDS := {
	# you
	"throw": [-11.0, 1.12, 0.0],
	"throw_heavy": [-7.0, 1.06, 0.0],
	"reload": [-4.0, 1.08, 0.0],
	"dash": [-7.0, 1.08, 0.0],
	"burp": [-2.0, 1.12, 0.0],
	"rakija": [-3.0, 1.03, 0.0],
	"hurt": [-2.0, 1.08, 0.0],
	"block": [-5.0, 1.1, 0.0],
	"guitar": [-9.0, 1.02, 0.0],
	"coin": [-10.0, 1.04, 0.03],
	"pickup": [-8.0, 1.02, 0.0],
	# the others
	"hit": [-11.0, 1.18, 0.0],
	"knockout": [-6.0, 1.12, 0.0],
	"explosion": [-10.0, 1.1, 0.0],
	"angry": [-9.0, 1.25, 0.12],
	"lunge": [-16.0, 1.06, 0.08],
	"door": [-18.0, 1.0, 3.0],
	"beep": [-15.0, 1.0, 0.0],
	"laser": [-10.0, 1.03, 0.0],
	"shove": [-7.0, 1.06, 0.0],
	# the level and the menus
	"cleared": [-5.0, 1.0, 0.0],
	"win": [-4.0, 1.0, 0.0],
	"game_over": [-6.0, 1.0, 0.0],
	"click": [-10.0, 1.04, 0.0],
	"buy": [-7.0, 1.0, 0.0],
	"tick": [-4.0, 1.0, 0.0],
}

var _players := {}      # name -> AudioStreamPlayer
var _ready_again := {}  # name -> when it can play again (seconds)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # menus make sounds while the game is paused
	for sound_name in SOUNDS:
		var p := AudioStreamPlayer.new()
		p.stream = with_random_pitch([load(file_of(sound_name))], SOUNDS[sound_name][1])
		p.volume_db = SOUNDS[sound_name][0]
		p.max_polyphony = 4
		p.bus = &"SFX"
		add_child(p)
		_players[sound_name] = p


func play(sound_name: String) -> void:
	if not _players.has(sound_name):
		push_error("Sfx: no sound called '%s'" % sound_name)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _ready_again.get(sound_name, 0.0):
		return
	_ready_again[sound_name] = now + SOUNDS[sound_name][2]
	_players[sound_name].play()
	played.emit(sound_name)


static func file_of(sound_name: String) -> String:
	for ending in [".ogg", ".mp3", ".wav"]:
		if ResourceLoader.exists(FOLDER + sound_name + ending):
			return FOLDER + sound_name + ending
	return ""


# One of the streams at a time, each time a bit higher or lower (1.1 = up to 10%).
static func with_random_pitch(streams: Array, pitch: float) -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new()
	r.random_pitch = pitch
	for s in streams:
		r.add_stream(-1, s)
	return r
