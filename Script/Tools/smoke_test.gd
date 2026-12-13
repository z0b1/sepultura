# smoke_test.gd
# Plays the game by itself and checks that nothing is broken. Run it after every bigger change:
#   godot --headless --fixed-fps 60 --path . res://Script/Tools/smoke_test.tscn
# Only some parts:  ... res://Script/Tools/smoke_test.tscn -- maps campaign
# Prints "ok" or "FAIL" for every check; the exit code is 1 if anything failed.
# It uses its own save file, so your progress is safe.
extends Node

const LevelGenerator := preload("res://Script/LevelGenerator.gd")
const SHOPPER_SCENE := preload("res://Scenes/Enemy_Shopper.tscn")
const ITEM_SCENE := preload("res://Scenes/Projectile_ShopItem.tscn")
const AccessoriesScript := preload("res://Script/Accessories.gd")

var _checks := 0
var _failed := 0
var _last_scene := 0 # instance id, so we notice when a level is replaced by another level
var _heard := {}     # names of the sounds that were played


# Stands in for the level in the walking test: shoppers only ask it for the map.
class FakeLevel extends Node2D:
	var map: ShopMap


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null # the test changes scenes, and must not be deleted with the first one
	GameState.save_path = "user://smoke_test.cfg"
	GameState.settings.values = GameState.settings.DEFAULTS.duplicate()
	GameState.sfx.played.connect(func(sound): _heard[sound] = true)
	_fresh_player()
	var tests := {
		"maps": _test_maps,
		"walking": _test_line_cutters,
		"campaign": _test_campaign,
		"controls": _test_controls,
		"boss": _test_boss,
		"accessories": _test_accessories,
		"practice": _test_practice,
		"endless": _test_endless,
		"details": _test_details,
		"settings": _test_settings,
		"save": _test_save,
		"sounds": _test_sounds,
	}
	var only := OS.get_cmdline_user_args()
	for test in tests:
		if only.is_empty() or test in only:
			print("\n", test)
			await tests[test].call()
	print("\n%s: %d checks, %d failed" % ["FAIL" if _failed > 0 else "PASS", _checks, _failed])
	DirAccess.remove_absolute(GameState.save_path)
	GameState.endless = false # so closing the game doesn't save again
	# stop everything first, or Godot complains that sounds were still playing
	get_tree().paused = false
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	GameState.music.queue_free()
	GameState.sfx.queue_free()
	await _physics(5)
	OS.delay_msec(400) # real time: the sound runs on its own clock, not on the fast-forwarded one
	await _physics(5)
	get_tree().quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------- tests
func _test_maps() -> void:
	var failed := 0
	for level in range(1, 6):
		GameState.endless = false
		GameState.current_level = level
		for i in 20:
			failed += int(not _makes_map(GameState.get_level_data(), i))
	_check(failed == 0, "campaign: 100 random shops (%d failed)" % failed)
	failed = 0
	GameState.endless = true
	for wave in range(1, 31):
		GameState.current_level = wave
		for i in 5:
			failed += int(not _makes_map(GameState.get_level_data(), i))
	_check(failed == 0, "endless: 150 random shops for waves 1-30 (%d failed)" % failed)
	GameState.endless = false


func _makes_map(data: LevelData, i: int) -> bool:
	var slots := data.queue_length + (0 if data.is_boss else 5)
	return not LevelGenerator.generate(i * 977 + 13, data.map_size, data.map_style, data.shelf_density, slots, 4).is_empty()


