# Player_Drunk.gd
# The drunk guy, twin-stick style:
#   WASD          run
#   mouse         aim
#   left click    throw a can (one per click, no holding)
#   right click   shaken can: flies to the cursor and explodes
#   Space/Shift   dash: nothing can hit you, and you knock over whoever is in the way
#
# Every knockout builds a combo: the higher it is, the faster you throw. Each one also heals a little.
#
# Abilities unlock as you clear levels (see GameState.ABILITIES):
#   after level 1: Burp (E)      a shockwave that knocks back everyone near you
#   after level 2: Double can    (passive) every throw sends out 2 cans
#   after level 3: Second wind   (passive) two dashes in a row
#   after level 4: Rakija (Q)    +HP and a few seconds of double damage
#
# Items (Pickup.gd): pivo (HP), šestopak (extra cans), kafa (speed), kesa (blocks hits).
extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal died
signal combo_changed(count: int)

@export var base_speed: float = 270.0
@export var acceleration: float = 2600.0
@export var friction: float = 2200.0
@export var max_hp: int = 50
@export var can_scene: PackedScene = preload("res://Scenes/Projectile_BeerCan.tscn")

@export_group("Throw")
@export var fire_interval: float = 0.16   # minimum time between clicks
@export var mag_size: int = 6             # one šestopak, then you have to open a new one
@export var reload_time: float = 1.3      # R reloads early
@export var can_speed: float = 760.0
@export var can_range: float = 620.0
@export var can_damage: int = 7
@export var multi_can_spread_deg: float = 5.0

@export_group("Shaken can")
@export var heavy_cooldown: float = 3.5
@export var heavy_speed: float = 620.0
@export var heavy_range: float = 460.0
@export var heavy_damage: int = 24
@export var heavy_radius: float = 80.0

@export_group("Dash")
@export var dash_recharge: float = 1.5
@export var dash_speed: float = 760.0
@export var dash_time: float = 0.16
@export var dash_damage: int = 10

@export_group("Combo")
@export var combo_time: float = 2.5            # time you have for the next knockout
@export var combo_fire_bonus: float = 0.06     # throw speed per combo step
@export var combo_fire_bonus_max: float = 0.3
@export var heal_per_kill: int = 0   # no free healing: dodge instead (dash makes you invulnerable)

@export_group("Abilities")
@export var burp_cooldown: float = 7.0
@export var burp_radius: float = 120.0
@export var burp_damage: int = 8
@export var burp_force: float = 450.0
@export var rakija_cooldown: float = 35.0
@export var rakija_heal: int = 15
@export var rakija_rage_time: float = 6.0

# Maca sprites (side view, so we swap textures by direction instead of rotating)
const GuitarScript := preload("res://Script/Guitar.gd")
const AccessoriesScript := preload("res://Script/Accessories.gd")
const TEX_LEFT := preload("res://Assets/Images/Player/maca1.png")
const TEX_RIGHT := preload("res://Assets/Images/Player/maca2.png")
const TEX_BACK := preload("res://Assets/Images/Player/maca3.png")
const TEX_FRONT_BEER := preload("res://Assets/Images/Player/macaSaPivom.png")

@onready var body_pivot: Node2D = $Body
@onready var player_sprite: Sprite2D = $Body/PlayerSprite
@onready var camera: Camera2D = $Camera

var current_hp: int
var facing := Vector2.UP
var aim_dir := Vector2.UP
var move_velocity := Vector2.ZERO
var fire_cd := 0.0
var _fire_queued := false   # a click that came in during the cooldown fires as soon as it ends
var _heavy_queued := false
var ammo := 6
var reload_cd := 0.0        # > 0 while opening a new šestopak
var heavy_cd := 0.0
var combo := 0
var combo_timer := 0.0
var shake := 0.0
var knockback_velocity := Vector2.ZERO
var slow_factor := 1.0
var slow_timer := 0.0
var invuln_timer := 0.0
var controls_enabled := true
var _time := 0.0

# abilities
var burp_cd := 0.0
var dash_charges := 1
var dash_cd := 0.0          # time until the next dash charge
var rakija_cd := 0.0
var _dash_timer := 0.0
var _dash_dir := Vector2.ZERO
var _dash_hit: Array = []   # enemies already hit by this dash
var _burp_fx := 0.0         # 0..1 while the shockwave ring is expanding
var rage_timer := 0.0

