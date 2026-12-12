extends Node2D

# --- VARIABILI @onready (UI e Nodi Principali) ---
@onready var pause_menu = $Layer_PauseMenu/PauseMenu 
@onready var health_bar = $Layer_HUD/HealthBar
@onready var score_label = $Layer_HUD/ScoreLabel
@onready var ammo_label = $Layer_HUD/AmmoLabel # Riferimento alla AmmoLabel nell'HUD!
@onready var duca_node = $Duca # Riferimento al nodo del Duca
@onready var enemy_spawner_instance = $"Spawner_Enemies" # riferimento al nodo EnemySpawner
@onready var entity_spawner_instance = $Spawner_Entities # riferimento al nodo Spawner_Entity
@onready var main_camera = $Duca/Camera_Player # Assicurati che il tuo nodo Camera2D si chiami proprio "Camera2D" nella scena
@onready var crack_effect = $Layer_Effects/CrackEffect # Percorso alla tua TextureRect per l'effetto crepa
@onready var coins_display = $Layer_HUD/Label_Coins # Assicurati che il percorso sia corretto!

# --- VARIABILI ESPORTATE (Configurazione Generale) ---
@export var screen_width = 1152 # Larghezza della tua viewport
@export var screen_height = 648 # Altezza della tua viewport
@export var margin_offset = 35 # Margine interno per l'area di gioco
# --- DROP RESOURCES ---
@export var coin_scene: PackedScene
@export var speed_boost_scene: PackedScene
@export var shield_scene: PackedScene
@export var rapid_fire_scene: PackedScene
@export var ammo_pickup_rifle_scene: PackedScene
@export var ammo_pickup_shotgun_scene: PackedScene
# --- TASSI DI DROP ---
@export var powerup_drop_chance: float = 0.2 # Probabilità che venga droppato UNO dei power ups
@export var powerup_probabilities: Array[float] = [0.2, 0.4, 0.0, 0.2, 0.2] # Probabilità INDIVIDUALE per Ogni power up

# --- VARIABILI INTERNE DEL GIOCO ---
var score = 0
var duca_coins: int = 0

var ProjectileScene: PackedScene # Precarica la scena del proiettile
var GameOverScene: PackedScene # Precarica la scena Game Over

# --- FUNZIONI DI INIZIALIZZAZIONE ---
func _ready():
	add_to_group("game_root")
	randomize() # Inizializza il generatore di numeri casuali

	# Precarica le scene (fai in modo che siano corrette)
	ProjectileScene = preload("res://Scenes/Projectile_Base.tscn")
	GameOverScene = preload("res://Scenes/GameOverScreen.tscn")

	# Inizializzazione e passaggio di riferimenti al Duca
	_initialize_duca() # quest DEVE essere prima di connettere il segnale

	# Connetti il segnale ammo_changed del Duca
	if duca_node and duca_node.has_signal("ammo_changed"):
		duca_node.ammo_changed.connect(Callable(self, "update_ammo_display"))
	
	# Connetti il segnale di esplosione dei barilotti alla funzione della telecamera
	for barrel in get_tree().get_nodes_in_group("explosive_barrels"):
		if barrel.has_signal("barrel_exploded_for_camera"):
			barrel.barrel_exploded_for_camera.connect(_on_barrel_explosion_camera_effect)

	# Aggiorna la UI iniziale
	update_score_display()
	# update_ammo_display() verrà chiamato automaticamente dal Duca quando si equipaggia l'arma iniziale

	if duca_node and duca_node.has_method("set_game_node_reference"):
		duca_node.set_game_node_reference(self)
	
	# Avvia lo spawner dei nemici
	if enemy_spawner_instance:
		enemy_spawner_instance.start_spawning()

	# Avvia lo spawner delle entità
	if entity_spawner_instance:
		entity_spawner_instance.start_spawning()

# --- FUNZIONI DI SETUP PRIVATE ---

func _initialize_duca():
	if not duca_node:
		print("GAME: ERRORE: Nodo Duca non trovato!")
		return

	# Imposta la posizione del Duca al centro della viewport.
	var current_viewport_size = get_viewport_rect().size # Ottiene le dimensioni della viewport QUI
	duca_node.global_position = Vector2(current_viewport_size.x / 2.0, current_viewport_size.y / 2.0)

	# Passa la scena del proiettile al Duca
	if duca_node.has_method("set_projectile_scene"):
		duca_node.set_projectile_scene(ProjectileScene)

	# Passa la HealthBar al Duca
	if duca_node.has_method("set_health_bar"):
		duca_node.set_health_bar(health_bar)

# --- FUNZIONI DI GIOCO ---
# funzione per aggiornre il display dei punti
func update_score_display():
	score_label.text = "Score: " + str(score)

# Funzione per aggiornare il display delle munizioni
func update_ammo_display(weapon_type_name: String, current_ammo: int, max_ammo: int):
	if ammo_label:
		if max_ammo == -1: # Munizioni infinite
			ammo_label.text = weapon_type_name + ": INF"
		else:
			ammo_label.text = weapon_type_name + ": " + str(current_ammo) + "/" + str(max_ammo)

# funzione per raccogliere monete
func on_coin_collected(value: int):
	duca_coins += value
	update_coins_display() # aggiorna contatore coin
	print("COINS: ", duca_coins) # debug

# Funzione per aggiornare il display delle monete
func update_coins_display():
	print("update_coins_display() chiamata.")
	if coins_display:
		coins_display.text = "Coins: " + str(duca_coins)
		print("Contatore monete aggiornato a: ", duca_coins)
	else:
		print("ERRORE: coins_display è null! Impossibile aggiornare la UI.")
		print("Percorso del nodo che Godot sta cercando: ", coins_display)