# People who cut into the line have to get to their place around the shelves.
func _test_line_cutters() -> void:
	var maps := 6
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			maps = int(arg)
	GameState.endless = false
	for level in range(1, 5):
		GameState.current_level = level
		var data := GameState.get_level_data()
		var total := 0
		var stuck := 0
		for i in maps:
			var fake := FakeLevel.new()
			add_child(fake)
			fake.map = ShopMap.new()
			fake.add_child(fake.map)
			fake.map.build_level(data, hash([i, level]))
			await _physics(2)
			var people: Array = []
			var last: int = fake.map.queue_slots.size() - 1
			for from in fake.map.spawn_points:
				for slot in [0, last / 3, last * 2 / 3, last]:
					var s := SHOPPER_SCENE.instantiate()
					s.setup(data, false)
					s.set_game_node_reference(fake)
					fake.add_child(s)
					s.global_position = from
					s.set_slot(slot, fake.map.queue_slots[slot])
					people.append(s)
			var walking := func(s) -> bool: return s.global_position.distance_to(s.slot_pos) > 5.0
			await _wait_for(func(): return not people.any(walking), 25.0)
			total += people.size()
			stuck += people.filter(walking).size()
			fake.queue_free()
			await _physics(1)
		_check(stuck == 0, "level %d: %d people cut in line on %d maps, %d got stuck" % [level, total, maps, stuck])


func _test_campaign() -> void:
	GameState.start_game()
	for n in range(1, 5):
		var level := await _scene("Level.gd")
		if level == null:
			return
		await _clear_level(level)
		_check(level.defeated_count == level.total_to_defeat, "level %d: all %d people knocked out" % [n, level.total_to_defeat])
		await _continue(level)
		var shop := await _scene("Shop.gd")
		if shop == null:
			return
		_check(GameState.has_ability(GameState.ability_for_level(n).id), "level %d gives the power '%s'" % [n, GameState.ability_for_level(n).name])
		if n == 1:
			await _test_buying(shop)
		shop._leave()
	_check(GameState.current_level == 5 and GameState.highest_level == 5, "level 5 reached and unlocked")
	var boss_level := await _scene("Level.gd")
	if boss_level == null:
		return
	await _clear_level(boss_level)
	await _continue(boss_level)
	var victory := await _scene("MainMenu.gd")
	_check(victory != null and victory.is_victory, "beating the boss leads to the victory screen")
	_check(GameState.best_time > 0.0, "best time saved (%s)" % GameState.format_time(GameState.best_time))


func _test_buying(shop: Node) -> void:
	GameState.money = 100
	var item: Dictionary = GameState.UPGRADES[0]
	shop._buy(item)
	_check(GameState.upgrade_level(item.id) == 1 and GameState.money == 100 - int(item.price), "shop: buying an upgrade")
	shop._skin_pressed("jagoda")
	_check(GameState.skin == "jagoda", "shop: buying a skin puts it on")
	shop._skin_pressed("maca")
	shop._accessory_pressed("kruna")
	_check(GameState.wears_accessory("kruna"), "shop: buying an accessory puts it on")
	GameState.money = 0
	shop._accessory_pressed("naocare")
	_check(not GameState.owns_accessory("naocare"), "shop: nothing without money")


# Every key does what it should. Level 5 from level select comes with all the powers.
func _test_controls() -> void:
	_fresh_player()
	GameState.highest_level = 5
	GameState.start_level(5)
	var shop := await _scene("Shop.gd")
	if shop == null:
		return
	GameState.add_upgrade("gitara")
	shop._leave()
	var level := await _scene("Level.gd")
	if level == null:
		return
	var player = level.player
	await _physics(5)
	_press("fire")
	await _physics(1)
	_check(player.ammo == player.mag_size - 1 and get_tree().get_nodes_in_group("player_projectiles").size() == 2, "left click throws (two cans with 'Dupla limenka')")
	_press("fire_heavy")
	await _physics(3)
	_check(player.heavy_cd > 0.0, "right click throws the shaken can")
	_press("reload")
	_check(player.reload_cd > 0.0, "R opens a new six-pack")
	await _seconds(player.reload_time + 0.1)
	_check(player.ammo == player.mag_size, "...and it's full again")
	_press("ability_dash")
	_check(player.dash_charges == 1 and player.invuln_timer > 0.0, "Space dashes ('Drugi vetar' leaves one more)")
	_press("ability_burp")
	_check(player.burp_cd > 0.0, "E burps")
	_press("ability_rakija")
	_check(player.rage_timer > 0.0, "Q drinks rakija")


