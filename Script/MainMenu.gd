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


func _on_start_button_pressed() -> void:
	GameState.start_game()


func _on_quit_button_pressed() -> void:
	get_tree().quit()


func _on_menu_button_pressed() -> void:
	GameState.go_to_menu()
