# Enemy_Shopper.gd
# A person standing in line. Built on the kit's Enemy_Shooter/Grunt pattern.
#   QUEUED  -> stands in its queue slot and minds its own business
#   ANGRY   -> stays in the slot (won't give up its place!) and throws the level's item at you
#   CHASING -> left the line and chases you to hit you with a shopping bag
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
@export var melee_damage: int = 4
@export var melee_range: float = 34.0
@export var melee_cooldown: float = 1.4
@export var throw_range: float = 420.0
@export var score_value: int = 100
# Each shopper picks one of these at random. Add more enemy sprites here (or in the Inspector).
@export var looks: Array[Texture2D] = [preload("res://Assets/Images/Enemies/minion.png")]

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
var _mood_text := ""


func _ready() -> void:
	add_to_group("enemies")
	if not looks.is_empty():
		sprite.texture = looks.pick_random()
	sprite.flip_h = randf() < 0.5
	_throw_cd = randf_range(0.5, 1.5)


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

	var desired := Vector2.ZERO
	var has_target := is_instance_valid(target_node) and target_node.is_inside_tree()
	var dist := INF
	if has_target:
		dist = global_position.distance_to(target_node.global_position)

	match state:
		State.QUEUED, State.ANGRY:
			# walk to (or stay on) our place in line
			var to_slot := slot_pos - global_position
			if to_slot.length() > 3.0:
				desired = to_slot.normalized() * speed * 1.3
			if state == State.QUEUED and has_target and dist < aggro_range:
				get_angry()
			if state == State.ANGRY and has_target and dist < throw_range and _throw_cd <= 0.0:
				_throw_item()
		State.CHASING:
			if has_target:
				if dist > melee_range:
					desired = (target_node.global_position - global_position).normalized() * speed
				elif _melee_cd <= 0.0:
					_melee()

	velocity = desired
	if knockback_velocity.length() > 1.0:
		velocity += knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 800.0 * delta)
	move_and_slide()

	if has_target and state != State.QUEUED:
		sprite.flip_h = target_node.global_position.x < global_position.x
	sprite.self_modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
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


func get_angry() -> void:
	if state != State.QUEUED:
		return
	_say(ANGRY_LINES.pick_random())
	if is_chaser:
		state = State.CHASING
		left_queue.emit(self)
	else:
		state = State.ANGRY
		_throw_cd = randf_range(1.0, 2.2) # give the player a moment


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
		target_node.take_damage(melee_damage)
	if target_node.has_method("apply_knockback"):
		target_node.apply_knockback((target_node.global_position - global_position).normalized() * 260.0)
	knockback_velocity = (global_position - target_node.global_position).normalized() * 200.0


func apply_knockback(force: Vector2) -> void:
	knockback_velocity = force


func take_damage(amount: int) -> void:
	if state == State.DEAD:
		return
	current_hp -= amount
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
	if ExplosionScene:
		var fx := ExplosionScene.instantiate()
		fx.global_position = global_position
		get_parent().add_child(fx)
	if game_node_reference and game_node_reference.has_method("notify_enemy_destroyed"):
		game_node_reference.notify_enemy_destroyed(score_value)
	died.emit(self)
	hide()
	$Collision.set_deferred("disabled", true)
	queue_free()


func _say(text: String) -> void:
	if game_node_reference and game_node_reference.has_method("spawn_floating_text"):
		game_node_reference.spawn_floating_text(global_position + Vector2(0, -56), text, Color.WHITE)
