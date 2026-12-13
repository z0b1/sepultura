# PauseMenu.gd
# Pause screen (ESC), built in code: buttons on the left, the controls on the right.
extends CanvasLayer

const HUDScript := preload("res://Script/HUD.gd")
const CONTROLS := [
	["W A S D", "kretanje"],
	["MIŠ", "nišan"],
	["LEVI KLIK", "baci limenku"],
	["R", "novi šestopak"],
	["DESNI KLIK", "mućkana limenka"],
	["SPACE", "trk"],
]

var resume_button: Button
var _controls_box: VBoxContainer
var _settings: Control


func _ready() -> void:
	_build()
	hide()


func _unhandled_input(event: InputEvent) -> void:
	# ESC again resumes (the Level can't hear input while the tree is paused)
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide_pause_menu()


func show_pause_menu() -> void:
	get_tree().paused = true
	_fill_controls()
	show()
	resume_button.grab_focus()


func hide_pause_menu() -> void:
	get_tree().paused = false
	hide()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.03, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	center.add_child(col)

	var title := Label.new()
	title.text = "PAUZA"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	col.add_child(row)

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(buttons)
	resume_button = _button("Nastavi", hide_pause_menu)
	buttons.add_child(resume_button)
	var settings_button := _button("Podešavanja", func():
		col.hide()
		_settings.open()
	)
	buttons.add_child(settings_button)
	buttons.add_child(_button("Glavni meni", GameState.go_to_menu))
	buttons.add_child(_button("Izađi iz igre", func(): get_tree().quit()))

	var card := PanelContainer.new()
	row.add_child(card)
	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override("separation", 8)
	card.add_child(_controls_box)

	_settings = preload("res://Script/SettingsPanel.gd").new()
	center.add_child(_settings)
	_settings.closed.connect(func():
		col.show()
		settings_button.grab_focus()
	)


func _fill_controls() -> void:
	for c in _controls_box.get_children():
		c.queue_free()
	var head := Label.new()
	head.text = "KONTROLE"
	head.add_theme_font_override("font", preload("res://Assets/Fonts/Bungee.ttf"))
	head.add_theme_font_size_override("font_size", 18)
	head.add_theme_color_override("font_color", Color(1, 0.83, 0.1))
	_controls_box.add_child(head)
	var list := CONTROLS.duplicate()
	for a in GameState.ABILITIES:
		if GameState.has_ability(a.id) and a.key != "":
			list.append([a.key, a.name.to_lower()])
	for entry in list:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var cap := HUDScript.key_cap(entry[0], 15)
		cap.custom_minimum_size = Vector2(118, 0)
		line.add_child(cap)
		var l := Label.new()
		l.text = entry[1]
		l.add_theme_font_size_override("font_size", 18)
		line.add_child(l)
		_controls_box.add_child(line)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 0)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(action)
	return b
