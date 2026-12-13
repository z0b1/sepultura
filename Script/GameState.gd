# GameState.gd (autoload)
# Prati na kom smo nivou i prebacuje scene.
extends Node

const LEVEL_COUNT := 5
const LEVEL_SCENE := "res://Scenes/Level.tscn"
const MENU_SCENE := "res://Scenes/MainMenu.tscn"
const VICTORY_SCENE := "res://Scenes/Victory.tscn"
const SHOP_SCENE := "res://Scenes/Shop.tscn"
const EndlessWaves := preload("res://Script/EndlessWaves.gd")
const ENDLESS_SHOP_TIME := 20.0 # seconds in the shop between two waves
const UI_THEME := "res://Assets/UI/sepultura_theme.tres" # fonts, buttons, panels (Script/Tools/build_theme.gd)

# One new ability for every level you clear.
const ABILITIES := [
	{"id": "burp", "unlock_after": 1, "name": "Podrig", "key": "E",
		"desc": "Udarni talas: odbaci sve oko tebe i oduva sve što leti ka tebi."},
	{"id": "double", "unlock_after": 2, "name": "Dupla limenka", "key": "",
		"desc": "Svako bacanje: dve limenke odjednom."},
	{"id": "dash", "unlock_after": 3, "name": "Drugi vetar", "key": "",
		"desc": "Dva trka zaredom umesto jednog."},
	{"id": "rakija", "unlock_after": 4, "name": "Rakija", "key": "Q",
		"desc": "+15 HP i 6 sekundi duplog udarca."},
]

# Shop upgrades. Every level costs "step" more than the one before; "max" is the highest level.
# What they do is in Player_Drunk._apply_upgrades().
# "attack" and "defense": how much tougher the enemies get for every level you buy (see dynamic difficulty below).
const UPGRADES := [
	{"id": "limenka", "name": "Jača limenka", "desc": "+2 štete po limenci", "max": 5,
		"price": 12, "step": 8, "attack": 0.10, "icon": "res://Assets/Images/Entities/piva.png"},
	{"id": "ruka", "name": "Brza ruka", "desc": "+1 limenka u šestopaku, brže punjenje i bacanje", "max": 4,
		"price": 15, "step": 10, "attack": 0.05, "icon": "res://Assets/Images/Player/macaSaPivom.png"},
	{"id": "stomak", "name": "Pivski stomak", "desc": "+10 maks. HP", "max": 5,
		"price": 12, "step": 8, "defense": 0.05, "icon": "res://Assets/Images/Player/maca2.png"},
	{"id": "mucanje", "name": "Jače mućkanje", "desc": "Mućkana limenka: +10 štete, brže se puni", "max": 3,
		"price": 18, "step": 12, "attack": 0.05, "icon": "res://Assets/Images/Entities/piva.png"},
	{"id": "kesa", "name": "Kesa sa sobom", "desc": "Počni nivo sa još jednom kesom (blok udarca)", "max": 3,
		"price": 20, "step": 10, "defense": 0.05, "icon": "res://Assets/Images/Drops/Powerup_Shield.png"},
	{"id": "magnet", "name": "Magnet za pare", "desc": "Pare ti prilaze iz daljeg", "max": 2,
		"price": 10, "step": 10, "icon": "res://Assets/Images/Entities/novac.png"},
	{"id": "gitara", "name": "Gitara", "desc": "Vrti se oko tebe i udara sve redom. Svaki nivo: jače i brže", "max": 3,
		"price": 30, "step": 20, "attack": 0.08, "icon": "res://Assets/Images/Entities/gitara.png"},
]

# Player skins, bought in the shop. Each one has a buff and a nerf (see Player_Drunk._apply_skin).
# "region" crops the sprite to the drawn part of the image; skins without "texture" use the maca sprites.
const SKINS := [
	{"id": "maca", "name": "Maca", "price": 0, "icon": "res://Assets/Images/Player/macaSaPivom.png",
		"buff": "Bez bonusa", "nerf": "Bez minusa", "mods": {}},
	{"id": "kapibara", "name": "Kapibara", "price": 30, "icon": "res://Assets/Images/Entities/capibara.png",
		"texture": "res://Assets/Images/Entities/capibara.png", "region": Rect2(26, 27, 31, 31), "scale": 1.5,
		"buff": "+20 maks. HP, ništa je ne odgurne", "nerf": "-15% brzina kretanja",
		"mods": {"hp": 20, "knockback": 0.0, "speed": 0.85}},
	{"id": "jagoda", "name": "Jagoda", "price": 30, "icon": "res://Assets/Images/Entities/jagoda.png",
		"texture": "res://Assets/Images/Entities/jagoda.png", "region": Rect2(37, 25, 24, 36), "scale": 1.5,
		"buff": "+20% brzina, brže bacanje", "nerf": "-15 maks. HP",
		"mods": {"hp": -15, "speed": 1.2, "fire": 0.85}},
]