# items
var extra_cans := 0          # šestopak: throws left with +2 cans
var speed_boost_timer := 0.0 # kafa
var speed_boost_mult := 1.0
var shield_hits := 0         # kesa


func _ready() -> void:
	add_to_group("player")
	_apply_upgrades()
	current_hp = max_hp
	ammo = mag_size
	dash_charges = max_dash_charges()
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	health_changed.emit(current_hp, max_hp)


func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event.is_action_pressed("fire"):
		_fire_queued = reload_cd <= 0.1 # clicks while opening a new šestopak don't count
	elif event.is_action_pressed("fire_heavy"):
		_heavy_queued = heavy_cd <= 0.25 # don't remember clicks made long before it is ready
	elif event.is_action_pressed("ability_burp"):
		_try_burp()
	elif event.is_action_pressed("ability_dash"):
		_try_dash()
	elif event.is_action_pressed("ability_rakija"):
		_try_rakija()
	elif event.is_action_pressed("reload"):
		_start_reload()


func _physics_process(delta: float) -> void:
	_time += delta
	_tick_timers(delta)

	var input_dir := Vector2.ZERO
	if controls_enabled:
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir.length_squared() > 0.01:
		facing = input_dir.normalized()

	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length_squared() > 16.0:
		aim_dir = to_mouse.normalized()
	if controls_enabled:
		if _heavy_queued and heavy_cd <= 0.0:
			_heavy_queued = false
			_throw_heavy(to_mouse.length())
		if _fire_queued and fire_cd <= 0.0 and reload_cd <= 0.0:
			_fire_queued = false
			if ammo > 0:
				_throw_can()
			else:
				_start_reload()
	else:
		_fire_queued = false
		_heavy_queued = false

	if _dash_timer > 0.0:
		move_velocity = _dash_dir * dash_speed
		_dash_ram()
	else:
		set_collision_mask_value(2, true)
		var target := input_dir * base_speed * slow_factor * speed_boost_mult
		var rate := acceleration if input_dir != Vector2.ZERO else friction
		move_velocity = move_velocity.move_toward(target, rate * delta)
	velocity = move_velocity
	if knockback_velocity.length() > 1.0:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()

	# visuals
	if invuln_timer > 0.0 and _dash_timer <= 0.0:
		player_sprite.modulate.a = 0.4 if int(invuln_timer * 20.0) % 2 == 0 else 1.0
	else:
		player_sprite.modulate.a = 0.5 if _dash_timer > 0.0 else 1.0
	var tint := Color(1, 0.55, 0.55) if rage_timer > 0.0 else Color.WHITE
	player_sprite.modulate = Color(tint.r, tint.g, tint.b, player_sprite.modulate.a)

	_update_sprite(velocity.length() > 10.0)
	_update_camera(delta)
	queue_redraw()


# Pick the maca texture for the direction we face, plus a drunk waddle.
func _update_sprite(moving: bool) -> void:
	var firing := controls_enabled and (Input.is_action_pressed("fire") or Input.is_action_pressed("fire_heavy"))
	var look := aim_dir if firing else facing
	if _skin_tex:
		# one side-view picture that looks right: mirror it when facing left
		if absf(look.x) > 0.2:
			player_sprite.flip_h = look.x < 0.0
	elif absf(look.x) >= absf(look.y):
		player_sprite.texture = TEX_RIGHT if look.x > 0.0 else TEX_LEFT
	elif look.y < 0.0:
		player_sprite.texture = TEX_BACK
	else:
		player_sprite.texture = TEX_FRONT_BEER
	_update_accessories()

	if moving:
		body_pivot.rotation = sin(_time * 18.0) * 0.12                     # waddle
		body_pivot.position = Vector2(0, -absf(sin(_time * 18.0)) * 3.0)   # little hop
	else:
		body_pivot.rotation = sin(_time * 1.8) * 0.05                      # drunk sway
		body_pivot.position = Vector2(sin(_time * 2.3) * 1.5, 0)


