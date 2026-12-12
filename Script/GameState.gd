# GameState.gd (autoload)
# Prati na kom smo nivou i prebacuje scene.
extends Node

const LEVEL_COUNT := 5
const LEVEL_SCENE := "res://Scenes/Level.tscn"
const MENU_SCENE := "res://Scenes/MainMenu.tscn"
const VICTORY_SCENE := "res://Scenes/Victory.tscn"

# One new ability for every level you clear.
const ABILITIES := [
	{"id": "burp", "unlock_after": 1, "name": "Podrig", "key": "E",
		"desc": "Udarni talas: odbaci sve oko tebe i oduva sve što leti ka tebi."},
	{"id": "double", "unlock_after": 2, "name": "Dupla limenka", "key": "",
		"desc": "Svako bacanje: dve limenke odjednom."},
	{"id": "dash", "unlock_after": 3, "name": "Drugi vetar", "key": "",
		"desc": "Dva trka zaredom umesto jednog."},
	{"id": "rakija", "unlock_after": 4, "name": "Rakija", "key": "Q",
		"desc": "+40 HP i 6 sekundi duplog udarca."},
]

# Extra key bindings, added here too in case project.godot gets overwritten by the editor.
const EXTRA_ACTIONS := {
	"ability_burp": KEY_E,
	"ability_dash": KEY_SHIFT,
	"ability_rakija": KEY_Q,
}

var current_level: int = 1
var music: Node # Music.gd, lives under GameState so it keeps playing between scenes


func _ready() -> void:
	music = preload("res://Script/Music.gd").new()
	music.name = "Music"
	add_child(music)
	for action in EXTRA_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = EXTRA_ACTIONS[action]
			InputMap.action_add_event(action, ev)
	_add_mouse_action("fire", MOUSE_BUTTON_LEFT)
	_add_mouse_action("fire_heavy", MOUSE_BUTTON_RIGHT)
	# dash also works on Space (easier to reach than Shift)
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	InputMap.action_add_event("ability_dash", space)


func _add_mouse_action(action: String, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func has_ability(id: String) -> bool:
	for a in ABILITIES:
		if a.id == id:
			return current_level > a.unlock_after
	return false


# The ability you get for clearing `level` (empty if none).
func ability_for_level(level: int) -> Dictionary:
	for a in ABILITIES:
		if a.unlock_after == level:
			return a
	return {}


func get_level_data() -> LevelData:
	var path := "res://Levels/level_%d.tres" % current_level
	var data := load(path) as LevelData
	if data == null:
		push_error("GameState: ne mogu da ucitam " + path)
		data = LevelData.new()
	return data


func is_last_level() -> bool:
	return current_level >= LEVEL_COUNT


func start_game() -> void:
	current_level = 1
	_change_scene(LEVEL_SCENE)


func next_level() -> void:
	if is_last_level():
		_change_scene(VICTORY_SCENE)
	else:
		current_level += 1
		_change_scene(LEVEL_SCENE)


func restart_level() -> void:
	_change_scene(LEVEL_SCENE)


func go_to_menu() -> void:
	_change_scene(MENU_SCENE)


func _change_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(path)