func _test_boss() -> void:
	_fresh_player()
	GameState.highest_level = 5
	GameState.start_level(5)
	var shop := await _scene("Shop.gd")
	if shop == null:
		return
	shop._leave()
	var level := await _scene("Level.gd")
	if level == null:
		return
	var player = level.player
	var boss = level.boss
	await _wait_for(func(): return boss.active, 5.0)
	_check(boss.active, "the cashier jumps over the counter")
	_test_laser(level)
	player.shake = 0.0
	boss._do_shove()
	_check(player.shake >= 5.0, "her shove shakes the screen")
	# something is already flying at you when she goes down
	player.shield_hits = 0
	player.invuln_timer = 0.0
	var item := ITEM_SCENE.instantiate()
	item.direction = Vector2.LEFT
	item.damage = 9999
	item.position = player.position + Vector2(120, 0)
	level.entities.add_child(item)
	boss.take_damage(99999)
	await _seconds(1.4)
	_check(player.current_hp > 0, "nothing kills you after she is beaten")
	await _continue(level)
	await _scene("MainMenu.gd")


# The laser hits in the open and stops at shelves.
func _test_laser(level: Node) -> void:
	var player = level.player
	var boss = level.boss
	boss._beam_cd = 0.0
	boss._update_beam(0.0)
	boss._beam_state = 0
	var map: ShopMap = level.map
	for cell in map.get_used_cells():
		# floor, floor, floor, shelf, shelf, floor in one row
		var row := range(-3, 3).map(func(x): return map.map_to_local(cell + Vector2i(x, 0)))
		if [0, 1, 2, 5].any(func(i): return not map.is_floor(row[i])) or map.is_floor(row[3]) or map.is_floor(row[4]):
			continue
		var damage := func(dir: Vector2, player_pos: Vector2) -> int:
			player.shield_hits = 0
			player.invuln_timer = 0.0
			player.current_hp = player.max_hp
			boss.global_position = row[2]
			player.global_position = player_pos
			boss._beam_dir = dir
			boss._aim_beam()
			boss._fire_beam()
			return player.max_hp - player.current_hp
		_check(damage.call(Vector2.LEFT, row[0]) > 0, "her laser hits you in the open")
		_check(damage.call(Vector2.RIGHT, row[5]) == 0, "...but not behind a shelf")
		player.current_hp = player.max_hp
		return
	_check(false, "a shelf to test the laser on")


# Every accessory has a picture and a place on every character, and you wear one thing per place.
func _test_accessories() -> void:
	_fresh_player()
	var mistakes: Array[String] = []
	for a in GameState.ACCESSORIES:
		var picture: Texture2D = load(a.icon) if ResourceLoader.exists(a.icon) else null
		if picture == null or not Rect2(Vector2.ZERO, picture.get_size()).encloses(a.region):
			mistakes.append("%s: picture or region" % a.id)
		if not GameState.ACCESSORY_SLOTS.has(a.slot) or a.slot not in AccessoriesScript.DRAW_ORDER:
			mistakes.append("%s: unknown slot" % a.id)
		for look in AccessoriesScript.LOOKS:
			var behind: bool = look == "maca_back" and a.slot == "face" # you can't see a face from behind
			if AccessoriesScript.LOOKS[look].has(a.id) == behind:
				mistakes.append("%s: place on %s" % [a.id, look])
	_check(mistakes.is_empty(), "%d accessories fit on %d looks %s" % [GameState.ACCESSORIES.size(), AccessoriesScript.LOOKS.size(), mistakes if mistakes else ""])

	GameState.money = 1000
	for a in GameState.ACCESSORIES:
		GameState.buy_accessory(a.id)
	var slots := {}
	for a in GameState.ACCESSORIES:
		if GameState.wears_accessory(a.id):
			slots[a.slot] = slots.get(a.slot, 0) + 1
	_check(GameState.owned_accessories.size() == GameState.ACCESSORIES.size() and slots.values().max() == 1, "you can own them all, but wear one per place")
	GameState.toggle_accessory("kruna")
	_check(GameState.wears_accessory("kruna") and not GameState.wears_accessory("dedamrazova_kapa"), "a new hat takes off the old one")
	GameState.toggle_accessory("kruna")
	_check(not GameState.wears_accessory("kruna") and GameState.owns_accessory("kruna"), "...and you can take it off")


