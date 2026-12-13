# Shop.gd
# The shop between levels: spend "pare" on permanent upgrades, then go to the next level.
# The effects are applied in Player_Drunk._apply_upgrades().
# The "Skinovi" tab sells player skins (GameState.SKINS).
# The "Dodaci" tab sells accessories to wear, only for looks (GameState.ACCESSORIES).
# In endless mode you only have GameState.ENDLESS_SHOP_TIME seconds, then the next wave starts by itself.
# Names, prices and icons are in GameState.gd: UPGRADES, SKINS and ACCESSORIES.
extends Control

var _money_label: Label
var _cards := {} # upgrade id -> {"panel", "label", "button"}
var _skin_cards := {} # skin id -> {"button": Button, "panel": PanelContainer}
var _accessory_cards := {} # accessory id -> {"panel", "label", "button"}
var _upgrade_grid: GridContainer
var _skin_row: HBoxContainer
var _accessory_grid: GridContainer
var _tab_buttons: Array = []
var _difficulty_label: Label
var _timer_label: Label
var _time_left := 0.0 # endless mode only
var _countdown: Label
var _leaving := false
var _next_button: Button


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
	var deco := Control.new() # Maxi stripes + floor tiles, same as the main menu
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.draw.connect(func():
		for x in int(deco.size.x / 48.0) + 1:
			for y in int(deco.size.y / 48.0) + 1:
				if (x + y) % 2 == 0:
					deco.draw_rect(Rect2(x * 48, y * 48, 48, 48), Color(1, 1, 1, 0.025))
		deco.draw_rect(Rect2(0, 0, deco.size.x, 10), Color(0.86, 0.09, 0.12))
		deco.draw_rect(Rect2(0, 10, deco.size.x, 3), Color(1, 0.83, 0.1))
		deco.draw_rect(Rect2(0, deco.size.y - 13, deco.size.x, 3), Color(1, 0.83, 0.1))
		deco.draw_rect(Rect2(0, deco.size.y - 10, deco.size.x, 10), Color(0.86, 0.09, 0.12))
	)
	add_child(deco)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	center.add_child(root)

	var title := _label("PRODAVNICA", 50, Color(0.86, 0.09, 0.12))
	title.theme_type_variation = &"TitleLabel"
	root.add_child(title)

	# one row: tabs on the left, money on the right
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	root.add_child(bar)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	bar.add_child(tabs)
	var group := ButtonGroup.new()
	for t in ["Pojačanja", "Skinovi", "Dodaci"]:
		var tb := Button.new()
		tb.text = t
		tb.toggle_mode = true
		tb.button_group = group
		tb.custom_minimum_size = Vector2(150, 0)
		tb.add_theme_font_size_override("font_size", 18)
		tb.pressed.connect(_show_tab.bind(_tab_buttons.size()))
		tabs.add_child(tb)
		_tab_buttons.append(tb)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var money := PanelContainer.new()
	money.add_theme_stylebox_override("panel", _card_style(Color(1, 0.83, 0.1)))
	bar.add_child(money)
	var money_row := HBoxContainer.new()
	money_row.add_theme_constant_override("separation", 8)
	money.add_child(money_row)
	var coin := TextureRect.new()
	coin.texture = load("res://Assets/Images/Entities/novac.png")
	coin.custom_minimum_size = Vector2(40, 26)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	money_row.add_child(coin)
	_money_label = _label("", 22, Color(1, 0.85, 0.2))
	_money_label.add_theme_font_override("font", preload("res://Assets/Fonts/Bungee.ttf"))
	money_row.add_child(_money_label)
	_difficulty_label = _label("", 15, Color(1, 0.5, 0.45))
	_difficulty_label.tooltip_text = "Što si jači, to su i oni jači. Napad im diže HP, odbrana im diže štetu."
	_difficulty_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_difficulty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_difficulty_label)
	bar.move_child(_difficulty_label, spacer.get_index() + 1)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)
	for item in GameState.UPGRADES:
		grid.add_child(_make_card(item))
	_upgrade_grid = grid

	_skin_row = HBoxContainer.new()
	_skin_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_skin_row.add_theme_constant_override("separation", 12)
	root.add_child(_skin_row)
	for sk in GameState.SKINS:
		_skin_row.add_child(_make_skin_card(sk))

	_accessory_grid = GridContainer.new()
	_accessory_grid.columns = 3 if GameState.ACCESSORIES.size() <= 9 else 4 # there is room for three rows
	_accessory_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_accessory_grid.add_theme_constant_override("h_separation", 10)
	_accessory_grid.add_theme_constant_override("v_separation", 10)
	root.add_child(_accessory_grid)
	for a in GameState.ACCESSORIES:
		_accessory_grid.add_child(_make_accessory_card(a))
	_show_tab(0)

	var next := Button.new()
	next.text = "Kreni na nivo %d/%d  →" % [GameState.current_level, GameState.LEVEL_COUNT]
	if GameState.endless:
		next.text = "Kreni na talas %d  →" % GameState.current_level
	next.custom_minimum_size = Vector2(340, 0)
	next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	next.add_theme_font_size_override("font_size", 24)
	next.pressed.connect(_leave)
	root.add_child(next)
	_next_button = next
	# Space brings you here, so without a pause a second press would skip the shop
	get_tree().create_timer(1.0).timeout.connect(_focus_next_button)

	var menu := Button.new() # in the corner, far from the other buttons: it ends the run
	menu.text = "Glavni meni"
	menu.add_theme_font_size_override("font_size", 15)
	menu.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	menu.offset_left = 20
	menu.offset_top = -26
	menu.offset_bottom = -26
	menu.pressed.connect(GameState.go_to_menu)
	add_child(menu)

	# speedrun timer keeps running in the shop
	_timer_label = _label("", 18, Color(0.75, 0.92, 1))
	_timer_label.add_theme_font_override("font", preload("res://Assets/Fonts/Bungee.ttf"))
	_timer_label.position = Vector2(20, 22)
	add_child(_timer_label)

	if GameState.endless:
		_time_left = GameState.ENDLESS_SHOP_TIME
		_countdown = _label("", 44, Color.WHITE)
		_countdown.add_theme_font_override("font", preload("res://Assets/Fonts/Bungee.ttf"))
		_countdown.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_countdown.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_countdown.offset_right = -24
		_countdown.offset_top = 18
		_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(_countdown)


