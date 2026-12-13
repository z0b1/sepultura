# CharacterView.gd
# A picture of your character with the accessories on, for the HUD and the main menu.
# It fills its own size, so give it one (custom_minimum_size or anchors).
extends Control

const AccessoriesScript := preload("res://Script/Accessories.gd")
const TEX_MACA := preload("res://Assets/Images/Player/macaSaPivom.png") # skins without a picture of their own

var _sprite: Sprite2D
var _accessories: Node2D


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.region_enabled = true
	add_child(_sprite)
	var data := GameState.skin_data()
	var own_picture := data.has("texture")
	_sprite.texture = load(data.texture) if own_picture else TEX_MACA
	_sprite.region_rect = data.region if own_picture else Rect2(Vector2.ZERO, TEX_MACA.get_size())
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if own_picture else CanvasItem.TEXTURE_FILTER_LINEAR
	_accessories = AccessoriesScript.new()
	_sprite.add_child(_accessories)
	_accessories.set_look(data.id if own_picture else "maca_front", _sprite.region_rect.get_center(), false)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var region := _sprite.region_rect.size
	_sprite.scale = Vector2.ONE * minf(size.x / region.x, size.y / region.y)
	_sprite.position = size / 2.0
