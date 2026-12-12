# Projectile_ShopItem.gd
# What shoppers (and the cashier) throw at you: bread, eggs, milk... or "BLA BLA".
# Layer 4 (enemy projectiles), mask 1 (player) + 5 (walls/shelves). It flies over the counter.
extends Area2D

var direction := Vector2.RIGHT
var speed := 230.0
var damage := 5
var max_lifetime := 3.0
var spin := 8.0
var slow_factor := 1.0     # < 1 slows the player when hit (BLA BLA)
var slow_duration := 0.0
var owner_node: Node2D = null
var _age := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var text_label: Label = $Text


func _ready() -> void:
	add_to_group("enemy_projectiles")
	body_entered.connect(_on_body_entered)


# Call after instantiating, before or after add_child.
func setup(texture: Texture2D, color: Color, item_scale: float) -> void:
	if not is_node_ready():
		await ready
	if texture:
		sprite.texture = texture
		sprite.modulate = Color.WHITE
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		sprite.modulate = color
	sprite.scale = Vector2.ONE * item_scale


func setup_text(text: String, color: Color) -> void:
	if not is_node_ready():
		await ready
	sprite.hide()
	spin = 0.0
	text_label.text = text
	text_label.modulate = color
	text_label.show()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	sprite.rotation += spin * delta
	_age += delta
	if _age >= max_lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == owner_node:
		return
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage)
		if slow_factor < 1.0 and body.has_method("apply_slow"):
			body.apply_slow(slow_factor, slow_duration)
		if body.has_method("apply_knockback"):
			body.apply_knockback(direction * 120.0)
		queue_free()
	elif body is TileMapLayer or body is StaticBody2D:
		queue_free()
