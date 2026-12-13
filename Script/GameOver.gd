# GameOver.gd
extends CanvasLayer


func _ready() -> void:
	# Space is also the dash: without a pause the last dash would press the button
	get_tree().create_timer(1.0).timeout.connect($ButtonsContainer/RestartButton.grab_focus)
	if GameState.endless:
		$SubLabel.text = "Ubijeno: %d   ·   talas %d   ·   " % [GameState.kills, GameState.current_level]
		$SubLabel.text += "NOVI REKORD!" if GameState.kills_record else "rekord: %d" % GameState.best_kills


func _on_restart_button_pressed() -> void:
	GameState.restart_level()


func _on_menu_button_pressed() -> void:
	GameState.go_to_menu()


func _on_quit_button_pressed() -> void:
	get_tree().quit()
