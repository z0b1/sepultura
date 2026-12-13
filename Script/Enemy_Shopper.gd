# Enemy_Shopper.gd
# A person standing in line.
#   QUEUED  -> stands in its queue slot and minds its own business
#   ANGRY   -> stays in the slot (won't give up its place!) and throws the level's item at you
#              until it loses patience and leaves the line
#   CHASING -> runs around the shelves after you, throws on the move, and lunges when close
#              (it stops and flashes red for a moment first: that's your cue to dash)
#   DEAD
extends CharacterBody2D

signal died(shopper)
signal left_queue(shopper)

enum State { QUEUED, ANGRY, CHASING, DEAD }

const ANGRY_LINES := [
	"E, bre!", "Šta radiš, pijanduro?!", "Obezbeđenje!", "Ne guraj se!",
	"Ja sam bila prva!", "Sramota!", "Joj, moja glava!", "Pa normalan si?!",
]

@export var item_scene: PackedScene = preload("res://Scenes/Projectile_ShopItem.tscn")
@export var ExplosionScene: PackedScene = preload("res://Scenes/FX_Enemy_DeathExplosion.tscn")
@export var melee_range: float = 34.0
@export var melee_cooldown: float = 0.9
@export var throw_range: float = 460.0
@export var lunge_range: float = 120.0
@export var lunge_speed: float = 430.0
@export var lunge_windup: float = 0.32
@export var lunge_time: float = 0.3
@export var lunge_cooldown: float = 2.2
# Each shopper picks one of these at random. Add more enemy sprites here (or in the Inspector).
@export var looks: Array[Texture2D] = [
	preload("res://Assets/Images/Enemies/minion.png"),
	preload("res://Assets/Images/Enemies/mario.png"),
	preload("res://Assets/Images/Enemies/patrik.png"),
	preload("res://Assets/Images/Enemies/srek.png"),
]

@onready var sprite: Sprite2D = $Sprite

var max_hp := 20
var current_hp := 20
var speed := 70.0
var aggro_range := 240.0
var is_chaser := false
var state := State.QUEUED
var slot_index := -1
var slot_pos := Vector2.ZERO
var knockback_velocity := Vector2.ZERO

var target_node: Node2D
var game_node_reference: Node2D
var data: LevelData

var _throw_cd := 0.0
var _melee_cd := 0.0
var _flash := 0.0
var _patience := 0.0
var _lunge_cd := 0.0
var _windup := 0.0
var _lunge := 0.0
var _lunge_dir := Vector2.ZERO
var _walk_dir := Vector2.ZERO
var _repath := 0.0


func _ready() -> void:
	add_to_group("enemies")
	if not looks.is_empty():
		sprite.texture = looks.pick_random()
	sprite.flip_h = randf() < 0.5
	_throw_cd = randf_range(0.3, 1.0)
	_lunge_cd = randf_range(0.3, 1.2)
	_melee_cd = 0.6 # no punch in the first moment after walking in


func setup(level_data: LevelData, chaser: bool) -> void:
	data = level_data
	max_hp = data.shopper_hp
	current_hp = max_hp
	speed = data.shopper_speed
	aggro_range = data.aggro_range
	is_chaser = chaser


func is_alive() -> bool:
	return state != State.DEAD


func set_target(node: Node2D) -> void:
	target_node = node


func set_game_node_reference(node: Node2D) -> void:
	game_node_reference = node


func set_slot(index: int, pos: Vector2) -> void:
	slot_index = index
	slot_pos = pos


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_flash = maxf(0.0, _flash - delta)
	_throw_cd -= delta
	_melee_cd -= delta
	_lunge_cd -= delta

	var desired := Vector2.ZERO
	var has_target := is_instance_valid(target_node) and target_node.is_inside_tree()
	var dist := INF
	if has_target:
		dist = global_position.distance_to(target_node.global_position)

	match state:
		State.QUEUED, State.ANGRY:
			desired = _walk_to_slot(delta)
			if state == State.QUEUED and has_target and dist < aggro_range:
				get_angry()
			if state == State.ANGRY and has_target and dist < throw_range and _throw_cd <= 0.0:
				_throw_item()
			if state == State.ANGRY and data.patience > 0.0:
				_patience -= delta
				if _patience <= 0.0:
					_start_chasing()
		State.CHASING:
			if has_target:
				desired = _chase(delta, dist)

	velocity = desired
	if knockback_velocity.length() > 1.0:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 800.0 * delta)
	move_and_slide()

	if has_target and state != State.QUEUED:
		sprite.flip_h = target_node.global_position.x < global_position.x
	if _flash > 0.0:
		sprite.self_modulate = Color(3, 3, 3)
	elif _windup > 0.0:
		sprite.self_modulate = Color(3, 0.4, 0.4)
	else:
		sprite.self_modulate = Color.WHITE
	queue_redraw()


func _draw() -> void:
	if state == State.DEAD:
		return
	if current_hp < max_hp:
		var w := 26.0
		draw_rect(Rect2(-w / 2.0, -44.0, w, 4.0), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w / 2.0, -44.0, w * float(current_hp) / max_hp, 4.0), Color(0.9, 0.2, 0.2))
	if state != State.QUEUED:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-4, -48), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.2, 0.2))