func _test_practice() -> void:
	_fresh_player()
	GameState.highest_level = 4
	GameState.start_level(4)
	var shop := await _scene("Shop.gd")
	_check(shop != null and GameState.money > 0, "level select: starts in the shop with some pare (%d)" % GameState.money)
	_check(GameState.has_ability("burp") and GameState.has_ability("double") and GameState.has_ability("dash") and not GameState.has_ability("rakija"),
		"level select: level 4 comes with the powers from levels 1-3")
	GameState.start_level(1)
	var level := await _scene("Level.gd")
	_check(level != null and GameState.money == 0 and GameState.run_abilities.is_empty(), "level select: level 1 starts from zero")


func _test_endless() -> void:
	_fresh_player()
	GameState.start_endless()
	var expected := 0
	for wave in range(1, 7):
		var level := await _scene("Level.gd")
		if level == null:
			return
		await _clear_level(level)
		if level.data.is_boss:
			expected = GameState.kills # she calls for help, so it's never the same number
			_check(not level.level_done and level.queue_cleared, "wave %d: time to pick up the money after the cashier" % wave)
		else:
			expected += level.total_to_defeat
			_check(GameState.kills == expected, "wave %d: %d knockouts counted" % [wave, GameState.kills])
		await _continue(level)
		var shop := await _scene("Shop.gd")
		if shop == null:
			return
		if wave == 1:
			_press("ui_accept")
			await _seconds(0.3)
			_check(get_tree().current_scene == shop, "a second press of Space doesn't skip the shop")
			shop._time_left = 1.5
		else:
			shop._leave()
	_check(GameState.form == 0.0, "endless is the same for everyone (form stays 0)")
	_check(GameState.highest_level == 1, "endless doesn't unlock campaign levels")
	var last := await _scene("Level.gd")
	_check(GameState.current_level == 7, "the shop closes by itself and the waves go on")
	# thrown out: the score has to stay on the screen for a moment
	last.player.shield_hits = 0
	last.player.invuln_timer = 0.0
	last.player.take_damage(99999)
	await _wait_for(func(): return get_tree().paused, 3.0)
	var kills := GameState.kills
	await _seconds(0.1)
	_press("ui_accept")
	await _seconds(0.3)
	_check(is_instance_valid(last) and get_tree().paused, "Space doesn't skip the game over screen")
	await _seconds(1.2)
	_press("ui_accept")
	var again := await _scene("Level.gd")
	_check(again != null and GameState.current_level == 1 and GameState.kills == 0, "'Probaj ponovo' starts from wave 1")
	_check(GameState.best_kills == kills, "high score kept (%d)" % kills)


