# Accessories.gd
# Puts the accessories from the shop (GameState.ACCESSORIES) on the player sprite.
# Added as a child of PlayerSprite, so size, waddle, blinking and tint follow along.
extends Node2D

# Where each accessory sits, in pixels of the character's texture: position of its center and scale.
# An accessory that is missing for a look is hidden (no glasses on the back of the head).
const LOOKS := {
	"maca_left": {
		"kruna": [Vector2(62, 15), 1.4], "masnica": [Vector2(41, 34), 1.4], "naocare": [Vector2(45, 53), 1.0]},
	"maca_right": {
		"kruna": [Vector2(62, 15), 1.4], "masnica": [Vector2(41, 34), 1.4], "naocare": [Vector2(73, 52), 1.0]},
	"maca_back": {
		"kruna": [Vector2(62, 15), 1.4], "masnica": [Vector2(41, 34), 1.4]},
	"maca_front": {
		"kruna": [Vector2(62, 15), 1.4], "masnica": [Vector2(41, 34), 1.4], "naocare": [Vector2(58, 54), 1.0]},
	"kapibara": {
		"kruna": [Vector2(50.5, 28), 0.55], "masnica": [Vector2(41, 37), 0.6], "naocare": [Vector2(50, 41.5), 0.6]},
	"jagoda": {
		"kruna": [Vector2(50, 28), 0.6], "masnica": [Vector2(42.5, 36), 0.6], "naocare": [Vector2(48.5, 47.5), 0.6]},
}

var _sprites := {} # accessory id -> Sprite2D


func _ready() -> void:
	for a in GameState.ACCESSORIES:
		if not GameState.wears_accessory(a.id):
			continue
		var s := Sprite2D.new()
		s.texture = load(a.icon)
		s.region_enabled = true
		s.region_rect = a.region
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
		_sprites[a.id] = s


# `look` is a key of LOOKS, `center` the middle of the drawn part of the character's texture.
func set_look(look: String, center: Vector2, flipped: bool) -> void:
	var spots: Dictionary = LOOKS.get(look, {})
	for id in _sprites:
		var s: Sprite2D = _sprites[id]
		s.visible = spots.has(id)
		if s.visible:
			s.position = spots[id][0] - center
			s.scale = Vector2.ONE * float(spots[id][1])
			s.flip_h = flipped
			if flipped:
				s.position.x = -s.position.x
