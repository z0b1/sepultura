# Pickup.gd
# Items that drop from knocked-out shoppers.
#   pivo      -> +10 HP (PIVO_HEAL)
#   sestopak  -> next 30 throws send 2 extra cans
#   kafa      -> faster movement for 7 s
#   kesa      -> blocks the next 3 hits
#   pare      -> money for the shop; the value is multiplied by your combo when you pick it up
#                (combo 5+ = x2, 10+ = x3 ... up to x5). Coins fly to you when you are close.
# Layer 8 (pickups), mask 1 (player).
extends Area2D

const KINDS := {
	"pivo": {"label": "Pivo", "texture": "res://Assets/Images/Entities/piva.png", "color": Color(1, 1, 1), "scale": 0.25},
	"sestopak": {"label": "Šestopak", "texture": "res://Assets/Images/AmmoPickup.png", "color": Color(1, 1, 1), "scale": 0.75},
	"kafa": {"label": "Kafa", "texture": "res://Assets/Images/Drops/Powerup_Speed.png", "color": Color(1, 1, 1), "scale": 0.75},
	"kesa": {"label": "Kesa", "texture": "res://Assets/Images/Drops/Powerup_Shield.png", "color": Color(1, 1, 1), "scale": 0.75},
	"pare": {"label": "", "texture": "res://Assets/Images/Entities/novac.png", "color": Color(1, 1, 1), "scale": 0.3},
}
const PIVO_HEAL := 10
# relative drop weights
const WEIGHTS := {"pivo": 1.5, "sestopak": 2.5, "kafa": 2.5, "kesa": 1.5} # pivo (heal) is rarer

@export var kind: String = "pivo"
@export var lifetime: float = 14.0
var value: int = 1         # for "pare"
var _player: Node2D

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
	if kind == "pare":
		_magnet(delta)
	sprite.position.y = _base_y + sin(_age * 4.0) * 3.0
	if _age > lifetime - 3.0:
		visible = int(_age * 8.0) % 2 == 0 # blink before vanishing
	if _age >= lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	var msg := ""
	GameState.sfx.play("coin" if kind == "pare" else "pickup")
	match kind:
		"pivo":
			var healed: int = body.heal(PIVO_HEAL)
			msg = "+%d HP" % healed if healed > 0 else "Pun si!"
		"sestopak":
			body.add_extra_cans(30)
			msg = "Šestopak!"
		"kafa":
			body.activate_speed_boost(1.35, 7.0)
			msg = "Kafa!"
		"kesa":
			body.add_shield(3)
			msg = "Kesa!"
		"pare":
			var mult: int = body.money_multiplier() if body.has_method("money_multiplier") else 1
			GameState.add_money(value * mult)
			msg = "+%d" % (value * mult) + (" (x%d)" % mult if mult > 1 else "")
	var game := get_tree().get_first_node_in_group("game_root")
	if game and game.has_method("spawn_floating_text"):
		game.spawn_floating_text(global_position + Vector2(0, -20), msg, Color(0.6, 1, 0.6))
	queue_free()


# Coins fly to the player once you get close enough.
func _magnet(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var radius: float = _player.coin_magnet_radius if "coin_magnet_radius" in _player else 70.0
	var d := global_position.distance_to(_player.global_position)
	if d < radius:
		global_position = global_position.move_toward(_player.global_position, (500.0 + (radius - d) * 6.0) * delta)
