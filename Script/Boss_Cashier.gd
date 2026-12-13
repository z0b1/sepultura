# Boss_Cashier.gd
# Level 5: the yapping cashier herself. When the fight starts she jumps over the counter
# and roams the whole store, keeping her distance and throwing while she walks.
#   Phase 1 (100-66% HP): throws products from the till in a fan
#   Phase 2 (66-33%):     + barcode-scanner beam (red warning line, then a hit)
#                         + charges at you (short warning, then a fast run)
#   Phase 3 (33-0%):      + "BLA BLA" speech bubbles that slow you down, and she calls shoppers in
extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal defeated
signal request_shopper

const YAP_LINES := [
	"Ko je ovde lud?!", "Zovem šefa!", "Nemaš ti para za to pivo!",
	"BLA BLA BLA", "...i onda ja njoj kažem...", "Red je red!",
	"Kasa je ZATVORENA!", "Sledeći? NEMA sledećeg!",
]
const PRODUCTS := [
	preload("res://Assets/Images/Entities/hleb.png"),
	preload("res://Assets/Images/Entities/jaja.png"),
	preload("res://Assets/Images/Entities/mleko.png"),
	preload("res://Assets/Images/Entities/patlidzan.png"),
]

@export var item_scene: PackedScene = preload("res://Scenes/Projectile_ShopItem.tscn")
@export var max_hp: int = 400
@export var fan_interval: float = 2.2
@export var fan_count: int = 4
@export var fan_spread_deg: float = 40.0
@export var item_damage: int = 5
@export var item_speed: float = 235.0
@export var beam_interval: float = 4.8
@export var beam_warning_time: float = 0.9
@export var beam_damage: int = 11
@export var beam_width: float = 14.0
@export var beam_length: float = 900.0
@export var bla_interval: float = 3.1
@export var shopper_call_interval: float = 8.0
@export_group("Free roam")
@export var roam_speed: float = 90.0          # phase 1; faster in later phases
@export var keep_distance_min: float = 160.0  # she likes to stay this far from you...
@export var keep_distance_max: float = 340.0  # ...but not further than this
@export var retarget_time: float = 2.6
@export var contact_damage: int = 4
@export var charge_interval: float = 7.0
@export var charge_windup: float = 0.8
@export var charge_speed: float = 480.0
@export var charge_time: float = 0.55
@export var charge_damage: int = 11
@export_group("Shove")
@export var shove_radius: float = 135.0       # come this close and she shoves you away
@export var shove_windup: float = 0.35        # red ring warning before it hits
@export var shove_cooldown: float = 2.2
@export var shove_force: float = 680.0
@export var shove_damage: int = 3

@onready var sprite: Sprite2D = $Sprite
@onready var bubble: Label = $Bubble

var _voice := preload("res://Script/Babble.gd").new()

var current_hp := 400
var target_node: Node2D
var game_node_reference: Node2D
var phase := 1
var active := false

var _fan_cd := 1.5
var _beam_cd := 3.0
var _bla_cd := 1.0
var _call_cd := 3.0
var _yap_cd := 0.0
var _flash := 0.0
var _beam_state := 0 # 0 none, 1 warning, 2 firing
var _beam_dir := Vector2.DOWN
var _beam_timer := 0.0
var _beam_end := Vector2.ZERO  # where the laser stops: the first shelf or wall
var _dead := false
enum Move { BEHIND_COUNTER, JUMPING, ROAM, WINDUP, CHARGE }
var _move := Move.BEHIND_COUNTER
var _roam_target := Vector2.ZERO
var _retarget := 0.0
var _charge_cd := 3.0
var _charge_timer := 0.0
var _charge_dir := Vector2.ZERO
var _charge_hit := false
var _contact_cd := 0.0
var _shove_cd := 1.0
var _shove_t := 0.0          # > 0 while winding up
var _knock := Vector2.ZERO


func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	_voice.pitch_scale = 0.85 # she means it now
	add_child(_voice)


func set_target(node: Node2D) -> void:
	target_node = node


func set_game_node_reference(node: Node2D) -> void:
	game_node_reference = node