# Accessories, bought in the "Dodaci" tab of the shop. Only for looks, and yours forever.
# "slot": where it goes. One thing per slot, so a new hat takes off the old one.
# "region" crops the picture to the drawn part, "smooth" is for big pictures that get smaller.
# Where they sit on the character: Script/Accessories.gd
const ACCESSORIES := [
	{"id": "masnica", "slot": "hair", "name": "Mašnica", "desc": "Za svečane kupovine", "price": 10,
		"icon": "res://Assets/Images/Entities/masnica.png", "region": Rect2(29, 36, 17, 13)},
	{"id": "naocare", "slot": "face", "name": "Naočare", "desc": "Niko ne vidi da si pijan", "price": 15,
		"icon": "res://Assets/Images/Entities/naocare.png", "region": Rect2(40, 29, 24, 5)},
	{"id": "srce_naocare", "slot": "face", "name": "Srce naočare", "desc": "Zaljubljen u pivo", "price": 20,
		"icon": "res://Assets/Images/srce_naocare.png", "region": Rect2(27, 19, 33, 16)},
	{"id": "kruna", "slot": "head", "name": "Kruna", "desc": "Kralj reda na kasi", "price": 25,
		"icon": "res://Assets/Images/Entities/kruna.png", "region": Rect2(20, 52, 26, 16)},
	{"id": "akademska_kapa", "slot": "head", "name": "Akademska kapa", "desc": "Master iz čekanja u redu", "price": 25,
		"icon": "res://Assets/Images/akademska_kapa.png", "region": Rect2(18, 17, 36, 30)},
	{"id": "dedamrazova_kapa", "slot": "head", "name": "Kapa Deda Mraza", "desc": "Ho ho hoću pivo", "price": 20,
		"icon": "res://Assets/Images/dedamrazova_kapa.png", "region": Rect2(34, 15, 21, 18)},
	{"id": "sluske", "slot": "ears", "name": "Sluške", "desc": "Da ne čuješ kasirku", "price": 20,
		"icon": "res://Assets/Images/sluske.png", "region": Rect2(36, 29, 25, 18)},
	{"id": "marlboro", "slot": "hand", "name": "Marlboro", "desc": "Jedan crveni, molim", "price": 15, "smooth": true,
		"icon": "res://Assets/Images/marlboro.png", "region": Rect2(21, 18, 45, 66)},
	{"id": "monster", "slot": "hand", "name": "Monster", "desc": "Da ne zaspiš u redu", "price": 15,
		"icon": "res://Assets/Images/monster.png", "region": Rect2(44, 22, 11, 20)},
]
const ACCESSORY_SLOTS := {"hair": "u kosu", "face": "na lice", "head": "na glavu", "ears": "na uši", "hand": "u ruku"}

# Level select: about the pare you would have earned by that level (index = level - 1).
const PRACTICE_MONEY := [0, 25, 60, 115, 185]

# Extra key bindings, added here too in case project.godot gets overwritten by the editor.
const EXTRA_ACTIONS := {
	"ability_burp": KEY_E,
	"ability_dash": KEY_SHIFT,
	"ability_rakija": KEY_Q,
	"reload": KEY_R,
}

var save_path := "user://sepultura_save.cfg" # the smoke test uses its own file
var current_level: int = 1
var money: int = 0              # "pare", spent in the shop between levels
var upgrades: Dictionary = {}   # shop upgrade id -> how many times bought
var highest_level: int = 1      # for level select
var owned_skins: Array = ["maca"] # skins bought this run (every run starts with only maca)
var skin: String = "maca"         # the one you play as
var owned_accessories: Array = []  # accessories you bought, yours forever
var worn_accessories: Array = []   # the ones you have on
var run_seed: int = randi()      # decides the random shops of this run (see map_seed)
var _level_start_money := 0     # money you had when the level started (lost on retry)
var run_abilities: Array = []   # powers earned this run by clearing levels (every run starts with none)
var form: float = 0.0           # how well you have been playing this run (dynamic difficulty), -0.3 .. 0.6

