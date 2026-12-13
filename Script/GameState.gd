# GameState.gd (autoload)
# Prati na kom smo nivou i prebacuje scene.
extends Node

const LEVEL_COUNT := 5
const LEVEL_SCENE := "res://Scenes/Level.tscn"
const MENU_SCENE := "res://Scenes/MainMenu.tscn"
const VICTORY_SCENE := "res://Scenes/Victory.tscn"
const SHOP_SCENE := "res://Scenes/Shop.tscn"
const SAVE_PATH := "user://sepultura_save.cfg"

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
var money: int = 0              # "pare", spent in the shop between levels
var upgrades: Dictionary = {}   # shop upgrade id -> how many times bought
var highest_level: int = 1      # for level select
var _level_start_money := 0     # money you had when the level started (lost on retry)
var music: Node # Music.gd, lives under GameState so it keeps playing between scenes


func _ready() -> void:
	load_game()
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


# New run from the menu: money and upgrades start from zero (unlocked levels stay).
func start_game() -> void:
	current_level = 1
	money = 0
	upgrades = {}
	save_game()
	_change_scene(LEVEL_SCENE)


# Level select: play any level you have reached, with the money and upgrades you have now.
func start_level(level: int) -> void:
	current_level = clampi(level, 1, mini(highest_level, LEVEL_COUNT))
	_change_scene(LEVEL_SCENE)


# Called by the Level when it starts.
func on_level_started() -> void:
	_level_start_money = money


# After a won level: the shop, then the next level. After the last one: victory.
func next_level() -> void:
	if is_last_level():
		save_game()
		_change_scene(VICTORY_SCENE)
	else:
		current_level += 1
		highest_level = maxi(highest_level, current_level)
		save_game()
		_change_scene(SHOP_SCENE)


# From the shop.
func continue_to_level() -> void:
	_change_scene(LEVEL_SCENE)


func restart_level() -> void:
	money = _level_start_money # coins picked up in the failed attempt are lost
	_change_scene(LEVEL_SCENE)


func go_to_menu() -> void:
	if get_tree().current_scene and get_tree().current_scene.is_in_group("game_root"):
		money = _level_start_money # leaving a level halfway
	save_game()
	_change_scene(MENU_SCENE)


# --- money & upgrades ---
func add_money(amount: int) -> void:
	money += amount


func spend_money(amount: int) -> bool:
	if amount > money:
		return false
	money -= amount
	save_game()
	return true


func upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))


func add_upgrade(id: String) -> void:
	upgrades[id] = upgrade_level(id) + 1
	save_game()


# --- save file ---
func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "highest_level", highest_level)
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "upgrades", upgrades)
	cfg.save(SAVE_PATH)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	highest_level = int(cfg.get_value("progress", "highest_level", 1))
	money = int(cfg.get_value("progress", "money", 0))
	upgrades = cfg.get_value("progress", "upgrades", {})


func _change_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(path)
