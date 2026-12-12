# Boss_Cashier.gd
# Level 5: the yapping cashier herself, pacing behind her counter.
#   Phase 1 (100-66% HP): throws products from the till in a fan
#   Phase 2 (66-33%):     + barcode-scanner beam (red warning line, then a hit)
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
@export var fan_interval: float = 1.3
@export var fan_count: int = 5
@export var fan_spread_deg: float = 50.0
@export var item_damage: int = 8
@export var item_speed: float = 290.0
@export var beam_interval: float = 3.4
@export var beam_warning_time: float = 0.7
@export var beam_damage: int = 18
@export var beam_width: float = 18.0
@export var beam_length: float = 900.0
@export var bla_interval: float = 2.4
@export var shopper_call_interval: float = 5.0
@export var pace_distance: float = 44.0   # how far she walks left/right behind the counter
@export var pace_speed: float = 1.6

@onready var sprite: Sprite2D = $Sprite
@onready var bubble: Label = $Bubble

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
var _dead := false
var _home_x := 0.0
var _pace := 0.0


func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp


func set_target(node: Node2D) -> void:
	target_node = node


func set_game_node_reference(node: Node2D) -> void:
	game_node_reference = node


func start_fight() -> void:
	_home_x = global_position.x
	active = true
	health_changed.emit(current_hp, max_hp)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_flash = maxf(0.0, _flash - delta)
	sprite.self_modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
	sprite.position.y = sin(Time.get_ticks_msec() / 110.0) * 2.0

	_yap_cd -= delta
	if _yap_cd <= 0.0:
		_yap_cd = 2.2
		bubble.text = YAP_LINES.pick_random()

	if not active or not is_instance_valid(target_node):
		return

	if _beam_state == 0: # she stands still while scanning
		_pace += delta * pace_speed * (1.0 + 0.3 * (phase - 1))
		global_position.x = _home_x + sin(_pace) * pace_distance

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
	var count := fan_count + (2 if phase >= 3 else 0)
	for i in count:
		var t := 0.0 if count == 1 else float(i) / (count - 1) - 0.5
		var item := _spawn_item(base.rotated(deg_to_rad(t * fan_spread_deg)))
		item.setup(PRODUCTS.pick_random(), Color.WHITE, 0.26)


func _throw_bla() -> void:
	for i in 3:
		var dir := _aim().rotated(deg_to_rad(randf_range(-35.0, 35.0)))
		var item := _spawn_item(dir)
		item.speed = item_speed * 0.7
		item.damage = 3
		item.slow_factor = 0.45
		item.slow_duration = 1.6
		item.max_lifetime = 4.0
		item.setup_text("BLA BLA", Color(1, 0.5, 0.9))


func _update_beam(delta: float) -> void:
	match _beam_state:
		0:
			_beam_cd -= delta
			if _beam_cd <= 0.0:
				_beam_state = 1
				_beam_timer = beam_warning_time
				_beam_dir = _aim()
				bubble.text = "BIP!"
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


func _fire_beam() -> void:
	var a := global_position
	var b := global_position + _beam_dir * beam_length
	var p := target_node.global_position
	var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
	if closest.distance_to(p) <= beam_width and target_node.has_method("take_damage"):
		target_node.take_damage(beam_damage)


func _draw() -> void:
	if _beam_state == 1:
		var alpha := 0.35 + 0.35 * sin(Time.get_ticks_msec() / 40.0)
		draw_line(Vector2.ZERO, _beam_dir * beam_length, Color(1, 0, 0, alpha), 2.0)
	elif _beam_state == 2:
		draw_line(Vector2.ZERO, _beam_dir * beam_length, Color(1, 0.15, 0.15, 0.9), beam_width)
		draw_line(Vector2.ZERO, _beam_dir * beam_length, Color(1, 1, 1, 0.9), 4.0)


func apply_knockback(_force: Vector2) -> void:
	pass # she's not going anywhere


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
		bubble.text = "SAD SI GOTOV!" if phase == 3 else "E, SAD STVARNO!"
		if game_node_reference and game_node_reference.has_method("spawn_pickup"):
			game_node_reference.spawn_pickup(global_position + Vector2(-40, 110), "pivo")
			game_node_reference.spawn_pickup(global_position + Vector2(40, 110), "kesa")
		_yap_cd = 2.0
	if current_hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	_beam_state = 0
	queue_redraw()
	bubble.text = "...dobro, izvolite..."
	$Collision.set_deferred("disabled", true)
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color(1, 1, 1, 0.3), 1.0)
	defeated.emit()