# speedrun timer: runs in levels and in the shop, stops while paused
var run_time := 0.0
var level_time := 0.0
var run_active := false
var run_official := false       # started with "Kreni" from level 1 (level select runs don't count)
var best_time := 0.0            # best official run, 0 = none yet
var last_run_time := 0.0
var last_run_record := false

# endless mode ("Beskonačni red"): current_level is the wave number, the score is knockouts
var endless := false
var kills := 0                  # this run
var best_kills := 0             # high score
var best_wave := 0              # the wave you reached in the high score run
var kills_record := false       # this run has beaten the old high score

# these live under GameState, so they keep going between scenes
var music: Node    # Music.gd
var sfx: Node      # Sfx.gd
var settings: Node # Settings.gd


func _ready() -> void:
	settings = _add_helper(preload("res://Script/Settings.gd"), "Settings")
	load_game()
	settings.apply()
	_apply_ui_theme()
	music = _add_helper(preload("res://Script/Music.gd"), "Music")
	sfx = _add_helper(preload("res://Script/Sfx.gd"), "Sfx")
	get_tree().node_added.connect(_on_node_added)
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


func _add_helper(script: GDScript, helper_name: String) -> Node:
	var node: Node = script.new()
	node.name = helper_name
	add_child(node)
	return node


# Every button in the game clicks.
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_click):
		node.pressed.connect(_click)


func _click() -> void:
	sfx.play("click")


# The theme is the project theme (gui/theme/custom). If the editor ever drops that setting,
# merge it into the default theme so the game still gets its fonts and buttons.
func _apply_ui_theme() -> void:
	var ui_theme: Theme = load(UI_THEME)
	if ui_theme == null:
		return
	if ThemeDB.get_project_theme() == null:
		ThemeDB.get_default_theme().merge_with(ui_theme)
	ThemeDB.fallback_font = ui_theme.default_font # used by draw_string() in the game world


func _process(delta: float) -> void:
	# GameState is pausable, so this stops on its own while the pause menu is open
	if run_active:
		run_time += delta
		level_time += delta


static func format_time(t: float) -> String:
	var cs := int(t * 100.0)
	return "%d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]


