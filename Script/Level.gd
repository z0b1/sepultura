# Level.gd
# Runs one level. It reads its settings from GameState.get_level_data().
# Goal for levels 1-4: knock out everyone in the queue, then walk up to the till to buy your beer.
# Level 5: beat the cashier.
# Endless mode runs here too: every wave is one level made by EndlessWaves.gd.
extends Node2D

const PLAYER_SCENE := preload("res://Scenes/Player_Drunk.tscn")
const SHOPPER_SCENE := preload("res://Scenes/Enemy_Shopper.tscn")
const CASHIER_SCENE := preload("res://Scenes/Cashier.tscn")
const BOSS_SCENE := preload("res://Scenes/Boss_Cashier.tscn")
const GAME_OVER_SCENE := preload("res://Scenes/GameOverScreen.tscn")
const PICKUP_SCENE := preload("res://Scenes/Pickup.tscn")
const EndlessWaves := preload("res://Script/EndlessWaves.gd")
const PickupScript := preload("res://Script/Pickup.gd")
const MIN_SPAWN_DISTANCE := 200.0 # new people don't walk in right next to you

@export_range(0.0, 1.0) var coin_chance: float = 0.7   # chance a knocked-out shopper drops pare
@export_range(0.0, 1.0) var drop_chance: float = 0.18

@onready var map: ShopMap = $ShopMap
@onready var entities: Node2D = $Entities
@onready var hud = $HUD
@onready var pause_menu = $Layer_PauseMenu/PauseMenu

var data: LevelData
var player: CharacterBody2D
var cashier: Node2D
var boss: CharacterBody2D
var checkout_area: Area2D

var queue_members: Array = []   # shoppers still standing in line, ordered from the till
var total_to_defeat := 0
var defeated_count := 0
var reinforcements_spawned := 0
var queue_cleared := false
var level_done := false
var awaiting_continue := false

# Easter egg (see Easter_VIP.gd)
const VIP_SCENE := preload("res://Scenes/Easter_VIP.tscn")
const VIP_CODE := [KEY_V, KEY_U, KEY_C, KEY_I, KEY_C]
@export_range(0.0, 1.0) var vip_chance: float = 0.2
var _vip: Node2D
var _vip_came := false # once per level, or you could call him again and again for his money
var _code_pos := 0
var _reinforce_timer: Timer


func _ready() -> void:
	add_to_group("game_root")
	data = GameState.get_level_data()
	GameState.music.play_level(GameState.level_theme())
	GameState.on_level_started()
	map.build_level(data, GameState.map_seed())

	# player
	player = PLAYER_SCENE.instantiate()
	player.global_position = map.player_start
	entities.add_child(player)
	player.set_camera_limits(map.map_rect)
	player.health_changed.connect(hud.set_health)
	player.died.connect(_on_player_died)
	player.combo_changed.connect(hud.set_combo)
	hud.set_health(player.current_hp, player.max_hp)
	hud.set_player(player)

	# cashier / boss
	if data.is_boss:
		boss = BOSS_SCENE.instantiate()
		boss.max_hp = data.boss_hp # already scaled by GameState (dynamic difficulty)
		var dmg_mult := GameState.enemy_damage_mult()
		if GameState.endless:
			dmg_mult *= EndlessWaves.damage_mult(GameState.current_level - 4) # the first one hits as in level 5
		boss.item_damage = roundi(boss.item_damage * dmg_mult)
		boss.beam_damage = roundi(boss.beam_damage * dmg_mult)
		boss.contact_damage = roundi(boss.contact_damage * dmg_mult)
		boss.charge_damage = roundi(boss.charge_damage * dmg_mult)
		boss.global_position = map.cashier_pos
		entities.add_child(boss)
		boss.set_target(player)
		boss.set_game_node_reference(self)
		boss.health_changed.connect(hud.set_boss_health)
		boss.defeated.connect(_on_boss_defeated)
		boss.request_shopper.connect(_spawn_reinforcement)
		hud.show_boss_bar(true)
		get_tree().create_timer(1.5).timeout.connect(boss.start_fight)
	else:
		cashier = CASHIER_SCENE.instantiate()
		cashier.global_position = map.cashier_pos
		entities.add_child(cashier)

	# the queue
	var count := mini(data.queue_length, map.queue_slots.size())
	var chasers := roundi(count * data.chaser_ratio)
	var chaser_indices := range(count)
	chaser_indices.shuffle()
	chaser_indices = chaser_indices.slice(0, chasers)
	for i in count:
		var s := _make_shopper(i in chaser_indices)
		s.global_position = map.queue_slots[i]
		queue_members.append(s)
	_reassign_slots()

	total_to_defeat = count + data.reinforcement_max
	if data.reinforcement_interval > 0.0 and data.reinforcement_max > 0:
		_reinforce_timer = Timer.new()
		_reinforce_timer.wait_time = data.reinforcement_interval
		_reinforce_timer.timeout.connect(_spawn_reinforcement)
		add_child(_reinforce_timer)
		_reinforce_timer.start()

	_make_checkout_area()
	if not data.is_boss and randf() < vip_chance:
		get_tree().create_timer(randf_range(18.0, 40.0), false).timeout.connect(_spawn_vip)

	if GameState.endless:
		hud.set_wave(GameState.current_level, data.level_title)
	else:
		hud.set_level(GameState.current_level, GameState.LEVEL_COUNT, data.level_title)
	hud.set_item_hint(data.throw_item_name)
	hud.set_item_icon(data.throw_item_texture)
	_update_queue_hud()
	hud.set_controls_text(_controls_text())
	var intro := data.level_title + "\n" + data.intro_text
	if GameState.endless:
		intro = "TALAS %d" % GameState.current_level
		if data.is_boss:
			intro += " · KASIRKA!"
		elif GameState.current_level == 1:
			intro += "\nObori ih što više. Nema kraja, imaš jedan život."
	var fresh := GameState.ability_for_level(GameState.current_level - 1)
	if not fresh.is_empty() and GameState.has_ability(fresh.id):
		var key_text: String = (" [" + fresh.key + "]") if fresh.key != "" else ""
		intro += "\nNOVA MOĆ: %s%s" % [fresh.name, key_text]
	hud.show_intro(intro)