# Small things that used to be broken.
func _test_details() -> void:
	_fresh_player()
	GameState.owned_accessories = ["kruna"]
	GameState.worn_accessories = ["kruna"]
	GameState.start_game()
	GameState.upgrades = {"ruka": 2}
	var level := await _scene("Level.gd")
	if level == null:
		return
	var player = level.player
	_check(GameState.wears_accessory("kruna") and player._accessories.get_child_count() == 1, "accessories stay on in a new run")
	_check(player.mag_size == 8 and player.ammo == 8, "'Brza ruka' adds cans to the six-pack")

	player.current_hp = player.max_hp - 30
	level.spawn_pickup(player.global_position, "pivo")
	var before: int = player.current_hp
	await _wait_for(func(): return player.current_hp != before, 2.0)
	_check(_floating_text(level, "+%d HP" % (player.current_hp - before)), "beer says how much it heals (%d)" % (player.current_hp - before))

	for key in [KEY_V, KEY_U, KEY_C, KEY_I, KEY_C]:
		_type(key)
	_check(is_instance_valid(level._vip), "V-U-C-I-C calls the VIP")
	if is_instance_valid(level._vip):
		level._vip.free()
	for key in [KEY_V, KEY_U, KEY_C, KEY_I, KEY_C]:
		_type(key)
	_check(not is_instance_valid(level._vip), "...but only once per level")

	var close := 0
	for i in 20:
		player.global_position = level.map.spawn_points.pick_random()
		var known := get_tree().get_nodes_in_group("enemies")
		level.reinforcements_spawned = 0
		level._spawn_reinforcement()
		for e in get_tree().get_nodes_in_group("enemies"):
			if e not in known and e.global_position.distance_to(player.global_position) < 150.0:
				close += 1
	_check(close == 0, "nobody appears right on top of you (%d of 20)" % close)

	player.global_position = level.map.player_start
	player.add_shield(99)
	await _wait_for(func(): return _heard.has("lunge") and _heard.has("block"), 15.0)
	_check(_heard.has("lunge") and _heard.has("block"), "angry people come and attack, the bag blocks it")

	GameState.form = 0.6
	GameState.upgrades = {"stomak": 5}
	var harder := GameState.get_level_data()
	GameState.form = 0.0
	GameState.upgrades = {}
	var normal := GameState.get_level_data()
	_check(harder.melee_damage > normal.melee_damage, "punches get stronger with the difficulty too (%d -> %d)" % [normal.melee_damage, harder.melee_damage])


func _test_settings() -> void:
	_fresh_player()
	var settings: Node = GameState.settings
	settings.change("music", 5)
	settings.change("sfx", 0)
	settings.change("shake", false)
	_check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) < -10.0 and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),
		"the volume changes, 0 is silent")
	settings.values = settings.DEFAULTS.duplicate()
	GameState.load_game()
	_check(settings.values.music == 5 and settings.values.sfx == 0 and settings.values.shake == false, "settings come back after a restart")
	for setting in settings.DEFAULTS:
		settings.change(setting, settings.DEFAULTS[setting])

	GameState.go_to_menu()
	var menu := await _scene("MainMenu.gd")
	if menu == null:
		return
	_button(menu, "Podešavanja").pressed.emit()
	var panel := _find(menu, "SettingsPanel.gd")
	_check(panel.visible and not menu.get_node("Center/VBox").visible, "settings open in the main menu")
	_press("ui_cancel")
	_check(not panel.visible and menu.get_node("Center/VBox").visible, "ESC goes back to the menu")

	GameState.start_game()
	var level := await _scene("Level.gd")
	if level == null:
		return
	_press("ui_cancel")
	_check(get_tree().paused and level.pause_menu.visible, "ESC pauses the game")
	_button(level.pause_menu, "Podešavanja").pressed.emit()
	panel = _find(level.pause_menu, "SettingsPanel.gd")
	_press("ui_cancel")
	_check(not panel.visible and get_tree().paused, "ESC in the settings goes back to the pause menu")
	_press("ui_cancel")
	_check(not get_tree().paused, "ESC again goes back to the game")


