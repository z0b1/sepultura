# SettingsPanel.gd
# Volume, fullscreen and screen shake. The main menu and the pause menu show it; the values are in Settings.gd.
extends PanelContainer

signal closed

const YELLOW := Color(1, 0.83, 0.1)

var _first_button: Button
var _volume_pips := {} # setting -> Label
var _switches := {}    # setting -> Button


func _ready() -> void:
	custom_minimum_size = Vector2(500, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	var title := Label.new()
	title.text = "PODEŠAVANJA"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_add_volume(col, "music", "Muzika")
	_add_volume(col, "sfx", "Zvukovi")
	_add_switch(col, "fullscreen", "Ceo ekran (F11)")
	_add_switch(col, "shake", "Trešenje ekrana")
	var back := _button("Nazad", 220)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	col.add_child(back)
	GameState.settings.changed.connect(_refresh) # F11 can change it too
	_refresh()
	hide()


func open() -> void:
	show()
	_first_button.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled() # ESC goes back one step, not out of the pause menu
		close()


func _add_volume(col: Control, setting: String, text: String) -> void:
	var row := _row(col, text)
	var less := _button("−", 46)
	less.pressed.connect(_change_volume.bind(setting, -1))
	row.add_child(less)
	var pips := Label.new()
	pips.add_theme_color_override("font_color", YELLOW)
	pips.add_theme_font_size_override("font_size", 18)
	row.add_child(pips)
	var more := _button("+", 46)
	more.pressed.connect(_change_volume.bind(setting, 1))
	row.add_child(more)
	_volume_pips[setting] = pips
	if _first_button == null:
		_first_button = less


func _add_switch(col: Control, setting: String, text: String) -> void:
	var b := _button("", 110)
	b.pressed.connect(func(): GameState.settings.change(setting, not GameState.settings.values[setting]))
	_row(col, text).add_child(b)
	_switches[setting] = b


func _change_volume(setting: String, by: int) -> void:
	var volume := clampi(int(GameState.settings.values[setting]) + by, 0, GameState.settings.VOLUME_STEPS)
	GameState.settings.change(setting, volume)


func _refresh() -> void:
	var steps: int = GameState.settings.VOLUME_STEPS
	for setting in _volume_pips:
		var volume := int(GameState.settings.values[setting])
		_volume_pips[setting].text = "●".repeat(volume) + "○".repeat(steps - volume)
	for setting in _switches:
		_switches[setting].text = "Da" if GameState.settings.values[setting] else "Ne"


func _row(col: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func _button(text: String, width: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 0)
	b.add_theme_font_size_override("font_size", 20)
	return b