# Bottom-of-screen hint, including the powers unlocked so far.
func _controls_text() -> String:
	var t := "WASD kretanje  ·  LEVI KLIK baci  ·  R puni  ·  DESNI KLIK mućkana  ·  SPACE trk"
	for a in GameState.ABILITIES:
		if GameState.has_ability(a.id) and a.key != "":
			t += "  ·  %s %s" % [a.key, a.name.to_lower()]
	return t + "  ·  ESC pauza"


# --- shoppers & queue ---
func _make_shopper(chaser: bool) -> Node:
	var s := SHOPPER_SCENE.instantiate()
	s.setup(data, chaser)
	s.set_target(player)
	s.set_game_node_reference(self)
	s.died.connect(_on_shopper_died)
	s.left_queue.connect(_on_shopper_left_queue)
	entities.add_child(s)
	return s


# Everyone moves up to fill the gaps: "red se pomera".
func _reassign_slots() -> void:
	var members := queue_members.duplicate() # people can leave the line while we go through it
	for i in members.size():
		var s = members[i]
		if i < map.queue_slots.size():
			s.set_slot(i, map.queue_slots[i])
		elif s.has_method("get_angry"):
			s.is_chaser = true
			s.get_angry()


func _on_shopper_left_queue(s) -> void:
	queue_members.erase(s)
	_reassign_slots()


func _on_shopper_died(s) -> void:
	if randf() < drop_chance:
		spawn_pickup(s.global_position)
	if randf() < coin_chance:
		spawn_coins(s.global_position, randi_range(1, 2))
	queue_members.erase(s)
	_reassign_slots()
	defeated_count += 1
	_update_queue_hud()
	if data.is_boss:
		return
	if defeated_count >= total_to_defeat:
		_on_queue_cleared()
	elif _alive_shoppers() == 0 and reinforcements_spawned < data.reinforcement_max:
		_spawn_reinforcement.call_deferred() # don't make the player wait for the timer (deferred: we may be inside a physics callback)


func _alive_shoppers() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("get_angry") and e.is_alive():
			n += 1
	return n