func _talk(text: String) -> void:
	bubble.text = text
	_voice.say(text)


func start_fight() -> void:
	health_changed.emit(current_hp, max_hp)
	_jump_over_counter()


# She hops over the counter (and over the queue) into the store.
func _jump_over_counter() -> void:
	_move = Move.JUMPING
	_talk("SAD ĆEŠ DA VIDIŠ!")
	var saved_mask := collision_mask
	collision_mask = 0
	var start := global_position
	var land := start + Vector2(0, 5 * 32)
	var map = _map()
	if map and map.has_method("is_floor") and not map.is_floor(land):
		land = map.random_floor_point(5)
	var t := create_tween()
	t.tween_method(func(k: float):
		global_position = start.lerp(land, k) + Vector2(0, -sin(k * PI) * 70.0)
	, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func():
		collision_mask = saved_mask
		_move = Move.ROAM
		_retarget = 0.0
		active = true
		_shake_screen(8.0)
	)


func _map() -> Node:
	if game_node_reference and "map" in game_node_reference:
		return game_node_reference.map
	return null


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_flash = maxf(0.0, _flash - delta)
	sprite.self_modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
	sprite.position.y = sin(Time.get_ticks_msec() / 110.0) * 2.0

	_yap_cd -= delta
	if _yap_cd <= 0.0:
		_yap_cd = 2.2
		_talk(YAP_LINES.pick_random())

	if not active or not is_instance_valid(target_node):
		return

	_update_movement(delta)

	_fan_cd -= delta
	if _fan_cd <= 0.0:
		_fan_cd = fan_interval * (0.8 if phase >= 3 else 1.0)
		_throw_fan()

	if phase >= 2:
		_update_beam(delta)

	if phase >= 3:
		_bla_cd -= delta
		if _bla_cd <= 0.0:
			_bla_cd = bla_interval
			_throw_bla()
		_call_cd -= delta
		if _call_cd <= 0.0:
			_call_cd = shopper_call_interval
			request_shopper.emit()

	queue_redraw()


func _update_movement(delta: float) -> void:
	_contact_cd = maxf(0.0, _contact_cd - delta)
	var to_player := target_node.global_position - global_position
	var dist := to_player.length()
	var desired := Vector2.ZERO
	_update_shove(delta, dist)
	match _move:
		Move.ROAM:
			if _beam_state == 0: # she stands still while scanning
				_retarget -= delta
				if _retarget <= 0.0 or global_position.distance_to(_roam_target) < 12.0:
					_pick_roam_target()
				var map = _map()
				var dir: Vector2 = map.walk_direction(global_position, _roam_target) if map else global_position.direction_to(_roam_target)
				desired = dir * roam_speed * (1.0 + 0.2 * (phase - 1))
			if phase >= 2 and _beam_state == 0:
				_charge_cd -= delta
				if _charge_cd <= 0.0 and dist < 420.0:
					_move = Move.WINDUP
					_charge_timer = charge_windup
					_talk("S PUTA!")
		Move.WINDUP:
			_charge_timer -= delta
			sprite.position.x = randf_range(-2.0, 2.0) # shaking with rage
			if _charge_timer <= 0.0:
				sprite.position.x = 0.0
				_move = Move.CHARGE
				_charge_timer = charge_time
				_charge_dir = to_player.normalized()
				_charge_hit = false
		Move.CHARGE:
			_charge_timer -= delta
			desired = _charge_dir * charge_speed
			if not _charge_hit and dist < 36.0:
				_charge_hit = true
				_hit_player(charge_damage, 650.0)
			if _charge_timer <= 0.0 or get_slide_collision_count() > 0:
				_move = Move.ROAM
				_charge_cd = charge_interval * (0.75 if phase >= 3 else 1.0)
				_retarget = 0.0

	# bumping into her hurts a little
	if _move != Move.CHARGE and dist < 32.0 and _contact_cd <= 0.0:
		_hit_player(contact_damage, 480.0)

	velocity = desired + _knock
	_knock = _knock.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	if absf(velocity.x) > 5.0:
		sprite.flip_h = velocity.x < 0.0


