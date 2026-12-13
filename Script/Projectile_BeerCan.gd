# Projectile_BeerCan.gd
# The thrown beer can. It spins in flight and travels a distance set by the thrower.
# With explosion_radius > 0 it is a shaken can: it blows up where it lands or on whatever it hits.
# Layer 3 (player projectiles), mask 2 (enemies) + 5 (walls/shelves). It flies over the counter (layer 6).
extends Area2D

var direction := Vector2.RIGHT
var speed := 500.0
var max_distance := 400.0
var damage := 10
var knockback_force := 90.0 # low, so rapid fire does not pin people in place
var explosion_radius := 0.0
var owner_node: Node2D = null

var _travelled := 0.0
var _landed := false

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	add_to_group("player_projectiles") # the boss can swat these away
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _landed:
		return
	var step := speed * delta
	global_position += direction * step
	_travelled += step
	sprite.rotation += 14.0 * delta
	if _travelled >= max_distance:
		_land()


func _on_body_entered(body: Node) -> void:
	if _landed or body == owner_node:
		return
	if explosion_radius > 0.0:
		_explode()
		return
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		body.take_damage(damage)
		if body.has_method("apply_knockback"):
			body.apply_knockback(direction * knockback_force)
		_spawn_splash(Color(0.95, 0.85, 0.3))
		queue_free()
	elif body is TileMapLayer or body is StaticBody2D:
		_spawn_splash(Color(0.9, 0.9, 0.9))
		queue_free()


# Missed: the can rolls to a stop and fades out.
func _land() -> void:
	if explosion_radius > 0.0:
		_explode()
		return
	_landed = true
	set_deferred("monitoring", false)
	var t := create_tween()
	t.tween_property(sprite, "modulate:a", 0.0, 0.6)
	t.tween_callback(queue_free)


func _explode() -> void:
	_landed = true
	for e in get_tree().get_nodes_in_group("enemies"):
		var to_enemy: Vector2 = e.global_position - global_position
		if to_enemy.length() > explosion_radius + 11.0:
			continue
		if e.has_method("apply_knockback"):
			e.apply_knockback(to_enemy.normalized() * 420.0)
		if e.has_method("take_damage"):
			e.take_damage(damage)
	_spawn_splash(Color(1, 0.95, 0.7), 60, explosion_radius * 3.5)
	var game := get_tree().get_first_node_in_group("game_root")
	if game and game.has_method("play_sfx"):
		game.play_sfx("explosion")
	if is_instance_valid(owner_node):
		owner_node.shake = maxf(owner_node.shake, 7.0)
	queue_free()


func _spawn_splash(color: Color, amount: int = 14, force: float = 160.0) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = force * 0.4
	p.initial_velocity_max = force
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = color
	p.global_position = global_position
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