# Funzione per spawnare il drop quando muore il nemico
func spawn_drop(spawn_position: Vector2,  drop_type: String = ""):
	var drop_to_spawn: PackedScene = null
	
	if drop_type:
		# Se un drop_type è specificato, droppa quello senza casualità
		match drop_type:
			"Coin":
				drop_to_spawn = coin_scene
			"SpeedBoost":
				drop_to_spawn = speed_boost_scene
			"Shield":
				drop_to_spawn = shield_scene
			"RapidFire":
				drop_to_spawn = rapid_fire_scene
			"AmmoRifle":
				drop_to_spawn = ammo_pickup_rifle_scene
			"AmmoShotgun":
				drop_to_spawn = ammo_pickup_shotgun_scene
	else: # Altrimenti, usa la logica di drop casuale
	# Controlla se droppare un power-up (o una moneta con probabilità generica)
		if randf() < powerup_drop_chance:
			# Se decidiamo di droppare un power-up, ne scegliamo uno in base alle probabilità
			var available_powerups =  [
			speed_boost_scene,
			shield_scene,
			rapid_fire_scene,
			ammo_pickup_rifle_scene,
			ammo_pickup_shotgun_scene
		]
			var total_prob: float = 0.0
			var random_value = randf()

			# Iteriamo sulla lista per trovare il power-up corretto in base alle probabilità
			for i in range(available_powerups.size()):
				total_prob += powerup_probabilities[i]
				if random_value < total_prob and available_powerups[i]:
					drop_to_spawn = available_powerups[i]
					break
		else:
			# Altrimenti, droppa una moneta
			drop_to_spawn = coin_scene

	# Istanzia il drop se è stata scelta una scena
		if drop_to_spawn:
			var new_drop = drop_to_spawn.instantiate()
			new_drop.global_position = spawn_position

		# Passa i riferimenti PRIMA di aggiungere il nodo
			if new_drop.has_method("set_target") and duca_node:
				new_drop.set_target(duca_node)
			if new_drop.has_method("set_game_node_reference"):
				new_drop.set_game_node_reference(self)

		# aggiungi il nodo in modo differito
			call_deferred("add_child", new_drop)
			
func notify_enemy_destroyed(points: int):
	score += points # Aggiunge i punti passati dal nemico
	update_score_display()

func on_duca_died():
	print("GAME: Il Duca è morto! Game Over!")
	game_over() # Chiamiamo game_over per gestire la fine del gioco

func game_over():
	# Ferma lo spawner
	if enemy_spawner_instance and enemy_spawner_instance.has_method("stop_spawning"):
		enemy_spawner_instance.stop_spawning()
	# Ferma lo spawner di entità (NUOVO BLOCCO)
	if entity_spawner_instance and entity_spawner_instance.has_method("stop_spawning"):
		entity_spawner_instance.stop_spawning()
	# Istanzia la schermata di game over
	if GameOverScene:
		var game_over_screen_instance = GameOverScene.instantiate()
		add_child(game_over_screen_instance)

# --- GESTIONE INPUT (MENU PAUSA) ---
func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		if pause_menu.is_visible(): # Controlla se il menu di pausa è visibile
			pause_menu.hide_pause_menu() # Usa la funzione del PauseMenu per nasconderlo e riprendere il gioco
		else:
			if not get_tree().paused: # Se il gioco non è in pausa (es. non Game Over)
				pause_menu.show_pause_menu()

# Funzione per gestire gli effetti telecamera dell'esplosione
func _on_barrel_explosion_camera_effect(_explosion_position: Vector2): # <<-- NOTA L'UNDERSCORE PRIMA DI explosion_position
	if not main_camera:
		return
	if not crack_effect:
		return

	# Definisci il fattore di zoom out e le durate
	var zoom_out_factor = 0.8 # Zoom out a 0.8 (più piccolo di 1.0, quindi più zoomata all'indietro)
	var zoom_duration = 0.12 # Durata dello zoom out (rapido)
	var return_duration = 0.4 # Durata del ritorno (un po' più lento)

	# Crea un nuovo Tween per l'animazione
	var tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT) # Transizione con effetto onda

	# 1. Zoom out
	tween.tween_property(main_camera, "zoom", Vector2(zoom_out_factor, zoom_out_factor), zoom_duration)
	
	# 2. Breve pausa al massimo zoom out (per impatto)
	tween.tween_interval(0.05) 

	# 3. Ritorno allo zoom iniziale (1.3)
	tween.tween_property(main_camera, "zoom", Vector2(1.3, 1.3), return_duration).set_ease(Tween.EASE_IN)

	# Effetto frattura del vetro (TextureRect)
	# Resetta l'alpha a 0 prima di iniziare la nuova animazione per sicurezza
	crack_effect.show() # <--- NUOVA LINEA: rende il nodo visibile

	var crack_tween = create_tween()
	crack_tween.set_trans(Tween.TRANS_LINEAR) # Transizione lineare per l'alpha

	# Appare rapidamente
	crack_tween.tween_property(crack_effect, "modulate:a", 1.0, 0.01) # Appare in 0.05 secondi (quasi istantaneo)

	# Rimane visibile brevemente e poi scompare lentamente
	crack_tween.tween_property(crack_effect, "modulate:a", 0.0, 0.7).set_delay(0.15) # Scompare in 0.7 secondi dopo 0.1 di delay

	# disabilita il processo del nodo dopo la fine del tween se non deve fare altro
	crack_tween.tween_callback(crack_effect.hide) # Nasconde il nodo alla fine se non serve più essere visibile