func _update_accessories() -> void:
	if _skin_tex:
		_accessories.set_look(GameState.skin, player_sprite.region_rect.get_center(), player_sprite.flip_h)
		return
	var look := "maca_front"
	match player_sprite.texture:
		TEX_LEFT: look = "maca_left"
		TEX_RIGHT: look = "maca_right"
		TEX_BACK: look = "maca_back"
	_accessories.set_look(look, player_sprite.texture.get_size() / 2.0, false)


func _tick_timers(delta: float) -> void:
	burp_cd = maxf(0.0, burp_cd - delta)
	fire_cd = maxf(0.0, fire_cd - delta)
	if reload_cd > 0.0:
		reload_cd -= delta
		if reload_cd <= 0.0:
			reload_cd = 0.0
			ammo = mag_size
	heavy_cd = maxf(0.0, heavy_cd - delta)
	if dash_charges < max_dash_charges():
		dash_cd -= delta
		if dash_cd <= 0.0:
			dash_charges += 1
			dash_cd = dash_recharge
	if combo > 0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
			combo_changed.emit(combo)
	rakija_cd = maxf(0.0, rakija_cd - delta)
	rage_timer = maxf(0.0, rage_timer - delta)
	invuln_timer = maxf(0.0, invuln_timer - delta)
	_dash_timer = maxf(0.0, _dash_timer - delta)
	if _burp_fx > 0.0:
		_burp_fx = maxf(0.0, _burp_fx - delta * 3.0)
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_factor = 1.0
	if speed_boost_timer > 0.0:
		speed_boost_timer -= delta
		if speed_boost_timer <= 0.0:
			speed_boost_mult = 1.0


func _draw() -> void:
	if _dash_timer > 0.0:
		draw_line(Vector2.ZERO, -_dash_dir * 46.0, Color(1, 1, 1, 0.35), 14.0)
	if controls_enabled:
		var tip := aim_dir * 34.0
		var side := aim_dir.orthogonal() * 5.0
		var col := Color(1, 0.85, 0.2, 0.8) if heavy_cd <= 0.0 else Color(1, 1, 1, 0.45)
		draw_colored_polygon(PackedVector2Array([tip + aim_dir * 9.0, tip + side, tip - side]), col)
	if _burp_fx > 0.0:
		var r := burp_radius * (1.0 - _burp_fx)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0.6, 1.0, 0.3, _burp_fx), 4.0)
	if shield_hits > 0:
		draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 24, Color(0.4, 0.8, 1.0, 0.7), 2.0)
	if reload_cd > 0.0: # reload ring above the head
		var k := 1.0 - reload_cd / reload_time
		draw_arc(Vector2(0, -52), 9.0, -PI / 2.0, -PI / 2.0 + TAU * k, 24, Color(1, 0.85, 0.2, 0.95), 3.0)


# --- throwing ---
func _start_reload() -> void:
	if reload_cd > 0.0 or ammo >= mag_size:
		return
	reload_cd = reload_time
	_fire_queued = false
	_say("*pšššt*", Color(0.85, 0.95, 1))


func _throw_can() -> void:
	ammo -= 1
	if ammo <= 0:
		_start_reload.call_deferred() # empty: open the next one right away
	fire_cd = fire_interval / (1.0 + minf(combo * combo_fire_bonus, combo_fire_bonus_max))
	var dirs: Array[Vector2] = [aim_dir]
	if GameState.has_ability("double"):
		var half := deg_to_rad(multi_can_spread_deg * 0.5)
		dirs = [aim_dir.rotated(-half), aim_dir.rotated(half)]
	if extra_cans > 0:
		extra_cans -= 1
		var wide := deg_to_rad(multi_can_spread_deg * 2.5)
		dirs.append(aim_dir.rotated(-wide))
		dirs.append(aim_dir.rotated(wide))
	for d in dirs:
		_spawn_can(d.rotated(randf_range(-0.03, 0.03)), can_speed, can_range, can_damage) # drunk hands
	shake = maxf(shake, 1.2)


func _throw_heavy(distance: float) -> void:
	heavy_cd = heavy_cooldown
	var can := _spawn_can(aim_dir, heavy_speed, clampf(distance - 20.0, 40.0, heavy_range), heavy_damage)
	can.explosion_radius = heavy_radius
	can.get_node("Sprite").scale *= 1.6
	knockback_velocity = -aim_dir * 120.0
	shake = maxf(shake, 3.0)