func _process(delta: float) -> void:
	if GameState.endless:
		_timer_label.text = "UBIJENO %d" % GameState.kills
		var before := ceili(_time_left)
		_time_left = maxf(0.0, _time_left - delta)
		_countdown.text = "%d" % ceili(_time_left)
		# the last 5 seconds: ticking, red and blinking
		if ceili(_time_left) < before and ceili(_time_left) in range(1, 6):
			GameState.sfx.play("tick")
		var hurry := _time_left <= 5.0
		_countdown.add_theme_color_override("font_color", Color(1, 0.25, 0.2) if hurry else Color.WHITE)
		_countdown.modulate.a = 0.45 if hurry and fmod(_time_left, 0.5) < 0.2 else 1.0
		if _time_left <= 0.0:
			_leave()
		return
	_timer_label.text = GameState.format_time(GameState.run_time) if GameState.run_active else ""


func _focus_next_button() -> void:
	if get_viewport().gui_get_focus_owner() == null:
		_next_button.grab_focus()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	GameState.continue_to_level()


func _make_card(item: Dictionary) -> Control:
	var card := _small_card(item.name, item.desc, load(item.icon), CanvasItem.TEXTURE_FILTER_LINEAR, Color(0.05, 0.04, 0.04))
	card.label.add_theme_font_size_override("font_size", 18) # level pips
	card.button.pressed.connect(_buy.bind(item))
	_cards[item.id] = card
	return card.panel


func _make_accessory_card(a: Dictionary) -> Control:
	var picture := AtlasTexture.new()
	picture.atlas = load(a.icon)
	picture.region = a.region
	var smooth: bool = a.get("smooth", false)
	var card := _small_card(a.name, a.desc, picture, CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST,
		Color(0.5, 0.43, 0.4)) # light, some of them are black
	card.label.text = GameState.ACCESSORY_SLOTS[a.slot]
	card.button.pressed.connect(_accessory_pressed.bind(a.id))
	_accessory_cards[a.id] = card
	return card.panel