# Someone cuts into the line (reinforcements). In the boss level the cashier calls them in.
func _spawn_reinforcement() -> void:
	if level_done or not is_inside_tree() or map.spawn_points.is_empty():
		return
	if not data.is_boss:
		if GameState.endless and _alive_shoppers() >= EndlessWaves.MAX_ALIVE:
			return # the timer tries again
		if reinforcements_spawned >= data.reinforcement_max:
			if _reinforce_timer:
				_reinforce_timer.stop()
			return
		reinforcements_spawned += 1
	elif _alive_shoppers() >= 3:
		return
	elif GameState.endless:
		if reinforcements_spawned >= data.reinforcement_max:
			return
		reinforcements_spawned += 1
	# half of them cut into the line, the other half (and everyone in the boss fight) come straight for you
	var rusher := data.is_boss or randf() < 0.5
	var s := _make_shopper(rusher)
	s.global_position = _pick_entrance()
	s.modulate.a = 0.0
	s.create_tween().tween_property(s, "modulate:a", 1.0, 0.3)
	GameState.sfx.play("door")
	if rusher:
		s.get_angry()
	else:
		queue_members.append(s)
		_reassign_slots()
		spawn_floating_text(s.global_position + Vector2(0, -34), "Samo jedno pitanje!", Color(1, 0.8, 0.4))
	_update_queue_hud()


# An entrance that isn't right next to the player (or the farthest one, if they all are).
func _pick_entrance() -> Vector2:
	var far: Array[Vector2] = []
	var farthest := map.spawn_points[0]
	for p in map.spawn_points:
		if p.distance_to(player.global_position) >= MIN_SPAWN_DISTANCE:
			far.append(p)
		if p.distance_to(player.global_position) > farthest.distance_to(player.global_position):
			farthest = p
	return farthest if far.is_empty() else far.pick_random()


func alert_shoppers_near(pos: Vector2, radius: float) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("get_angry") and e.global_position.distance_to(pos) <= radius:
			e.get_angry()


func _update_queue_hud() -> void:
	if data.is_boss:
		hud.set_queue_text("Kasirka je poludela!")
	else:
		hud.set_queue_text("U redu: %d" % maxi(0, total_to_defeat - defeated_count))


func spawn_pickup(pos: Vector2, kind: String = "") -> void:
	var p := PICKUP_SCENE.instantiate()
	p.kind = kind if kind != "" else PickupScript.random_kind()
	p.global_position = pos
	entities.add_child.call_deferred(p)


func _process(_delta: float) -> void:
	hud.set_money(GameState.money)


# Drops `count` coins scattered a little around `pos`.
func spawn_coins(pos: Vector2, count: int, value: int = 1) -> void:
	for i in count:
		var c := PICKUP_SCENE.instantiate()
		c.kind = "pare"
		c.value = value
		c.global_position = pos + Vector2(randf_range(-14, 14), randf_range(-10, 10))
		entities.add_child.call_deferred(c)


# --- checkout ---
func _make_checkout_area() -> void:
	checkout_area = Area2D.new()
	checkout_area.collision_layer = 0
	checkout_area.collision_mask = 1 # player
	checkout_area.monitoring = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(48, 40)
	shape.shape = rect
	checkout_area.add_child(shape)
	checkout_area.global_position = map.queue_slots[0] if not map.queue_slots.is_empty() else map.cashier_pos + Vector2(0, 64)
	checkout_area.body_entered.connect(_on_checkout_entered)
	add_child(checkout_area)
	checkout_area.visible = false
	checkout_area.draw.connect(func():
		checkout_area.draw_rect(Rect2(-24, -20, 48, 40), Color(0.3, 1, 0.3, 0.35))
		checkout_area.draw_rect(Rect2(-24, -20, 48, 40), Color(0.3, 1, 0.3, 0.9), false, 2.0)
	)


func _on_queue_cleared(message := "RED JE PRAZAN! Idi na kasu!") -> void:
	if queue_cleared:
		return
	queue_cleared = true
	if cashier:
		cashier.call_next()
	checkout_area.visible = true
	checkout_area.queue_redraw()
	checkout_area.set_deferred("monitoring", true)
	hud.flash_message(message)
	GameState.sfx.play("cleared")


func _on_checkout_entered(body: Node) -> void:
	if body == player and queue_cleared and not level_done:
		_complete_level("Talas %d gotov!" % GameState.current_level if GameState.endless else "Kupio si pivo!")


