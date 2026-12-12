# Pickup.gd
# Items that drop from knocked-out shoppers.
#   pivo      -> +25 HP
#   sestopak  -> next 30 throws send 2 extra cans
#   kafa      -> faster movement for 7 s
#   kesa      -> blocks the next 3 hits
# Layer 8 (pickups), mask 1 (player).
extends Area2D

const KINDS := {
	"pivo": {"label": "Pivo", "texture": "res://Assets/Images/Entities/piva.png", "color": Color(1, 1, 1), "scale": 0.25},
	"sestopak": {"label": "Šestopak", "texture": "res://Assets/Images/AmmoPickup.png", "color": Color(1, 1, 1), "scale": 0.75},
	"kafa": {"label": "Kafa", "texture": "res://Assets/Images/Drops/Powerup_Speed.png", "color": Color(1, 1, 1), "scale": 0.75},
	"kesa": {"label": "Kesa", "texture": "res://Assets/Images/Drops/Powerup_Shield.png", "color": Color(1, 1, 1), "scale": 0.75},
}
# relative drop weights
const WEIGHTS := {"pivo": 4.0, "sestopak": 2.0, "kafa": 2.0, "kesa": 1.5}

@export var kind: String = "pivo"
@export var lifetime: float = 14.0

@onready var sprite: Sprite2D = $Sprite
@onready var label: Label = $Label

var _age := 0.0
var _base_y := 0.0


static func random_kind() -> String:
	var total := 0.0
	for k in WEIGHTS:
		total += WEIGHTS[k]
	var r := randf() * total
	for k in WEIGHTS:
		r -= WEIGHTS[k]
		if r <= 0.0:
			return k
	return "pivo"


func _ready() -> void:
	var info: Dictionary = KINDS.get(kind, KINDS["pivo"])
	sprite.texture = load(info.texture)
	sprite.modulate = info.color
	sprite.scale = Vector2.ONE * float(info.get("scale", 0.75))
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.text = info.label
	_base_y = sprite.position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_age += delta
	sprite.position.y = _base_y + sin(_age * 4.0) * 3.0
	if _age > lifetime - 3.0:
		visible = int(_age * 8.0) % 2 == 0 # blink before vanishing
	if _age >= lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	var msg := ""
	match kind:
		"pivo":
			body.heal(25)
			msg = "+25 HP"
		"sestopak":
			body.add_extra_cans(30)
			msg = "Šestopak!"
		"kafa":
			body.activate_speed_boost(1.35, 7.0)
			msg = "Kafa!"
		"kesa":
			body.add_shield(3)
			msg = "Kesa!"
	var game := get_tree().get_first_node_in_group("game_root")
	if game and game.has_method("spawn_floating_text"):
		game.spawn_floating_text(global_position + Vector2(0, -20), msg, Color(0.6, 1, 0.6))
	queue_free()