# Walk to (or stay on) our place in line.
func _walk_to_slot(delta: float) -> Vector2:
	var dist := global_position.distance_to(slot_pos)
	if dist <= 3.0:
		return Vector2.ZERO
	_repath -= delta
	if dist < 40.0: # the next place in line, nothing in the way
		_walk_dir = global_position.direction_to(slot_pos)
	elif _repath <= 0.0:
		_repath = randf_range(0.12, 0.2)
		_walk_dir = _path_direction(slot_pos)
	return _walk_dir * speed * 1.3


# Which way to go to get there, around the shelves.
func _path_direction(to: Vector2) -> Vector2:
	if game_node_reference and "map" in game_node_reference:
		return game_node_reference.map.walk_direction(global_position, to)
	return global_position.direction_to(to)


func _chase(delta: float, dist: float) -> Vector2:
	if dist <= melee_range and _melee_cd <= 0.0 and _windup <= 0.0:
		_lunge = 0.0
		_melee()
		return Vector2.ZERO
	if _lunge > 0.0:
		_lunge -= delta
		return _lunge_dir * lunge_speed
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0:
			_lunge = lunge_time
			_lunge_dir = global_position.direction_to(target_node.global_position)
		return Vector2.ZERO
	if dist < lunge_range and _lunge_cd <= 0.0 and _can_see_target():
		_lunge_cd = lunge_cooldown * randf_range(0.8, 1.3)
		_windup = lunge_windup
		GameState.sfx.play("lunge")
		return Vector2.ZERO
	if _throw_cd <= 0.0 and dist > lunge_range and dist < throw_range and _can_see_target():
		_throw_item()
		_throw_cd *= 1.6 # less often than the ones standing still
	_repath -= delta
	if _repath <= 0.0:
		_repath = randf_range(0.12, 0.2)
		_walk_dir = _path_direction(target_node.global_position)
		# don't all stand on the same spot
		var push := Vector2.ZERO
		for e in get_tree().get_nodes_in_group("enemies"):
			var away: Vector2 = global_position - e.global_position
			if e != self and away.length() < 30.0:
				push += away.normalized() * 0.5
		_walk_dir = (_walk_dir + push.limit_length(0.8)).normalized()
	return _walk_dir * speed if dist > melee_range * 0.8 else Vector2.ZERO


func _can_see_target() -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, target_node.global_position, 1 << 4)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _start_chasing() -> void:
	state = State.CHASING
	left_queue.emit(self)


func get_angry() -> void:
	if state != State.QUEUED:
		return
	_say(ANGRY_LINES.pick_random())
	GameState.sfx.play("angry")
	if is_chaser:
		_start_chasing()
	else:
		state = State.ANGRY
		_patience = data.patience * randf_range(0.6, 1.5)
		_throw_cd = randf_range(0.5, 1.3) # give the player a moment


func _throw_item() -> void:
	_throw_cd = data.throw_interval * randf_range(0.8, 1.25)
	if item_scene == null:
		return
	var item := item_scene.instantiate()
	var aim := (target_node.global_position - global_position).normalized()
	aim = aim.rotated(deg_to_rad(randf_range(-14.0, 14.0))) # they are angry, not snipers
	item.global_position = global_position + aim * 16.0
	item.direction = aim
	item.speed = data.throw_speed
	item.damage = data.throw_damage
	item.owner_node = self
	get_parent().add_child(item)
	item.setup(data.throw_item_texture, data.throw_item_color, data.throw_item_scale)


func _melee() -> void:
	_melee_cd = melee_cooldown
	if target_node.has_method("take_damage"):
		target_node.take_damage(data.melee_damage)
	if target_node.has_method("apply_knockback"):
		target_node.apply_knockback((target_node.global_position - global_position).normalized() * 260.0)
	knockback_velocity = (global_position - target_node.global_position).normalized() * 200.0


func apply_knockback(force: Vector2) -> void:
	knockback_velocity = force


func take_damage(amount: int) -> void:
	if state == State.DEAD:
		return
	current_hp -= amount
	GameState.sfx.play("hit")
	_flash = 0.12
	if game_node_reference and game_node_reference.has_method("spawn_floating_text"):
		game_node_reference.spawn_floating_text(global_position + Vector2(0, -20), "-%d" % amount, Color(1, 0.9, 0.3))
	if current_hp <= 0:
		_die()
		return
	if state == State.QUEUED:
		get_angry()
	# getting hit makes the people next to you mad too
	if game_node_reference and game_node_reference.has_method("alert_shoppers_near"):
		game_node_reference.alert_shoppers_near(global_position, 140.0)


func _die() -> void:
	state = State.DEAD
	GameState.sfx.play("knockout")
	if ExplosionScene:
		var fx := ExplosionScene.instantiate()
		fx.global_position = global_position
		get_parent().add_child(fx)
	if game_node_reference and game_node_reference.has_method("notify_enemy_destroyed"):
		game_node_reference.notify_enemy_destroyed()
	died.emit(self)
	hide()
	$Collision.set_deferred("disabled", true)
	queue_free()


func _say(text: String) -> void:
	if game_node_reference and game_node_reference.has_method("spawn_floating_text"):
		game_node_reference.spawn_floating_text(global_position + Vector2(0, -56), text, Color.WHITE)
