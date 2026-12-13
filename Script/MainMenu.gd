# MainMenu.gd (also used by the Victory screen, with is_victory = true)
extends Control

@export var is_victory: bool = false


func _ready() -> void:
	get_tree().paused = false
	if is_victory:
		GameState.music.play_victory()
	else:
		GameState.music.play_menu()
	_decorate()
	for l in $Center/VBox.get_children():
		if l is Label:
			l.text = l.text.replace("\r", "") # Windows line endings in the .tscn would show as empty lines
	$Center/VBox/StartButton.grab_focus()
	if not is_victory:
		_use_logo()
		_build_endless_button()
		_build_level_select() # skins are bought in the shop during a run, every run starts as maca
	_add_time_line()


# The logo picture instead of the text title (main menu only).
func _use_logo() -> void:
	var title: Label = $Center/VBox/Title
	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.texture = load("res://Assets/Images/logosepultura.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.custom_minimum_size = Vector2(560, 156)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_sibling(logo)
	title.hide()
	_logo = logo


# Speedrun: best time in the menu, this run's time on the victory screen.
func _add_time_line() -> void:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", preload("res://Assets/Fonts/Bungee.ttf"))
	l.add_theme_color_override("font_color", Color(0.75, 0.92, 1))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	if is_victory:
		l.add_theme_font_size_override("font_size", 26)
		if GameState.run_official:
			l.text = "VREME: " + GameState.format_time(GameState.last_run_time)
			if GameState.last_run_record:
				l.text += "\nNOVI REKORD!"
				l.add_theme_color_override("font_color", Color(1, 0.83, 0.1))
			elif GameState.best_time > 0.0:
				l.text += "\nrekord: " + GameState.format_time(GameState.best_time)
		else:
			l.text = "VREME: %s (vežba)" % GameState.format_time(GameState.last_run_time)
	else:
		var records: Array[String] = []
		if GameState.best_time > 0.0:
			records.append("NAJBOLJE VREME  " + GameState.format_time(GameState.best_time))
		if GameState.best_kills > 0:
			records.append("BESKONAČNI RED  %d ubijenih, talas %d" % [GameState.best_kills, GameState.best_wave])
		if records.is_empty():
			return
		l.add_theme_font_size_override("font_size", 18)
		l.text = "\n".join(records)
	var vbox: VBoxContainer = $Center/VBox
	vbox.add_child(l)
	vbox.move_child(l, $Center/VBox/Spacer.get_index())


func _on_start_button_pressed() -> void:
	GameState.start_game()


func _on_quit_button_pressed() -> void:
	get_tree().quit()


func _on_menu_button_pressed() -> void:
	GameState.go_to_menu()


# --- endless mode ---
var _mode_row: HBoxContainer

func _build_endless_button() -> void:
	var vbox: VBoxContainer = $Center/VBox
	var btn := Button.new()
	btn.text = "Beskonačni red"
	btn.tooltip_text = "Talas za talasom, sa kratkom pauzom za prodavnicu. Koliko njih možeš da oboriš?"
	btn.custom_minimum_size = Vector2(270, 0)
	btn.add_theme_font_size_override("font_size", 28)
	btn.pressed.connect(GameState.start_endless)
	# shares a row with the level select, four buttons on top of each other don't fit
	_mode_row = HBoxContainer.new()
	_mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_mode_row.add_theme_constant_override("separation", 12)
	_mode_row.add_child(btn)
	vbox.add_child(_mode_row)
	vbox.move_child(_mode_row, $Center/VBox/QuitButton.get_index())


# --- level select ---
var _level_box: HBoxContainer

func _build_level_select() -> void:
	var vbox: VBoxContainer = $Center/VBox
	var open_btn := Button.new()
	open_btn.text = "Izaberi nivo"
	open_btn.custom_minimum_size = Vector2(270, 0)
	open_btn.add_theme_font_size_override("font_size", 28)
	_mode_row.add_child(open_btn)

	_level_box = HBoxContainer.new()
	_level_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_level_box.add_theme_constant_override("separation", 8)
	_level_box.visible = false
	vbox.add_child(_level_box)
	vbox.move_child(_level_box, _mode_row.get_index() + 1)
	for i in range(1, GameState.LEVEL_COUNT + 1):
		var b := Button.new()
		var unlocked := i <= GameState.highest_level
		b.text = str(i) if unlocked else "-"
		b.tooltip_text = "Nivo %d" % i
		b.disabled = not unlocked
		b.custom_minimum_size = Vector2(52, 52)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(GameState.start_level.bind(i))
		_level_box.add_child(b)
	open_btn.pressed.connect(func():
		_level_box.visible = not _level_box.visible
		if _level_box.visible:
			_level_box.get_child(0).grab_focus()
	)


# --- skin picker: cycles through the skins you already bought in the shop ---
func _build_skin_button() -> void:
	var vbox: VBoxContainer = $Center/VBox
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(280, 0)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 22)
	vbox.add_child(btn)
	vbox.move_child(btn, $Center/VBox/QuitButton.get_index())
	var refresh := func():
		var data := GameState.skin_data()
		btn.text = "Lik: %s" % data.name
		btn.tooltip_text = "%s\n%s" % [data.buff, data.nerf]
	refresh.call()
	btn.disabled = GameState.owned_skins.size() < 2
	btn.pressed.connect(func():
		var i := GameState.owned_skins.find(GameState.skin)
		GameState.select_skin(GameState.owned_skins[(i + 1) % GameState.owned_skins.size()])
		refresh.call()
		_update_hero()
	)