# Every sound the code asks for exists, and (when all the tests run) every sound was really played.
func _test_sounds() -> void:
	var known: Dictionary = GameState.sfx.SOUNDS
	for sound in known:
		if GameState.sfx.file_of(sound) == "":
			_check(false, "there is no file for the sound '%s'" % sound)
	var asked := RegEx.create_from_string('sfx\\.play\\((.*)\\)')
	var quoted := RegEx.create_from_string('"(\\w+)"(?! else| ==)')
	for file in DirAccess.get_files_at("res://Script"):
		if file.ends_with(".gd"):
			for line in asked.search_all(FileAccess.get_file_as_string("res://Script/" + file)):
				for found in quoted.search_all(line.get_string(1).replace('kind == "pare"', "")):
					if not known.has(found.get_string(1)):
						_check(false, "%s plays '%s', which doesn't exist" % [file, found.get_string(1)])
	if OS.get_cmdline_user_args().is_empty():
		var silent := known.keys().filter(func(s): return not _heard.has(s))
		_check(silent.is_empty(), "all %d sounds were played %s" % [known.size(), silent if silent else ""])


func _test_save() -> void:
	_fresh_player()
	GameState.highest_level = 3
	GameState.best_kills = 77
	GameState.best_wave = 8
	GameState.best_time = 123.4
	GameState.save_game()
	_fresh_player()
	GameState.load_game()
	_check(GameState.highest_level == 3 and GameState.best_kills == 77 and GameState.best_wave == 8 and is_equal_approx(GameState.best_time, 123.4),
		"progress and records come back after a restart")


# ---------------------------------------------------------------- helpers
func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  ok    " if ok else "  FAIL  ", what)


# As if the game was started for the first time.
func _fresh_player() -> void:
	if get_tree().current_scene:
		_last_scene = get_tree().current_scene.get_instance_id()
	seed(1) # the same random shops every time
	GameState._reset_run()
	GameState.owned_accessories = []
	GameState.worn_accessories = []
	GameState.highest_level = 1
	GameState.best_kills = 0
	GameState.best_wave = 0
	GameState.best_time = 0.0
	GameState.current_level = 1


func _seconds(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _physics(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _wait_for(condition: Callable, timeout: float) -> bool:
	for i in int(timeout * 60.0):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


# Waits until the game is in a new scene with this script.
func _scene(script: String) -> Node:
	var found := func() -> bool:
		var s := get_tree().current_scene
		return s != null and s.get_instance_id() != _last_scene and s.is_node_ready() \
			and s.get_script() != null and s.get_script().resource_path.ends_with("/" + script)
	if not await _wait_for(found, 5.0):
		_check(false, "the game should have opened " + script)
		return null
	_last_scene = get_tree().current_scene.get_instance_id()
	return get_tree().current_scene


# Knocks out everybody, then walks to the till if that's how the level ends.
func _clear_level(level: Node) -> void:
	level.player.shield_hits = 99999
	for i in 60 * 60:
		for e in get_tree().get_nodes_in_group("enemies"):
			if e == level.boss:
				if e.active:
					e.take_damage(int(e.max_hp / 4.0) + 1)
			elif e.has_method("get_angry") and e.is_alive():
				e.take_damage(99999)
		if level.queue_cleared or level.level_done:
			return
		await get_tree().physics_frame


# Walks to the till and presses Space on the "level done" card.
func _continue(level: Node) -> void:
	if level.queue_cleared and not level.level_done:
		await _physics(3)
		level.player.global_position = level.checkout_area.global_position
	for i in 6 * 60:
		if level.awaiting_continue:
			break
		await get_tree().physics_frame
	_press("throw")


func _press(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		get_tree().root.push_input(ev)


func _type(key: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.pressed = down
		get_tree().root.push_input(ev)


func _button(parent: Node, text: String) -> Button:
	for b in parent.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	_check(false, "a button '%s'" % text)
	return null


func _find(parent: Node, script: String) -> Node:
	for n in parent.find_children("*", "", true, false):
		if n.get_script() and n.get_script().resource_path.ends_with("/" + script):
			return n
	return null


func _floating_text(level: Node, text: String) -> bool:
	for c in level.get_children():
		if c is Label and c.text == text:
			return true
	return false