# Picture on the left, name and text next to it, a yellow label and a button below.
func _small_card(title: String, text: String, picture: Texture2D, filter: CanvasItem.TextureFilter, icon_color: Color) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(262, 0)
	panel.add_theme_stylebox_override("panel", _card_style(Color(0.86, 0.09, 0.12)))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	var icon_bg := PanelContainer.new()
	var icon_style := StyleBoxFlat.new()
	icon_style.bg_color = icon_color
	icon_style.set_corner_radius_all(6)
	icon_style.set_content_margin_all(4)
	icon_bg.add_theme_stylebox_override("panel", icon_style)
	top.add_child(icon_bg)
	var icon := TextureRect.new()
	icon.texture = picture
	icon.custom_minimum_size = Vector2(52, 52)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = filter
	icon_bg.add_child(icon)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -4)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(texts)
	var name_label := _label(title, 18, Color.WHITE)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	texts.add_child(name_label)
	var desc := _label(text, 13, Color(0.75, 0.72, 0.72))
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(170, 0)
	texts.add_child(desc)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	box.add_child(bottom)
	var label := _label("", 14, Color(1, 0.83, 0.1))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bottom.add_child(label)
	var button := Button.new()
	button.custom_minimum_size = Vector2(120, 0)
	button.add_theme_font_size_override("font_size", 15)
	bottom.add_child(button)
	return {"panel": panel, "label": label, "button": button}


func _show_tab(index: int) -> void:
	_tab_buttons[index].button_pressed = true
	_upgrade_grid.visible = index == 0
	_skin_row.visible = index == 1
	_accessory_grid.visible = index == 2


func _card_style(border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.17, 0.14, 0.15)
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	return style


func _make_skin_card(sk: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 0)
	panel.add_theme_stylebox_override("panel", _card_style(Color(0.86, 0.09, 0.12)))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var icon := TextureRect.new()
	var tex: Texture2D = load(sk.icon)
	if sk.has("region"):
		var atlas := AtlasTexture.new() # crop the empty border so the little pixel skins show big
		atlas.atlas = tex
		atlas.region = sk.region
		tex = atlas
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.texture = tex
	icon.custom_minimum_size = Vector2(110, 110)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(icon)
	box.add_child(_label(sk.name, 20, Color.WHITE))
	for line in [[sk.buff, Color(0.55, 1, 0.5)], [sk.nerf, Color(1, 0.45, 0.4)]]:
		var l := _label(line[0], 14, line[1])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(230, 0)
		box.add_child(l)
	var btn := Button.new()
	btn.add_theme_font_size_override("font_size", 16)
	btn.pressed.connect(_skin_pressed.bind(sk.id))
	box.add_child(btn)
	_skin_cards[sk.id] = {"button": btn, "panel": panel}
	return panel


func _skin_pressed(id: String) -> void:
	if GameState.owns_skin(id):
		GameState.select_skin(id)
	elif GameState.buy_skin(id):
		GameState.sfx.play("buy")
	_refresh()


func _accessory_pressed(id: String) -> void:
	if GameState.owns_accessory(id):
		GameState.toggle_accessory(id)
	elif GameState.buy_accessory(id):
		GameState.sfx.play("buy")
	_refresh()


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
		GameState.sfx.play("buy")
	_refresh()


func _refresh() -> void:
	_money_label.text = str(GameState.money)
	_difficulty_label.text = GameState.difficulty_text()
	for item in GameState.UPGRADES:
		var card: Dictionary = _cards[item.id]
		var lvl := GameState.upgrade_level(item.id)
		var maxed := lvl >= int(item.max)
		card.label.text = "●".repeat(lvl) + "○".repeat(int(item.max) - lvl) # level pips
		var price := price_of(item)
		card.button.text = "MAKS" if maxed else "Kupi · %d" % price
		card.button.disabled = maxed or price > GameState.money
	for sk in GameState.SKINS:
		var sc: Dictionary = _skin_cards[sk.id]
		var owned := GameState.owns_skin(sk.id)
		var chosen: bool = GameState.skin == sk.id
		if chosen:
			sc.button.text = "IZABRAN"
		elif owned:
			sc.button.text = "Izaberi"
		else:
			sc.button.text = "Kupi · %d" % int(sk.price)
		sc.button.disabled = chosen or (not owned and int(sk.price) > GameState.money)
		sc.panel.add_theme_stylebox_override("panel",
			_card_style(Color(1, 0.85, 0.2) if chosen else Color(0.86, 0.09, 0.12)))
	for a in GameState.ACCESSORIES:
		var ac: Dictionary = _accessory_cards[a.id]
		var has_it := GameState.owns_accessory(a.id)
		var worn := GameState.wears_accessory(a.id)
		if worn:
			ac.button.text = "Skini"
		elif has_it:
			ac.button.text = "Stavi"
		else:
			ac.button.text = "Kupi · %d" % int(a.price)
		ac.button.disabled = not has_it and int(a.price) > GameState.money
		ac.panel.add_theme_stylebox_override("panel",
			_card_style(Color(1, 0.85, 0.2) if worn else Color(0.86, 0.09, 0.12)))
