# Player_Drunk.gd
# The drunk guy. WASD moves him. Throwing a can takes three Space presses:
#   1st Space -> the aim arrow starts swinging
#   2nd Space -> locks the angle and the power bar starts filling
#   3rd Space -> locks the power and throws
#
# Abilities unlock as you clear levels (see GameState.ABILITIES):
#   after level 1: Burp (E)          a shockwave that knocks back everyone near you
#   after level 2: Double can        (passive) every throw sends out 2 cans
#   after level 3: Second wind (Shift) a quick dash during which nothing can hit you
#   after level 4: Rakija (Q)        +HP and a few seconds of double damage
#
# Items (Pickup.gd): pivo (HP), šestopak (extra cans), kafa (speed), kesa (blocks hits).
extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal died

enum ThrowState { IDLE, AIMING, POWER, COOLDOWN }

@export var base_speed: float = 170.0
@export var max_hp: int = 120
@export var can_scene: PackedScene = preload("res://Scenes/Projectile_BeerCan.tscn")

@export_group("Throw")
@export var aim_half_angle_deg: float = 75.0   # how far the arrow swings each side
@export var aim_swing_speed: float = 2.6       # radians of phase per second
@export var power_fill_speed: float = 1.4      # full bar sweeps per second
@export var aiming_move_factor: float = 0.4    # move slower while aiming
@export var throw_cooldown: float = 0.35
@export var min_throw_speed: float = 330.0
@export var max_throw_speed: float = 720.0
@export var min_throw_distance: float = 110.0
@export var max_throw_distance: float = 520.0
@export var min_damage: int = 6
@export var max_damage: int = 20
@export var multi_can_spread_deg: float = 10.0

@export_group("Abilities")
@export var burp_cooldown: float = 6.0
@export var burp_radius: float = 120.0
@export var burp_damage: int = 8
@export var burp_force: float = 450.0
@export var dash_cooldown: float = 2.5
@export var dash_speed: float = 560.0
@export var dash_time: float = 0.18
@export var rakija_cooldown: float = 25.0
@export var rakija_heal: int = 40
@export var rakija_rage_time: float = 6.0

# Maca sprites (side view, so we swap textures by direction instead of rotating)
const TEX_LEFT := preload("res://Assets/Images/Player/maca1.png")
const TEX_RIGHT := preload("res://Assets/Images/Player/maca2.png")
const TEX_BACK := preload("res://Assets/Images/Player/maca3.png")
const TEX_FRONT_BEER := preload("res://Assets/Images/Player/macaSaPivom.png")

@onready var body_pivot: Node2D = $Body
@onready var player_sprite: Sprite2D = $Body/PlayerSprite
@onready var camera: Camera2D = $Camera

var current_hp: int
var facing := Vector2.UP
var throw_state := ThrowState.IDLE
var aim_phase := 0.0
var aim_dir := Vector2.UP
var power_phase := 0.0
var power := 0.0
var knockback_velocity := Vector2.ZERO
var slow_factor := 1.0
var slow_timer := 0.0
var invuln_timer := 0.0
var controls_enabled := true
var _time := 0.0

# abilities
var burp_cd := 0.0
var dash_cd := 0.0
var rakija_cd := 0.0
var _dash_timer := 0.0
var _dash_dir := Vector2.ZERO
var _burp_fx := 0.0         # 0..1 while the shockwave ring is expanding
var rage_timer := 0.0

# items
var extra_cans := 0          # šestopak: throws left with +2 cans
var speed_boost_timer := 0.0 # kafa
var speed_boost_mult := 1.0
var shield_hits := 0         # kesa


func _ready() -> void:
	add_to_group("player")
	current_hp = max_hp
	health_changed.emit(current_hp, max_hp)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event.is_action_pressed("throw"):
		match throw_state:
			ThrowState.IDLE:
				throw_state = ThrowState.AIMING
				aim_phase = 0.0
			ThrowState.AIMING:
				throw_state = ThrowState.POWER
				power_phase = 0.0
			ThrowState.POWER:
				_throw_can()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ability_burp"):
		_try_burp()
	elif event.is_action_pressed("ability_dash"):
		_try_dash()
	elif event.is_action_pressed("ability_rakija"):
		_try_rakija()


func _physics_process(delta: float) -> void:
	_time += delta
	_tick_timers(delta)

	var input_dir := Vector2.ZERO
	if controls_enabled:
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir.length_squared() > 0.01:
		facing = input_dir.normalized()

	var speed := base_speed * slow_factor * speed_boost_mult
	match throw_state:
		ThrowState.AIMING:
			speed *= aiming_move_factor
			aim_phase += aim_swing_speed * delta
			var swing := sin(aim_phase) * deg_to_rad(aim_half_angle_deg)
			var wobble := sin(_time * 9.0) * deg_to_rad(4.0) # drunk hands
			aim_dir = facing.rotated(swing + wobble)
		ThrowState.POWER:
			speed = 0.0 # plant your feet
			power_phase += power_fill_speed * delta
			power = pingpong(power_phase, 1.0)

	if _dash_timer > 0.0:
		velocity = _dash_dir * dash_speed
	else:
		velocity = input_dir * speed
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
	queue_redraw()