func _add_mouse_action(action: String, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func has_ability(id: String) -> bool:
	return run_abilities.has(id)


# The ability you get for clearing `level` (empty if none).
func ability_for_level(level: int) -> Dictionary:
	for a in ABILITIES:
		if a.unlock_after == level:
			return a
	return {}


func get_level_data() -> LevelData:
	var data: LevelData
	if endless:
		data = EndlessWaves.make(current_level)
	else:
		var path := "res://Levels/level_%d.tres" % current_level
		data = load(path) as LevelData
		if data == null:
			push_error("GameState: ne mogu da ucitam " + path)
			data = LevelData.new()
	# dynamic difficulty: a scaled copy, the .tres files stay as they are
	data = data.duplicate()
	data.shopper_hp = roundi(data.shopper_hp * enemy_hp_mult())
	data.boss_hp = roundi(data.boss_hp * enemy_hp_mult())
	data.throw_damage = roundi(data.throw_damage * enemy_damage_mult())
	data.melee_damage = roundi(data.melee_damage * enemy_damage_mult())
	data.throw_interval = data.throw_interval / enemy_aggression_mult()
	if data.patience > 0.0:
		data.patience = data.patience / enemy_aggression_mult()
	data.shopper_speed = data.shopper_speed * (1.0 + maxf(form, 0.0) * 0.25)
	return data


# --- dynamic difficulty ---
# Two parts:
#  * power: what you bought in the shop. Attack upgrades give enemies more HP,
#    defense upgrades (and a tanky skin) make their hits hurt more.
#  * form: how you have been playing. Clear a level with lots of HP left and the next one gets
#    harder (more HP, faster throwing, less patience); die and it eases off a bit.
const FORM_MIN := -0.3
const FORM_MAX := 0.6

# kind: "attack" or "defense", see UPGRADES.
func _power(kind: String) -> float:
	var total := 0.0
	for u in UPGRADES:
		total += float(u.get(kind, 0.0)) * upgrade_level(u.id)
	return total


# Skin HP counts as defense too (kapibara +20 HP is like two stomach upgrades).
func _defense_power() -> float:
	var skin_hp := float(skin_data().mods.get("hp", 0))
	return _power("defense") + maxf(skin_hp, 0.0) / 10.0 * 0.06


# Everything maxed and in top form: HP x~2.9, damage x~1.9, throwing ~1.5x faster.
func enemy_hp_mult() -> float:
	return (1.0 + _power("attack")) * (1.0 + form * 0.5)


func enemy_damage_mult() -> float:
	return maxf(0.6, (1.0 + _defense_power()) * (1.0 + form * 0.4))


# Throw rate and impatience: mostly form, a little bit of power.
func enemy_aggression_mult() -> float:
	return clampf(1.0 + form * 0.6 + _power("attack") * 0.15, 0.75, 1.6)


# One number for the HUD: 1.0 is the game as designed.
func difficulty_rating() -> float:
	return enemy_hp_mult() * 0.5 + enemy_damage_mult() * 0.3 + enemy_aggression_mult() * 0.2


func difficulty_name() -> String:
	var r := difficulty_rating()
	if r < 0.95:
		return "Lakše"
	if r < 1.2:
		return "Normalno"
	if r < 1.5:
		return "Teško"
	if r < 1.9:
		return "Jako teško"
	return "Pakao"


func difficulty_color() -> Color:
	var r := clampf((difficulty_rating() - 0.9) / 1.1, 0.0, 1.0)
	return Color(0.55, 1.0, 0.5).lerp(Color(1.0, 0.85, 0.2), minf(r * 2.0, 1.0)).lerp(Color(1.0, 0.25, 0.2), maxf(r * 2.0 - 1.0, 0.0))


# Short text for the shop and the level intro, empty when the enemies are as designed.
func difficulty_text() -> String:
	var parts: Array[String] = []
	var hp := roundi((enemy_hp_mult() - 1.0) * 100.0)
	var dmg := roundi((enemy_damage_mult() - 1.0) * 100.0)
	var agg := roundi((enemy_aggression_mult() - 1.0) * 100.0)
	for pair in [[hp, "HP"], [dmg, "štete"], [agg, "brže bacaju"]]:
		if pair[0] != 0:
			parts.append("%+d%% %s" % pair)
	return "" if parts.is_empty() else "Težina: %s (%s)" % [difficulty_name(), ", ".join(parts)]


# Called by the Level when the queue (or the boss) is beaten.
func on_level_cleared(hp_fraction: float) -> void:
	if endless: # the same waves for everyone, see EndlessWaves.gd
		return
	var change := -0.05
	if hp_fraction >= 0.7:
		change = 0.15     # barely scratched: step it up
	elif hp_fraction >= 0.4:
		change = 0.07
	elif hp_fraction >= 0.2:
		change = 0.0
	form = clampf(form + change, FORM_MIN, FORM_MAX)


# Every run gets new shops, but retrying a level after dying gives you the same one again.
func map_seed() -> int:
	return hash([run_seed, current_level])


func is_last_level() -> bool:
	return not endless and current_level >= LEVEL_COUNT


# Every run starts from zero: no money, upgrades, skins or powers (unlocked levels and accessories stay).
func _reset_run() -> void:
	money = 0
	upgrades = {}
	owned_skins = ["maca"]
	skin = "maca"
	run_abilities = []
	form = 0.0
	run_seed = randi()
	music.start_over()
	endless = false
	kills = 0
	kills_record = false


func start_game() -> void:
	current_level = 1
	_reset_run()
	run_time = 0.0
	run_active = true
	run_official = true
	save_game()
	_change_scene(LEVEL_SCENE)


# Level select: a practice run from any level you have reached, with the powers and about the money
# you would have by then. It starts in the shop, so you can spend it.
func start_level(level: int) -> void:
	current_level = clampi(level, 1, mini(highest_level, LEVEL_COUNT))
	_reset_run()
	money = PRACTICE_MONEY[current_level - 1]
	for a in ABILITIES:
		if a.unlock_after < current_level:
			run_abilities.append(a.id)
	run_time = 0.0
	run_active = true
	run_official = false # practice: the timer runs but it can't set a record
	_change_scene(LEVEL_SCENE if current_level == 1 else SHOP_SCENE)


# Endless mode: wave after wave until they throw you out. Also starts from zero.
func start_endless() -> void:
	current_level = 1
	_reset_run()
	endless = true
	run_time = 0.0
	run_active = true
	run_official = false # no speedrun record here
	save_game()
	_change_scene(LEVEL_SCENE)


# One more knockout in endless mode. Returns true at the moment the old high score falls.
func add_kill() -> bool:
	kills += 1
	if kills <= best_kills:
		return false
	var just_now := not kills_record and best_kills > 0
	best_kills = kills
	best_wave = current_level
	kills_record = true
	return just_now


# The music and look for this level (endless waves go around levels 1-5).
func level_theme() -> int:
	return EndlessWaves.theme(current_level) if endless else current_level


# Closing the game in the middle of an endless run still keeps the high score.
func _exit_tree() -> void:
	if endless:
		save_game()


# Called by the Level when it starts.
func on_level_started() -> void:
	_level_start_money = money
	level_time = 0.0
	run_active = true


# After a won level: the shop, then the next level. After the last one: victory.
func next_level() -> void:
	if is_last_level():
		run_active = false
		last_run_time = run_time
		last_run_record = run_official and (best_time <= 0.0 or run_time < best_time)
		if last_run_record:
			best_time = run_time
		save_game()
		_change_scene(VICTORY_SCENE)
	else:
		var earned := ability_for_level(current_level)
		if not earned.is_empty() and not run_abilities.has(earned.id):
			run_abilities.append(earned.id)
		current_level += 1
		if not endless:
			highest_level = maxi(highest_level, current_level)
		save_game()
		_change_scene(SHOP_SCENE)


# From the shop.
func continue_to_level() -> void:
	_change_scene(LEVEL_SCENE)


func restart_level() -> void:
	if endless: # one life: back to wave 1
		start_endless()
		return
	money = _level_start_money # coins picked up in the failed attempt are lost
	form = clampf(form - 0.12, FORM_MIN, FORM_MAX) # you died: ease off a little
	_change_scene(LEVEL_SCENE)


func go_to_menu() -> void:
	if get_tree().current_scene and get_tree().current_scene.is_in_group("game_root"):
		money = _level_start_money # leaving a level halfway
	run_active = false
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


# --- skins ---
func skin_data(id: String = skin) -> Dictionary:
	for s in SKINS:
		if s.id == id:
			return s
	return SKINS[0]


func owns_skin(id: String) -> bool:
	return owned_skins.has(id)


func buy_skin(id: String) -> bool:
	if owns_skin(id) or not spend_money(int(skin_data(id).price)):
		return false
	owned_skins.append(id)
	skin = id
	save_game()
	return true


func select_skin(id: String) -> void:
	if owns_skin(id):
		skin = id
		save_game()


# --- accessories ---
func owns_accessory(id: String) -> bool:
	return owned_accessories.has(id)


func wears_accessory(id: String) -> bool:
	return worn_accessories.has(id)


# A new accessory goes on right away.
func buy_accessory(id: String) -> bool:
	for a in ACCESSORIES:
		if a.id == id and not owns_accessory(id) and spend_money(int(a.price)):
			owned_accessories.append(id)
			_put_on(id)
			save_game()
			return true
	return false


func toggle_accessory(id: String) -> void:
	if not owns_accessory(id):
		return
	if wears_accessory(id):
		worn_accessories.erase(id)
	else:
		_put_on(id)
	save_game()


# Takes off whatever was in the same place.
func _put_on(id: String) -> void:
	var slot := ""
	for a in ACCESSORIES:
		if a.id == id:
			slot = a.slot
	for a in ACCESSORIES:
		if a.slot == slot:
			worn_accessories.erase(a.id)
	worn_accessories.append(id)


# --- save file ---
func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "highest_level", highest_level)
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "upgrades", upgrades)
	cfg.set_value("progress", "owned_skins", owned_skins)
	cfg.set_value("progress", "skin", skin)
	cfg.set_value("progress", "owned_accessories", owned_accessories)
	cfg.set_value("progress", "worn_accessories", worn_accessories)
	cfg.set_value("progress", "best_time", best_time)
	cfg.set_value("progress", "best_kills", best_kills)
	cfg.set_value("progress", "best_wave", best_wave)
	settings.write(cfg)
	cfg.save(save_path)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	settings.read(cfg)
	highest_level = int(cfg.get_value("progress", "highest_level", 1))
	money = int(cfg.get_value("progress", "money", 0))
	upgrades = cfg.get_value("progress", "upgrades", {})
	owned_skins = cfg.get_value("progress", "owned_skins", ["maca"])
	skin = str(cfg.get_value("progress", "skin", "maca"))
	owned_accessories = cfg.get_value("progress", "owned_accessories", [])
	worn_accessories = cfg.get_value("progress", "worn_accessories", [])
	best_time = float(cfg.get_value("progress", "best_time", 0.0))
	best_kills = int(cfg.get_value("progress", "best_kills", 0))
	best_wave = int(cfg.get_value("progress", "best_wave", 0))
	if not owns_skin(skin):
		skin = "maca"


func _change_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(path)
