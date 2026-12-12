# Spawner_Entities.gd
extends Node2D

@export var spawn_interval_min = 3.0 # Intervallo minimo di spawn
@export var spawn_interval_max = 7.0 # Intervallo massimo di spawn (per variazione)
@export var entity_scenes: Array[PackedScene] = [] # Trascina qui le tue scene di Ammo, Barili, Casse, Monoliti!
@export var spawn_radius: float = 800.0 # Raggio dal Duca a cui spawnare le entità

@onready var spawn_timer = $"Timer_SpawnEntity"
var game_node: Node # Riferimento al nodo Game

func _ready():
	# Ottieni il riferimento al nodo Game
	game_node = get_tree().get_first_node_in_group("game_root")
	if not game_node:
		print("SPAWNER_ENTITIES: ERRORE GRAVE! Impossibile trovare il nodo Game nel gruppo 'game_root'.")
		return

	if spawn_timer:
		spawn_timer.wait_time = randf_range(spawn_interval_min, spawn_interval_max)
		spawn_timer.timeout.connect(Callable(self, "_on_Timer_SpawnEntity_timeout"))
	else:
		print("SPAWNER_ENTITIES: ERRORE GRAVE! Nodo Timer non trovato come figlio di Entity_Spawner!")

func start_spawning():
	if spawn_timer:
		spawn_timer.start()
	else:
		print("ENTITY_SPAWNER: ERRORE! Impossibile avviare lo spawner entità: Timer non trovato.")

func _spawn_single_entity(entity_scene_to_spawn: PackedScene):
	if not entity_scene_to_spawn:
		return
	if not game_node:
		return

	var new_entity = entity_scene_to_spawn.instantiate()
	# Recupera il riferimento al Duca (player)
	# figlio diretto del nodo Game (se Game lo gestisce)
	var duca_node = game_node.get_node("Duca") if game_node.has_node("Duca") else null

	# Se non è un figlio diretto, cerchiamo nel gruppo "player" (il fallback robusto)
	if not duca_node:
		duca_node = get_tree().get_first_node_in_group("player")
		if not duca_node: # Se ancora non trovato, è un errore grave:
			print("SPAWNER_ENTITIES: ERRORE GRAVE! Impossibile trovare il nodo Duca nel gruppo 'player'.")
			new_entity.queue_free() # Evita di spawnare un'entità senza target
			return

	# Passa il riferimento al Duca (target_node in entity) all'entità per il despawn
	if duca_node and new_entity.has_method("set_target"):
		new_entity.set_target(duca_node)
	else:
		print("SPAWNER_ENTITIES: ATTENZIONE! L'entità spawnata non ha la funzione set_target().") # Avviso utile

	# Passa il riferimento al nodo Game all'entità (game_node_reference nell'entity)
	if new_entity.has_method("set_game_node_reference"):
		new_entity.set_game_node_reference(game_node)
	else:
		print("SPAWNER_ENTITIES: ATTENZIONE! L'entità spawnata non ha la funzione set_game_node_reference().") # Avviso utile

	# Ottieni la posizione attuale del Duca.
	var duca_position = Vector2.ZERO
	if duca_node:
		duca_position = duca_node.global_position
	else:
		# Fallback se Duca non trovato, spawn al centro della viewport (dovrebbe essere raro)
		duca_position = get_viewport_rect().size / 2.0
	
	# Determina una posizione di spawn casuale attorno al Duca
	var random_angle = randf_range(0, TAU) # TAU è 2 * PI, un cerchio completo in radianti
	var spawn_pos_offset = Vector2(cos(random_angle), sin(random_angle)) * spawn_radius
	var spawn_pos = duca_position + spawn_pos_offset # La posizione di spawn è la posizione del Duca più l'offset casuale

	new_entity.global_position = spawn_pos
	game_node.add_child(new_entity) # Aggiungi l'entità come figlio del nodo Game

func _on_Timer_SpawnEntity_timeout():
	if entity_scenes.is_empty():
		print("ENTITY_SPAWNER: ERRORE! Nessuna scena entità assegnata a 'entity_scenes' nell'Inspector.")
		return

	# Scegli una scena entità casuale dall'array
	var chosen_entity_scene = entity_scenes[randi() % entity_scenes.size()]
	_spawn_single_entity(chosen_entity_scene)

	# Ricalcola il tempo del timer per il prossimo spawn (variazione)
	spawn_timer.wait_time = randf_range(spawn_interval_min, spawn_interval_max)
	spawn_timer.start() # Ri-avvia il timer

# Funzione per fermare lo spawner, va chiamata dal game.gd
func stop_spawning():
	if spawn_timer:
		spawn_timer.stop()
		print("SPAWNER: Spawner fermato.") # Debug
	set_process(false) # Disabilita _process (se usato)
	set_physics_process(false) # Disabilita _physics_process (se usato)