# --- decoration: shop floor, Maxi stripes, your character and the yapping cashier ---
var _hero: TextureRect
var _logo: TextureRect
var _cashier: TextureRect
var _time := 0.0

func _decorate() -> void:
	var floor_tiles := Control.new()
	floor_tiles.set_anchors_preset(Control.PRESET_FULL_RECT)
	floor_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_tiles.draw.connect(func():
		var size := floor_tiles.size
		var tile := 48.0
		for x in int(size.x / tile) + 1:
			for y in int(size.y / tile) + 1:
				if (x + y) % 2 == 0:
					floor_tiles.draw_rect(Rect2(x * tile, y * tile, tile, tile), Color(1, 1, 1, 0.025))
		# Maxi stripes top and bottom
		floor_tiles.draw_rect(Rect2(0, 0, size.x, 14), Color(0.86, 0.09, 0.12))
		floor_tiles.draw_rect(Rect2(0, 14, size.x, 4), Color(1, 0.83, 0.1))
		floor_tiles.draw_rect(Rect2(0, size.y - 18, size.x, 4), Color(1, 0.83, 0.1))
		floor_tiles.draw_rect(Rect2(0, size.y - 14, size.x, 14), Color(0.86, 0.09, 0.12))
	)
	add_child(floor_tiles)
	move_child(floor_tiles, $Background.get_index() + 1)

	_hero = _side_picture(Vector2(60, 0), Vector2(220, 220))
	_update_hero()
	_cashier = _side_picture(Vector2(-280, 0), Vector2(220, 220))
	_cashier.texture = load("res://Assets/Images/Enemies/kasirka.png")
	_cashier.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var bubble := Label.new()
	bubble.text = "...i onda ja\nnjoj kažem..."
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.add_theme_font_size_override("font_size", 16)
	bubble.add_theme_color_override("font_color", Color(0.1, 0.08, 0.08))
	bubble.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	var bubble_box := StyleBoxFlat.new()
	bubble_box.bg_color = Color(1, 0.98, 0.92)
	bubble_box.set_corner_radius_all(10)
	bubble_box.set_content_margin_all(8)
	bubble.add_theme_stylebox_override("normal", bubble_box)
	bubble.position = Vector2(10, -20)
	_cashier.add_child(bubble)


# A big picture at the left (offset.x > 0) or right (offset.x < 0) edge, vertically centered.
func _side_picture(offset: Vector2, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var right := offset.x < 0.0
	r.anchor_left = 1.0 if right else 0.0
	r.anchor_right = r.anchor_left
	r.anchor_top = 0.5
	r.anchor_bottom = 0.5
	r.offset_left = offset.x
	r.offset_right = offset.x + size.x
	r.offset_top = -size.y / 2.0 + 60.0
	r.offset_bottom = size.y / 2.0 + 60.0
	r.pivot_offset = size / 2.0
	add_child(r)
	return r


func _update_hero() -> void:
	if _hero == null:
		return
	var data := GameState.skin_data()
	if data.has("texture"):
		var atlas := AtlasTexture.new()
		atlas.atlas = load(data.texture)
		atlas.region = data.region
		_hero.texture = atlas
		_hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		_hero.texture = load("res://Assets/Images/Player/macaSaPivom.png")
		_hero.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _process(delta: float) -> void:
	_time += delta
	var title: Control = _logo if _logo else $Center/VBox/Title
	title.pivot_offset = title.size / 2.0
	title.rotation = sin(_time * 1.6) * 0.035              # drunk wobble
	title.scale = Vector2.ONE * (1.0 + sin(_time * 3.2) * 0.015)
	if _hero:
		_hero.rotation = sin(_time * 2.0) * 0.08
	if _cashier:
		_cashier.rotation = sin(_time * 7.0) * 0.02         # yapping
