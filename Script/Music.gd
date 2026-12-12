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

@export var volume_db: float = -8.0
@export var fade_time: float = 0.8

var _player: AudioStreamPlayer
var _current_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # keep playing while paused
	_player = AudioStreamPlayer.new()
	_player.volume_db = volume_db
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
	var stream := load(path) as AudioStream
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = true
	var t := create_tween()
	if _player.playing:
		t.tween_property(_player, "volume_db", -40.0, fade_time * 0.5)
	t.tween_callback(func():
		_player.stream = stream
		_player.volume_db = -40.0
		_player.play()
	)
	t.tween_property(_player, "volume_db", volume_db, fade_time * 0.5)


func stop() -> void:
	_current_path = ""
	var t := create_tween()
	t.tween_property(_player, "volume_db", -40.0, fade_time)
	t.tween_callback(_player.stop)
