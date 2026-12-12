# Projectile_BeerCan.gd
# The thrown beer can. It spins in flight and travels a distance set by the throw power.
# Layer 3 (player projectiles), mask 2 (enemies) + 5 (walls/shelves). It flies over the counter (layer 6).
extends Area2D

var direction := Vector2.RIGHT
var speed := 500.0
var max_distance := 400.0
var damage := 10
var knockback_force := 220.0
var owner_node: Node2D = null

var _travelled := 0.0
var _landed := false

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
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
	_landed = true
	set_deferred("monitoring", false)
	var t := create_tween()
	t.tween_property(sprite, "modulate:a", 0.0, 0.6)
	t.tween_callback(queue_free)


func _spawn_splash(color: Color) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 14
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 160.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = color
	p.global_position = global_position
	p.finished.connect(p.queue_free)
	get_parent().add_child(p)