func _on_boss_defeated() -> void:
	_count_kill()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("get_angry") and e.is_alive():
			e.take_damage(9999)
	_clear_thrown_items() # nothing may kill you after you have won
	hud.show_boss_bar(false)
	hud.set_queue_text("Kasirka je pala!")
	if GameState.endless: # walk to the till like after any other wave, so there is time for her money
		_on_queue_cleared("KASIRKA JE PALA!\nPokupi pare i idi na kasu.")
	else:
		get_tree().create_timer(1.5).timeout.connect(_complete_level.bind("Konačno... PIVO!"))


func _clear_thrown_items() -> void:
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		p.queue_free()


func _complete_level(text: String) -> void:
	if level_done:
		return
	level_done = true
	if _reinforce_timer:
		_reinforce_timer.stop()
	player.controls_enabled = false
	_clear_thrown_items()
	GameState.sfx.play("win")
	GameState.music.duck(1.4)
	var unlock := GameState.ability_for_level(GameState.current_level)
	var unlock_text := ""
	if not unlock.is_empty():
		var key_text: String = (" [" + unlock.key + "]") if unlock.key != "" else ""
		unlock_text = "NOVA SPOSOBNOST: %s%s\n%s" % [unlock.name, key_text, unlock.desc]
	var before := GameState.difficulty_name()
	GameState.on_level_cleared(float(player.current_hp) / float(player.max_hp))
	var stats := "Nivo za %s   ·   ukupno %s" % [GameState.format_time(GameState.level_time), GameState.format_time(GameState.run_time)]
	if GameState.endless:
		stats = "Ubijeno: %d   ·   rekord: %d" % [GameState.kills, GameState.best_kills]
	elif not GameState.is_last_level() and GameState.difficulty_name() != before:
		stats += "\nIgraš dobro, sledeći nivo: %s" % GameState.difficulty_name() if GameState.form > 0.0 \
			else "\nSledeći nivo malo lakši"
	hud.show_level_complete(text, GameState.is_last_level(), unlock_text, stats)
	get_tree().create_timer(0.9).timeout.connect(func(): awaiting_continue = true)


func _spawn_vip() -> void:
	if _vip_came or level_done or data.is_boss or map.queue_slots.is_empty():
		return
	_vip_came = true
	var till: Vector2 = map.queue_slots[0] + Vector2(32, 0)
	if not map.is_floor(till):
		till = map.queue_slots[0]
	var from: Vector2 = map.spawn_points.pick_random() if not map.spawn_points.is_empty() else map.player_start
	_vip = VIP_SCENE.instantiate()
	entities.add_child(_vip)
	_vip.start(self, from, till)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_code_pos = _code_pos + 1 if event.physical_keycode == VIP_CODE[_code_pos] else (1 if event.physical_keycode == VIP_CODE[0] else 0)
		if _code_pos >= VIP_CODE.size():
			_code_pos = 0
			_spawn_vip()
	if event.is_action_pressed("ui_cancel"):
		if pause_menu.visible:
			pause_menu.hide_pause_menu()
		elif not get_tree().paused and not level_done:
			pause_menu.show_pause_menu()
	elif awaiting_continue and event.is_action_pressed("throw"):
		awaiting_continue = false
		GameState.next_level()


# --- helpers used by the shoppers and the boss ---
func notify_enemy_destroyed() -> void:
	_count_kill()
	if is_instance_valid(player):
		player.on_kill()


# Endless mode score. Cans still in the air after you are thrown out don't count.
func _count_kill() -> void:
	if GameState.endless and not level_done and GameState.add_kill():
		hud.flash_message("NOVI REKORD!", 1.6)


func spawn_floating_text(pos: Vector2, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.modulate = color
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.z_index = 50
	add_child(label)
	label.reset_size()
	label.global_position = pos - Vector2(label.size.x / 2.0, 0)
	var t := label.create_tween()
	t.set_parallel(true)
	t.tween_property(label, "global_position:y", label.global_position.y - 26.0, 1.0)
	t.tween_property(label, "modulate:a", 0.0, 1.0).set_delay(0.4)
	t.chain().tween_callback(label.queue_free)


func _on_player_died() -> void:
	if level_done:
		return
	level_done = true
	GameState.sfx.play("game_over")
	GameState.music.duck(1.8)
	if GameState.endless:
		GameState.save_game() # high score
	if _reinforce_timer:
		_reinforce_timer.stop()
	get_tree().create_timer(0.8).timeout.connect(func():
		add_child(GAME_OVER_SCENE.instantiate())
		get_tree().paused = true
	)