# Somewhere on the floor that is not too close to you and not too far.
func _pick_roam_target() -> void:
	_retarget = retarget_time * randf_range(0.7, 1.3)
	var map = _map()
	if map == null:
		_roam_target = global_position
		return
	var best: Vector2 = map.random_floor_point()
	for i in 12:
		var p: Vector2 = map.random_floor_point()
		var d := p.distance_to(target_node.global_position)
		if d >= keep_distance_min and d <= keep_distance_max:
			best = p
			break
	_roam_target = best


func _hit_player(amount: int, push: float) -> void:
	_contact_cd = 1.0
	if target_node.has_method("take_damage"):
		target_node.take_damage(amount)
	if target_node.has_method("apply_knockback"):
		target_node.apply_knockback((target_node.global_position - global_position).normalized() * push)


func _aim() -> Vector2:
	return (target_node.global_position - global_position).normalized()


func _spawn_item(dir: Vector2) -> Node:
	var item := item_scene.instantiate()
	item.global_position = global_position + dir * 22.0
	item.direction = dir
	item.speed = item_speed
	item.damage = item_damage
	item.owner_node = self
	get_parent().add_child(item)
	return item


func _throw_fan() -> void:
	var base := _aim()
	var count := fan_count + (1 if phase >= 3 else 0)
	for i in count:
		var t := 0.0 if count == 1 else float(i) / (count - 1) - 0.5
		var item := _spawn_item(base.rotated(deg_to_rad(t * fan_spread_deg)))
		item.setup(PRODUCTS.pick_random(), Color.WHITE, 0.26)


func _throw_bla() -> void:
	for i in 2:
		var dir := _aim().rotated(deg_to_rad(randf_range(-35.0, 35.0)))
		var item := _spawn_item(dir)
		item.speed = item_speed * 0.7
		item.damage = 3
		item.slow_factor = 0.55
		item.slow_duration = 1.3
		item.max_lifetime = 4.0
		item.setup_text("BLA BLA", Color(1, 0.5, 0.9))


func _update_beam(delta: float) -> void:
	if _beam_state != 0:
		_aim_beam()
	match _beam_state:
		0:
			_beam_cd -= delta
			if _beam_cd <= 0.0:
				_beam_state = 1
				_beam_timer = beam_warning_time
				_beam_dir = _aim()
				_aim_beam()
				bubble.text = "BIP!"
				GameState.sfx.play("beep")
		1:
			_beam_timer -= delta
			if _beam_timer <= 0.0:
				_beam_state = 2
				_beam_timer = 0.2
				_fire_beam()
		2:
			_beam_timer -= delta
			if _beam_timer <= 0.0:
				_beam_state = 0
				_beam_cd = beam_interval * (0.7 if phase >= 3 else 1.0)


# Shelves stop the laser, so the ones in the arena are good for hiding.
func _aim_beam() -> void:
	_beam_end = global_position + _beam_dir * beam_length
	var query := PhysicsRayQueryParameters2D.create(global_position, _beam_end, 1 << 4)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_beam_end = hit.position


func _fire_beam() -> void:
	GameState.sfx.play("laser")
	var p := target_node.global_position
	var closest := Geometry2D.get_closest_point_to_segment(p, global_position, _beam_end)
	if closest.distance_to(p) <= beam_width and target_node.has_method("take_damage"):
		target_node.take_damage(beam_damage)
		if target_node.has_method("apply_knockback"):
			target_node.apply_knockback(_beam_dir * 420.0)


# Don't crowd the cashier: get close and she shoves you (and the cans you are about to throw) away.
func _update_shove(delta: float, dist: float) -> void:
	_shove_cd = maxf(0.0, _shove_cd - delta)
	if _shove_t > 0.0:
		_shove_t -= delta
		queue_redraw()
		if _shove_t <= 0.0:
			_do_shove()
	elif _shove_cd <= 0.0 and dist < shove_radius and _move == Move.ROAM:
		_shove_t = shove_windup
		_talk(["NE GURAJ SE!", "ODMAKNI SE!", "IMA RED!"].pick_random())
		_yap_cd = 1.5


