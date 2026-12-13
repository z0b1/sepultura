# Accessories.gd
# Puts the accessories from the shop (GameState.ACCESSORIES) on the player sprite.
# Added as a child of PlayerSprite, so size, waddle, blinking and tint follow along.
extends Node2D

# Where each accessory sits, in pixels of the character's texture: position of its center and scale.
# An accessory that is missing for a look is hidden (no glasses on the back of the head).
const LOOKS := {
	"maca_left": {
		"kruna": [Vector2(62, 15), 1.4], "akademska_kapa": [Vector2(61, 8), 1.45], "dedamrazova_kapa": [Vector2(68, 11), 2.0],
		"masnica": [Vector2(41, 34), 1.4], "sluske": [Vector2(61, 27), 1.85],
		"naocare": [Vector2(45, 53), 1.0], "srce_naocare": [Vector2(45, 52.5), 0.85],
		"marlboro": [Vector2(21, 87), 0.5], "monster": [Vector2(24, 87), 1.35]},
	"maca_right": {
		"kruna": [Vector2(62, 15), 1.4], "akademska_kapa": [Vector2(61, 8), 1.45], "dedamrazova_kapa": [Vector2(68, 11), 2.0],
		"masnica": [Vector2(41, 34), 1.4], "sluske": [Vector2(61, 27), 1.85],
		"naocare": [Vector2(73, 52), 1.0], "srce_naocare": [Vector2(73, 51.5), 0.85],
		"marlboro": [Vector2(21, 87), 0.5], "monster": [Vector2(24, 87), 1.35]},
	"maca_back": {
		"kruna": [Vector2(62, 15), 1.4], "akademska_kapa": [Vector2(61, 8), 1.45], "dedamrazova_kapa": [Vector2(68, 11), 2.0],
		"masnica": [Vector2(41, 34), 1.4], "sluske": [Vector2(61, 27), 1.85],
		"marlboro": [Vector2(21, 87), 0.5], "monster": [Vector2(24, 87), 1.35]},
	"maca_front": {
		"kruna": [Vector2(62, 15), 1.4], "akademska_kapa": [Vector2(61, 8), 1.45], "dedamrazova_kapa": [Vector2(68, 11), 2.0],
		"masnica": [Vector2(41, 34), 1.4], "sluske": [Vector2(61, 27), 1.85],
		"naocare": [Vector2(58, 54), 1.0], "srce_naocare": [Vector2(58, 53.5), 0.85],
		"marlboro": [Vector2(21, 87), 0.5], "monster": [Vector2(24, 87), 1.35]},
	"kapibara": {
		"kruna": [Vector2(50.5, 28), 0.55], "akademska_kapa": [Vector2(50.5, 24), 0.6], "dedamrazova_kapa": [Vector2(52.6, 27), 0.75],
		"masnica": [Vector2(41, 37), 0.6], "sluske": [Vector2(48.5, 41), 0.8],
		"naocare": [Vector2(50, 41.5), 0.6], "srce_naocare": [Vector2(50, 41.5), 0.55],
		"marlboro": [Vector2(59.5, 51), 0.2], "monster": [Vector2(59, 52), 0.55]},
	"jagoda": {
		"kruna": [Vector2(50, 28), 0.6], "akademska_kapa": [Vector2(50, 23), 0.65], "dedamrazova_kapa": [Vector2(53, 26.5), 0.85],
		"masnica": [Vector2(42.5, 36), 0.6], "sluske": [Vector2(48.5, 43.5), 1.1],
		"naocare": [Vector2(48.5, 47.5), 0.6], "srce_naocare": [Vector2(48.5, 47.5), 0.55],
		"marlboro": [Vector2(34.5, 54), 0.22], "monster": [Vector2(36.5, 54), 0.6]},
}
const DRAW_ORDER := ["ears", "hair", "head", "face", "hand"] # slots, from the back to the front

var _sprites := {} # accessory id -> Sprite2D
var _mirrored := {} # accessory id -> does the picture turn around with the character


func _ready() -> void:
	for slot in DRAW_ORDER:
		for a in GameState.ACCESSORIES:
			if a.slot == slot and GameState.wears_accessory(a.id):
				_add(a)


func _add(a: Dictionary) -> void:
	var s := Sprite2D.new()
	s.texture = load(a.icon)
	s.region_enabled = true
	s.region_rect = a.region
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if a.get("smooth", false) else CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	_sprites[a.id] = s
	_mirrored[a.id] = a.slot != "hand" # or you'd read "Marlboro" backwards


# `look` is a key of LOOKS, `center` the middle of the drawn part of the character's texture.
func set_look(look: String, center: Vector2, flipped: bool) -> void:
	var spots: Dictionary = LOOKS.get(look, {})
	for id in _sprites:
		var s: Sprite2D = _sprites[id]
		s.visible = spots.has(id)
		if s.visible:
			s.position = spots[id][0] - center
			s.scale = Vector2.ONE * float(spots[id][1])
			s.flip_h = flipped and _mirrored[id]
			if flipped:
				s.position.x = -s.position.x
