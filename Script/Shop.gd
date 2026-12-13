# Shop.gd
# The shop between levels: spend "pare" on permanent upgrades, then go to the next level.
# The effects are applied in Player_Drunk._apply_upgrades().
# To change names, prices or icons, edit ITEMS below. Icons are placeholders until the shop art arrives.
extends Control

const ITEMS := [
	{"id": "limenka", "name": "Jača limenka", "desc": "+2 štete po limenci", "max": 5,
		"price": 12, "step": 8, "icon": "res://Assets/Images/Entities/piva.png"},
	{"id": "ruka", "name": "Brza ruka", "desc": "Brže bacanje (-10% pauze)", "max": 4,
		"price": 15, "step": 10, "icon": "res://Assets/Images/Player/macaSaPivom.png"},
	{"id": "stomak", "name": "Pivski stomak", "desc": "+20 maks. HP", "max": 5,
		"price": 12, "step": 8, "icon": "res://Assets/Images/Player/maca2.png"},
	{"id": "mucanje", "name": "Jače mućkanje", "desc": "Mućkana limenka: +10 štete, brže se puni", "max": 3,
		"price": 18, "step": 12, "icon": "res://Assets/Images/Entities/piva.png"},
	{"id": "kesa", "name": "Kesa sa sobom", "desc": "Počni nivo sa 2 kese (blok udaraca)", "max": 3,
		"price": 20, "step": 10, "icon": "res://Assets/Images/Drops/Powerup_Shield.png"},
	{"id": "magnet", "name": "Magnet za pare", "desc": "Pare ti prilaze iz daljeg", "max": 2,
		"price": 10, "step": 10, "icon": "res://Assets/Images/Entities/novac.png"},
	{"id": "gitara", "name": "Gitara", "desc": "Vrti se oko tebe i udara sve redom. Svaki nivo: jače i brže", "max": 3,
		"price": 30, "step": 20, "icon": "res://Assets/Images/Entities/gitara.png"},
]

var _money_label: Label
var _cards := {} # id -> {"level": Label, "button": Button}


static func price_of(item: Dictionary) -> int:
	return int(item.price) + int(item.step) * GameState.upgrade_level(item.id)


func _ready() -> void:
	get_tree().paused = false
	GameState.music.play_menu()
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.07, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	center.add_child(root)

	var title := _label("PRODAVNICA", 44, Color(0.86, 0.09, 0.12))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	root.add_child(title)
	root.add_child(_label("Sledeći: Nivo %d/%d" % [GameState.current_level, GameState.LEVEL_COUNT], 20, Color(0.85, 0.85, 0.85)))
	_money_label = _label("", 26, Color(1, 0.85, 0.2))
	root.add_child(_money_label)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)
	for item in ITEMS:
		grid.add_child(_make_card(item))

	var next := Button.new()
	next.text = "Sledeći nivo  →"
	next.custom_minimum_size = Vector2(320, 0)
	next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	next.add_theme_font_size_override("font_size", 24)
	next.pressed.connect(GameState.continue_to_level)
	root.add_child(next)
	next.grab_focus()


func _make_card(item: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.17, 0.14, 0.15)
	style.border_color = Color(0.86, 0.09, 0.12)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)

	var icon := TextureRect.new()
	icon.texture = load(item.icon)
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	box.add_child(icon)
	box.add_child(_label(item.name, 18, Color.WHITE))
	var desc := _label(item.desc, 13, Color(0.75, 0.75, 0.75))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(230, 30)
	box.add_child(desc)
	var level := _label("", 14, Color(0.6, 1, 0.5))
	box.add_child(level)
	var buy := Button.new()
	buy.add_theme_font_size_override("font_size", 16)
	buy.pressed.connect(_buy.bind(item))
	box.add_child(buy)

	_cards[item.id] = {"level": level, "button": buy}
	return panel


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _buy(item: Dictionary) -> void:
	if GameState.upgrade_level(item.id) >= int(item.max):
		return
	if GameState.spend_money(price_of(item)):
		GameState.add_upgrade(item.id)
	_refresh()


func _refresh() -> void:
	_money_label.text = "Pare: %d" % GameState.money
	for item in ITEMS:
		var card: Dictionary = _cards[item.id]
		var lvl := GameState.upgrade_level(item.id)
		var maxed := lvl >= int(item.max)
		card.level.text = "Nivo %d/%d" % [lvl, int(item.max)]
		var price := price_of(item)
		card.button.text = "MAKS" if maxed else "Kupi: %d para" % price
		card.button.disabled = maxed or price > GameState.money
