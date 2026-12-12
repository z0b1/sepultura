# PauseMenu.gd
extends CanvasLayer

@onready var resume_button = $"MainContentContainer/ButtonContainer/ResumeButton"
@onready var quit_button = $"MainContentContainer/ButtonContainer/QuitButton"

func _ready():
	# Assicurati che il menu sia nascosto all'inizio
	hide()

func _unhandled_input(event):
	# ESC again resumes (the Level can't hear input while the tree is paused)
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide_pause_menu()

func _on_resume_button_pressed():
	# Riprendi il gioco
	get_tree().paused = false
	hide() # Nascondi il menu

func _on_quit_button_pressed():
	# Esci dal gioco
	get_tree().quit()

# Funzione per mostrare il menu e mettere in pausa il gioco
func show_pause_menu():
	get_tree().paused = true # Metti in pausa l'intero SceneTree
	show() # Mostra il menu
	# Puoi anche aggiungere un suono di pausa qui se vuoi!

# Funzione per nascondere il menu e riprendere il gioco (utile per toggle)
func hide_pause_menu():
	print("PAUSE_MENU: Pause Menu Hidden!") # Debug
	get_tree().paused = false # Riprendi il gioco
	hide() # Nascondi il menu
