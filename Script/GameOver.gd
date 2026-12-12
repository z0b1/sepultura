# GameOver.gd
extends CanvasLayer


func _ready() -> void:
	$ButtonsContainer/RestartButton.grab_focus()


func _on_restart_button_pressed() -> void:
	GameState.restart_level()


func _on_menu_button_pressed() -> void:
	GameState.go_to_menu()


func _on_quit_button_pressed() -> void:
	get_tree().quit()
