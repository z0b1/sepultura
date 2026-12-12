#Entity_ExplosiveBarrel.gd
extends StaticBody2D

@export var despawn_distance: float = 1500.0 # Distanza dal Duca oltre la quale il barile scompare
@export var enable_despawn: bool = true # Abilita/disabilita il despawn per elementi posizionati manualmente
@export var max_hp: int = 50 # Vita massima del barilotto
@export var current_hp: int = 50 # Vita attuale del barilotto
@export var explosion_scene: PackedScene # La scena della nostra esplosione (Explosion.tscn)
@export var explosion_scale_factor: float = 2.5 # Quanto deve essere grande l'esplosione (es. 2x o 3x)

# @onready var death_timer = $DeathTimer # Riferimento al nodo Timer
@onready var barrel_collision_shape = $Collision_Barrel # <-- AGGIUNGI QUESTO RIFERIMENTO

var target_node: Node2D # riferimento al duca
var game_node_reference: Node2D #riferimento al nodo game

signal barrel_exploded_for_camera(explosion_position: Vector2) # Nuovo segnale

func _ready():
	current_hp = max_hp # Assicurati che la vita sia piena all'inizio

# Funzione per ricevere danno (come il Duca e i Nemici)
func take_damage(amount: int):
	print("BARILOTTO: Subito ", amount, " danni! Vita rimanente: ", current_hp) # Debug
	current_hp -= amount
	current_hp = max(0, current_hp) # Clampa la vita a 0

	if current_hp <= 0:
		call_deferred("_explode") # Se la vita è a zero, esplodi! CON CALL DEFERRED

func _process(_delta):
	# Logica di despawn
	if enable_despawn:
		if target_node and is_instance_valid(target_node):
			var distance_to_target = global_position.distance_to(target_node.global_position)
			if distance_to_target > despawn_distance:
				queue_free() # Il barile scompare se troppo lontano dal Duca

func _explode():
	print("BARILOTTO: BOOOOM! Esplodo!") # Debug
	print("DEBUG: _explode() chiamata per barile a ", global_position)

	# Disabilitiamo la CollisionShape2D del barile IMMEDITATAMENTE (ma differito) ---
	if barrel_collision_shape:
		barrel_collision_shape.call_deferred("set_deferred", "disabled", true)

	# Disabilita le collisioni del barile immediatamente e in modo differito.
	call_deferred("set_physics_process", false) # Ferma l'elaborazione fisica per questo nodo

	# 1. Istanzia l'effetto visivo dell'esplosione
	if explosion_scene:
		var explosion_instance = explosion_scene.instantiate()
		explosion_instance.global_position = global_position # Appare dove si trova il barilotto
		explosion_instance.scale = Vector2(explosion_scale_factor, explosion_scale_factor) # Scala l'esplosione
		get_parent().add_child(explosion_instance) # Aggiungi l'esplosione alla scena
		# Nuova stampa di debug per l'istanziazione visiva
		print("BARILOTTO_DEBUG: Esplosione visiva istanziata e AGGIUNTA al parent: ", explosion_instance.name)
	else:
		print("BARILOTTO_ERROR: explosion_scene non assegnata o non valida!") # Debug per scena non assegnata
	# 2 Emetti il segnale per la telecamera, passando la posizione dell'esplosione
	emit_signal("barrel_exploded_for_camera", global_position)
	# 3. Avvia il timer di morte. Il barilotto si libererà quando il timer scade.
	# Usa il timer da script per la sparizione del barile.
	# Questo è robusto e sostituirà il nodo DeathTimer.
	get_tree().create_timer(0.1).timeout.connect(Callable(self, "queue_free"))
	print("DEBUG: Timer per liberare barile avviato.")

func set_target(node: Node2D):
	target_node = node

func set_game_node_reference(node: Node2D):
	game_node_reference = node
	
