# Music.gd (created by GameState, reach it with GameState.music)
# Plays one track for the menu, one per level and one for the boss, with a short crossfade.
# To change which song plays where, edit TRACKS below (the files are in res://Assets/Audio/Music/).
extends Node

const TRACKS := {
	"menu": "res://Assets/Audio/Music/menu_ljubomora.ogg",
	1: "res://Assets/Audio/Music/level1_kickstart_my_heart.ogg",
	2: "res://Assets/Audio/Music/level2_papuar.ogg",
	3: "res://Assets/Audio/Music/level3_replica.ogg",
	4: "res://Assets/Audio/Music/level4_sic.ogg",
	5: "res://Assets/Audio/Music/boss_for_whom_the_bell_tolls.ogg",
	"victory": "res://Assets/Audio/Music/menu_ljubomora.ogg",
}
# dB, so that all the songs are about equally loud (the one in level 3 is much quieter than the others)
const LOUDNESS := {"menu": -2.0, "victory": -2.0, 2: -1.0, 3: 6.0, 5: 1.0}

@export var volume_db: float = -8.0
@export var fade_time: float = 0.8

var _player: AudioStreamPlayer
var _current_path := ""       # the song we want to hear
var _playing_path := ""       # the song in the player (for a moment still the old one, while it fades out)
var _current_volume := 0.0
var _stopped_at := {}         # song -> where it stopped, so it goes on from there after the shop
var _new_run := false
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # keep playing while paused
	_player = AudioStreamPlayer.new()
	_player.volume_db = volume_db
	_player.bus = &"Music"
	_player.finished.connect(func(): _player.play()) # loop
	add_child(_player)


func play_menu() -> void:
	play_track("menu")


func play_level(level: int) -> void:
	play_track(level)


func play_victory() -> void:
	play_track("victory")


func play_track(key) -> void:
	var path: String = TRACKS.get(key, "")
	if path == "" or path == _current_path:
		return
	if not ResourceLoader.exists(path):
		push_warning("Music: track not found " + path)
		return
	_current_path = path
	_current_volume = volume_db + LOUDNESS.get(key, 0.0)
	var stream := load(path) as AudioStream
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = true
	_new_tween()
	if _player.playing:
		_tween.tween_property(_player, "volume_db", -40.0, fade_time * 0.5)
	_tween.tween_callback(_switch_to.bind(path, stream))
	_tween.tween_property(_player, "volume_db", _current_volume, fade_time * 0.5)


func _switch_to(path: String, stream: AudioStream) -> void:
	if _playing_path != "" and not _new_run:
		_stopped_at[_playing_path] = _player.get_playback_position()
	_new_run = false
	_playing_path = path
	_player.stream = stream
	_player.volume_db = -40.0
	_player.play(_stopped_at.get(path, 0.0))


# A new run: every song from its beginning again.
func start_over() -> void:
	_stopped_at.clear()
	_new_run = true


# Quieter for a moment, so an important sound can be heard.
func duck(seconds: float) -> void:
	if _playing_path != _current_path:
		return # the songs are just changing, it's quiet anyway
	_new_tween()
	_tween.tween_property(_player, "volume_db", _current_volume - 14.0, 0.1)
	_tween.tween_interval(seconds)
	_tween.tween_property(_player, "volume_db", _current_volume, 0.6)


func _new_tween() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
