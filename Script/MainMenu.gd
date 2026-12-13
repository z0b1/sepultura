# MainMenu.gd (also used by the Victory screen, with is_victory = true)
extends Control

@export var is_victory: bool = false


func _ready() -> void:
	get_tree().paused = false
	if is_victory:
		GameState.music.play_victory()
	else:
		GameState.music.play_menu()
	$Center/VBox/StartButton.grab_focus()
	if not is_victory:
		_build_level_select()


func _on_start_button_pressed() -> void:
	GameState.start_game()


func _on_quit_button_pressed() -> void:
	get_tree().quit()


func _on_menu_button_pressed() -> void:
	GameState.go_to_menu()


# --- level select ---
var _level_box: HBoxContainer

func _build_level_select() -> void:
	var vbox: VBoxContainer = $Center/VBox
	var open_btn := Button.new()
	open_btn.text = "Izaberi nivo"
	open_btn.custom_minimum_size = Vector2(280, 0)
	open_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	open_btn.add_theme_font_size_override("font_size", 28)
	vbox.add_child(open_btn)
	vbox.move_child(open_btn, $Center/VBox/QuitButton.get_index())

	_level_box = HBoxContainer.new()
	_level_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_level_box.add_theme_constant_override("separation", 8)
	_level_box.visible = false
	vbox.add_child(_level_box)
	vbox.move_child(_level_box, open_btn.get_index() + 1)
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
	var info := Label.new()
	info.text = "Pare: %d" % GameState.money
	info.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	_level_box.add_child(info)
	open_btn.pressed.connect(func():
		_level_box.visible = not _level_box.visible
		if _level_box.visible:
			_level_box.get_child(0).grab_focus()
	)