# Pick the maca texture for the direction we face, plus a drunk waddle.
func _update_sprite(moving: bool) -> void:
	var aiming := throw_state in [ThrowState.AIMING, ThrowState.POWER]
	if aiming:
		player_sprite.texture = TEX_FRONT_BEER # beer in hand, ready to throw
		player_sprite.flip_h = aim_dir.x < -0.2
	elif absf(facing.x) >= absf(facing.y):
		player_sprite.texture = TEX_RIGHT if facing.x > 0.0 else TEX_LEFT
		player_sprite.flip_h = false
	elif facing.y < 0.0:
		player_sprite.texture = TEX_BACK
		player_sprite.flip_h = false
	else:
		player_sprite.texture = TEX_FRONT_BEER
		player_sprite.flip_h = false

	if moving:
		body_pivot.rotation = sin(_time * 12.0) * 0.12                     # waddle
		body_pivot.position = Vector2(0, -absf(sin(_time * 12.0)) * 3.0)   # little hop
	else:
		body_pivot.rotation = sin(_time * 1.8) * 0.05                      # drunk sway
		body_pivot.position = Vector2(sin(_time * 2.3) * 1.5, 0)


func _tick_timers(delta: float) -> void:
	burp_cd = maxf(0.0, burp_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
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
	if throw_state == ThrowState.AIMING or throw_state == ThrowState.POWER:
		var arrow_len := 70.0
		var tip := aim_dir * arrow_len
		var col := Color(1, 0.85, 0.2, 0.9) if throw_state == ThrowState.AIMING else Color(1, 1, 1, 0.6)
		draw_line(aim_dir * 18.0, tip, col, 3.0)
		var side := aim_dir.orthogonal() * 7.0
		draw_colored_polygon(PackedVector2Array([tip + aim_dir * 10.0, tip + side, tip - side]), col)
	if throw_state == ThrowState.POWER:
		var w := 46.0
		var h := 7.0
		var origin := Vector2(-w / 2.0, -50.0)
		draw_rect(Rect2(origin - Vector2(1, 1), Vector2(w + 2, h + 2)), Color(0, 0, 0, 0.8))
		var fill_col := Color(0.2, 0.9, 0.2).lerp(Color(0.95, 0.15, 0.1), power)
		draw_rect(Rect2(origin, Vector2(w * power, h)), fill_col)
	if _burp_fx > 0.0:
		var r := burp_radius * (1.0 - _burp_fx)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0.6, 1.0, 0.3, _burp_fx), 4.0)
	if shield_hits > 0:
		draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 24, Color(0.4, 0.8, 1.0, 0.7), 2.0)


# --- throwing ---
func _throw_can() -> void:
	var dirs: Array[Vector2] = [aim_dir]
	if GameState.has_ability("double"):
		dirs = [aim_dir.rotated(deg_to_rad(-multi_can_spread_deg * 0.5)), aim_dir.rotated(deg_to_rad(multi_can_spread_deg * 0.5))]
	if extra_cans > 0:
		extra_cans -= 1
		dirs.append(aim_dir.rotated(deg_to_rad(-multi_can_spread_deg * 1.6)))
		dirs.append(aim_dir.rotated(deg_to_rad(multi_can_spread_deg * 1.6)))
	var dmg := roundi(lerpf(min_damage, max_damage, power))
	if rage_timer > 0.0:
		dmg *= 2
	if can_scene:
		for d in dirs:
			var can := can_scene.instantiate()
			can.global_position = global_position + d * 20.0
			can.direction = d
			can.speed = lerpf(min_throw_speed, max_throw_speed, power)
			can.max_distance = lerpf(min_throw_distance, max_throw_distance, power)
			can.damage = dmg
			can.owner_node = self
			get_parent().add_child(can)
			if rage_timer > 0.0:
				can.get_node("Sprite").modulate = Color(1, 0.3, 0.2)
	throw_state = ThrowState.COOLDOWN
	get_tree().create_timer(throw_cooldown).timeout.connect(func():
		if throw_state == ThrowState.COOLDOWN:
			throw_state = ThrowState.IDLE
	)


func cancel_throw() -> void:
	throw_state = ThrowState.IDLE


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


func _try_dash() -> void:
	if not GameState.has_ability("dash") or dash_cd > 0.0:
		return
	dash_cd = dash_cooldown
	_dash_timer = dash_time
	_dash_dir = facing
	invuln_timer = maxf(invuln_timer, dash_time + 0.05)
	if throw_state != ThrowState.COOLDOWN:
		throw_state = ThrowState.IDLE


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
	for a in GameState.ABILITIES:
		if not GameState.has_ability(a.id):
			continue
		if a.key == "":
			parts.append(a.name)
			continue
		var cd := 0.0
		match a.id:
			"burp": cd = burp_cd
			"dash": cd = dash_cd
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
	invuln_timer = 0.35
	health_changed.emit(current_hp, max_hp)
	_shake(6.0)
	if current_hp <= 0:
		controls_enabled = false
		throw_state = ThrowState.IDLE
		set_physics_process(false)
		player_sprite.modulate = Color(0.5, 0.5, 0.5)
		died.emit()


func heal(amount: int) -> void:
	current_hp = mini(max_hp, current_hp + amount)
	health_changed.emit(current_hp, max_hp)


func apply_knockback(force: Vector2) -> void:
	knockback_velocity = force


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


func _shake(strength: float) -> void:
	var t := create_tween()
	for i in 4:
		t.tween_property(camera, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength, 0.03)
	t.tween_property(camera, "offset", Vector2.ZERO, 0.03)