func _do_shove() -> void:
	queue_redraw()
	GameState.sfx.play("shove")
	_shove_cd = shove_cooldown * (0.75 if phase >= 3 else 1.0)
	var to_player := target_node.global_position - global_position
	if to_player.length() <= shove_radius * 1.15:
		_contact_cd = 0.6
		if target_node.has_method("take_damage"):
			target_node.take_damage(shove_damage)
		if target_node.has_method("apply_knockback"):
			target_node.apply_knockback(to_player.normalized() * shove_force)
	for c in get_tree().get_nodes_in_group("player_projectiles"): # swats cans away too
		if is_instance_valid(c) and c.global_position.distance_to(global_position) <= shove_radius:
			c.queue_free()
	_shake_screen(6.0)


func _shake_screen(amount: float) -> void:
	if is_instance_valid(target_node) and "shake" in target_node:
		target_node.shake = maxf(target_node.shake, amount)


func _draw() -> void:
	if _shove_t > 0.0: # shove warning: a ring closing in
		var k := 1.0 - _shove_t / shove_windup
		draw_arc(Vector2.ZERO, shove_radius, 0, TAU, 48, Color(1, 0.2, 0.15, 0.35 + 0.5 * k), 4.0)
		draw_circle(Vector2.ZERO, shove_radius * k, Color(1, 0.2, 0.15, 0.15))
	if _move == Move.WINDUP:
		draw_string(ThemeDB.fallback_font, Vector2(-6, -44), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.15, 0.1))
		draw_line(Vector2.ZERO, (target_node.global_position - global_position).normalized() * 90.0, Color(1, 0.3, 0.1, 0.6), 6.0)
	if _beam_state == 1:
		var alpha := 0.35 + 0.35 * sin(Time.get_ticks_msec() / 40.0)
		draw_line(Vector2.ZERO, to_local(_beam_end), Color(1, 0, 0, alpha), 2.0)
	elif _beam_state == 2:
		draw_line(Vector2.ZERO, to_local(_beam_end), Color(1, 0.15, 0.15, 0.9), beam_width)
		draw_line(Vector2.ZERO, to_local(_beam_end), Color(1, 1, 1, 0.9), 4.0)


func apply_knockback(force: Vector2) -> void:
	if _move == Move.ROAM:
		_knock = force * 0.25 # she's heavy


func take_damage(amount: int) -> void:
	if _dead or not active:
		return
	current_hp = maxi(0, current_hp - amount)
	_flash = 0.1
	health_changed.emit(current_hp, max_hp)
	if game_node_reference and game_node_reference.has_method("spawn_floating_text"):
		game_node_reference.spawn_floating_text(global_position + Vector2(0, -30), "-%d" % amount, Color(1, 0.9, 0.3))
	var ratio := float(current_hp) / max_hp
	var new_phase := 1 if ratio > 0.66 else (2 if ratio > 0.33 else 3)
	if new_phase != phase:
		phase = new_phase
		_talk("SAD SI GOTOV!" if phase == 3 else "E, SAD STVARNO!")
		if game_node_reference and game_node_reference.has_method("spawn_pickup"):
			game_node_reference.spawn_pickup(global_position + Vector2(-30, 20), "pivo") # one heal per phase
			if game_node_reference.has_method("spawn_coins"):
				game_node_reference.spawn_coins(global_position, 6)
			game_node_reference.spawn_pickup(global_position + Vector2(30, 20), "kesa")
		_yap_cd = 2.0
	if current_hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	if game_node_reference and game_node_reference.has_method("spawn_coins"):
		game_node_reference.spawn_coins(global_position, 15, 2)
	_move = Move.ROAM
	velocity = Vector2.ZERO
	_beam_state = 0
	_shove_t = 0.0
	queue_redraw()
	_talk("...dobro, izvolite...")
	$Collision.set_deferred("disabled", true)
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color(1, 1, 1, 0.3), 1.0)
	defeated.emit()