func _spawn_can(dir: Vector2, speed: float, distance: float, dmg: int) -> Node2D:
	var can := can_scene.instantiate()
	can.direction = dir
	can.speed = speed
	can.max_distance = distance
	can.damage = dmg * 2 if rage_timer > 0.0 else dmg
	can.owner_node = self
	can.position = position + dir * 20.0
	get_parent().add_child(can)
	if rage_timer > 0.0:
		can.get_node("Sprite").modulate = Color(1, 0.3, 0.2)
	return can


# The level calls this for every knockout.
# Shop upgrades (see Shop.gd for prices and names).
var coin_magnet_radius := 70.0

func _apply_upgrades() -> void:
	can_damage += 2 * GameState.upgrade_level("limenka")
	fire_interval *= pow(0.9, GameState.upgrade_level("ruka"))
	max_hp += 10 * GameState.upgrade_level("stomak")
	reload_time *= pow(0.85, GameState.upgrade_level("ruka"))
	heavy_damage += 10 * GameState.upgrade_level("mucanje")
	heavy_cooldown *= pow(0.85, GameState.upgrade_level("mucanje"))
	shield_hits += GameState.upgrade_level("kesa")
	coin_magnet_radius += 60.0 * GameState.upgrade_level("magnet")
	var guitar_level := GameState.upgrade_level("gitara")
	if guitar_level > 0:
		var guitar := GuitarScript.new()
		guitar.setup(self, guitar_level)
		add_child(guitar)
	_apply_skin()


# Skin from the shop: its own sprite plus a buff and a nerf (GameState.SKINS).
var knockback_mult := 1.0
var _skin_tex: Texture2D = null
var _accessories: Node2D # bow, glasses, crown from the shop

func _apply_skin() -> void:
	var data := GameState.skin_data()
	var mods: Dictionary = data.mods
	max_hp = maxi(20, max_hp + int(mods.get("hp", 0)))
	base_speed *= float(mods.get("speed", 1.0))
	fire_interval *= float(mods.get("fire", 1.0))
	knockback_mult = float(mods.get("knockback", 1.0))
	if data.has("texture"):
		_skin_tex = load(data.texture)
		player_sprite.texture = _skin_tex
		player_sprite.region_enabled = true
		player_sprite.region_rect = data.region
		player_sprite.scale = Vector2.ONE * float(data.scale)
		player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_accessories = AccessoriesScript.new()
	player_sprite.add_child(_accessories)
	_update_accessories()


# Money multiplier from the combo: x1 below 5 knockouts in a row, then x2, x3 ... up to x5.
func money_multiplier() -> int:
	return clampi(1 + combo / 5, 1, 5)


func on_kill() -> void:
	combo += 1
	combo_timer = combo_time
	combo_changed.emit(combo)
	shake = maxf(shake, 4.0)
	if current_hp > 0 and heal_per_kill > 0:
		heal(heal_per_kill)


# --- abilities ---
func _try_burp() -> void:
	if not GameState.has_ability("burp") or burp_cd > 0.0:
		return
	burp_cd = burp_cooldown
	_burp_fx = 1.0
	_say("BUUUURP!", Color(0.6, 1, 0.3))
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = e.global_position.distance_to(global_position)
		if d <= burp_radius:
			var push: Vector2 = (e.global_position - global_position).normalized()
			if e.has_method("apply_knockback"):
				e.apply_knockback(push * burp_force)
			if e.has_method("take_damage"):
				e.take_damage(burp_damage)
	# it also blows away anything flying at you
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if p.global_position.distance_to(global_position) <= burp_radius:
			p.queue_free()


func max_dash_charges() -> int:
	return 2 if GameState.has_ability("dash") else 1


func _try_dash() -> void:
	if dash_charges <= 0 or _dash_timer > 0.0:
		return
	if dash_charges == max_dash_charges():
		dash_cd = dash_recharge
	dash_charges -= 1
	_dash_timer = dash_time
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_dir = input_dir.normalized() if input_dir.length_squared() > 0.01 else facing
	_dash_hit.clear()
	knockback_velocity = Vector2.ZERO
	set_collision_mask_value(2, false) # run straight through people
	invuln_timer = maxf(invuln_timer, dash_time + 0.08)


