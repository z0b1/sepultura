# Spawner_Enemies.gd
extends Node2D

@export var spawn_radius: float = 800.0 # Raggio a cui spawnare i nemici dal Duca
@export var spawn_interval = 0.5 # Intervallo di spawn, modificabile nell'Inspector
@export var enemy_scenes: Array[PackedScene] = [] # Trascina qui le tue scene Enemy.tscn e StrongEnemy.tscn nell'Inspector!

@onready var spawn_timer = $"Timer_SpawnEnemy" # Assicurati che il nodo Timer sia chiamato "Timer" come figlio di EnemySpawner
var game_node: Node # Utilizziamo Node per essere più generici, dato che Game.gd estende Node2D

func _ready():
	# Ottieni il riferimento al nodo Game
	game_node = get_tree().get_first_node_in_group("game_root")
	if not game_node:
		print("SPAWNER_ENEMIES: ERRORE GRAVE! Impossibile trovare il nodo Game nel gruppo 'game_root'. Assicurati che il nodo Game sia nel gruppo corretto.")
		return

	# Inizializza il timer, ma non lo avviare ancora
	if spawn_timer:
		spawn_timer.wait_time = spawn_interval
		# il Timer verrà avviato da Game.gd tramite start_spawning().

# Metodo pubblico che Game.gd chiamerà per avviare lo spawn
func start_spawning():
	if spawn_timer:
		spawn_timer.start()

# Logica per spawnare un singolo nemico
func _spawn_single_enemy(enemy_scene_to_spawn: PackedScene):
	if not enemy_scene_to_spawn:
		return
	if not game_node:
		return

	var new_enemy = enemy_scene_to_spawn.instantiate()

	# Recupera il riferimento al Duca (player)
	# Se è figlio diretto del nodo Game (se Game lo gestisce)
	var duca_node = game_node.get_node("Duca") if game_node.has_node("Duca") else null
	
	# Se non è un figlio diretto, cerchiamo nel gruppo "player" (fallback robusto)
	if not duca_node:
		duca_node = get_tree().get_first_node_in_group("player")
		if not duca_node: # Se ancora non trovato, è un errore grave:
			print("SPAWNER_ENEMIES: ERRORE GRAVE! Impossibile trovare il nodo Duca nel gruppo 'player'.")
			new_enemy.queue_free() # Evita di spawnare un nemico senza target
			return

	# Passa il riferimento al Duca (player) al nemico
	if duca_node and new_enemy.has_method("set_target"):
		new_enemy.set_target(duca_node)
	else:
		print("SPAWNER_ENEMIES: ATTENZIONE! Il nemico spawnato non ha la funzione set_target().") # Avviso utile

	# Passa il riferimento al nodo Game al nemico
	if new_enemy.has_method("set_game_node_reference"):
		new_enemy.set_game_node_reference(game_node) # Passa il riferimento al nodo Game, non a se stesso (Spawner)
	else:
		print("SPAWNER_ENEMIES: ERRORE! Il nemico non ha la funzione set_game_node_reference!")

# Determina una posizione di spawn casuale attorno al Duca
	var random_angle = randf_range(0, TAU) # TAU è 2 * PI, un cerchio completo in radianti
	var spawn_pos_offset = Vector2(cos(random_angle), sin(random_angle)) * spawn_radius

# Ottieni la posizione attuale del Duca. Se il Duca non esiste (improbabile), spawniamo al centro della viewport per sicurezza
	var duca_position = Vector2.ZERO
	if duca_node:
		duca_position = duca_node.global_position
	else:
		duca_position = get_viewport_rect().size / 2.0 # Fallback se Duca non trovato

# La posizione di spawn è la posizione del Duca più l'offset casuale
	var spawn_pos = duca_position + spawn_pos_offset

	new_enemy.global_position = spawn_pos
	game_node.add_child(new_enemy) # Aggiungi il nemico come figlio del nodo Game

# Questa funzione viene chiamata OGNI VOLTA che il Timer scade
func _on_Timer_Spawn_timeout(): # Assicurati che il nome sia "Timer", non "SpawnTimer" come nel vecchio script
	if enemy_scenes.is_empty():
		print("SPAWNER_ENEMIES: ERRORE! Nessuna scena nemica assegnata a 'enemy_scenes' nell'Inspector per lo spawn.")
		return
	# Scegli una scena nemica casuale dall'array
	var chosen_enemy_scene = enemy_scenes[randi() % enemy_scenes.size()]
	_spawn_single_enemy(chosen_enemy_scene) # Chiama la funzione interna per spawnare il nemico

# Funzione per fermare lo spawner, va chiamata dal game.gd
func stop_spawning():
	if spawn_timer:
		spawn_timer.stop()
		print("SPAWNER_ENEMIES: Spawner fermato.") # Debug
	set_process(false) # Disabilita _process (se usato)
	set_physics_process(false) # Disabilita _physics_process (se usato)