func _dash_ram() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e in _dash_hit or e.global_position.distance_to(global_position) > 30.0:
			continue
		_dash_hit.append(e)
		if e.has_method("apply_knockback"):
			e.apply_knockback(_dash_dir * 380.0)
		if e.has_method("take_damage"):
			e.take_damage(dash_damage)


func _try_rakija() -> void:
	if not GameState.has_ability("rakija") or rakija_cd > 0.0:
		return
	rakija_cd = rakija_cooldown
	heal(rakija_heal)
	rage_timer = rakija_rage_time
	_say("ŽIVELI!", Color(1, 0.5, 0.3))


# Text for the HUD: abilities and active items.
func get_status_text() -> String:
	var parts: Array[String] = []
	parts.append("[Space] Trk %d/%d" % [dash_charges, max_dash_charges()])
	parts.append("[Desni klik] Mućkana %s" % ("spremno" if heavy_cd <= 0.0 else "%.0fs" % ceilf(heavy_cd)))
	for a in GameState.ABILITIES:
		if not GameState.has_ability(a.id):
			continue
		if a.key == "":
			parts.append(a.name)
			continue
		var cd := 0.0
		match a.id:
			"burp": cd = burp_cd
			"rakija": cd = rakija_cd
		parts.append("[%s] %s %s" % [a.key, a.name, "spremno" if cd <= 0.0 else "%.0fs" % ceilf(cd)])
	if rage_timer > 0.0:
		parts.append("BES %.0fs" % ceilf(rage_timer))
	if extra_cans > 0:
		parts.append("Šestopak x%d" % extra_cans)
	if speed_boost_timer > 0.0:
		parts.append("Kafa %.0fs" % ceilf(speed_boost_timer))
	if shield_hits > 0:
		parts.append("Kesa x%d" % shield_hits)
	return "   ".join(parts)


# --- items ---
func add_extra_cans(throws: int) -> void:
	extra_cans += throws


func activate_speed_boost(multiplier: float, duration: float) -> void:
	speed_boost_mult = multiplier
	speed_boost_timer = maxf(speed_boost_timer, duration)


func add_shield(hits: int) -> void:
	shield_hits += hits


# --- damage and effects (same interface as the kit's Duca) ---
func take_damage(amount: int) -> void:
	if invuln_timer > 0.0 or current_hp <= 0:
		return
	if shield_hits > 0:
		shield_hits -= 1
		invuln_timer = 0.25
		_say("Kesa!", Color(0.5, 0.85, 1))
		return
	current_hp = maxi(0, current_hp - amount)
	invuln_timer = 0.5
	health_changed.emit(current_hp, max_hp)
	shake = maxf(shake, 8.0)
	if current_hp <= 0:
		controls_enabled = false
		set_physics_process(false)
		player_sprite.modulate = Color(0.5, 0.5, 0.5)
		died.emit()


func heal(amount: int) -> void:
	current_hp = mini(max_hp, current_hp + amount)
	health_changed.emit(current_hp, max_hp)


func apply_knockback(force: Vector2) -> void:
	if _dash_timer > 0.0:
		return
	knockback_velocity = force * knockback_mult


func apply_slow(factor: float, duration: float) -> void:
	slow_factor = minf(slow_factor, factor)
	slow_timer = maxf(slow_timer, duration)


func set_camera_limits(rect: Rect2) -> void:
	camera.limit_left = int(rect.position.x)
	camera.limit_top = int(rect.position.y)
	camera.limit_right = int(rect.end.x)
	camera.limit_bottom = int(rect.end.y)


func _say(text: String, color: Color) -> void:
	var game := get_tree().get_first_node_in_group("game_root")
	if game and game.has_method("spawn_floating_text"):
		game.spawn_floating_text(global_position + Vector2(0, -52), text, color)


# The camera leans toward the cursor so you see more of what you're aiming at.
func _update_camera(delta: float) -> void:
	var view := get_viewport_rect().size
	var lean := (get_viewport().get_mouse_position() - view / 2.0) / camera.zoom.x * 0.22
	camera.position = lean.limit_length(80.0)
	shake = move_toward(shake, 0.0, 28.0 * delta)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
