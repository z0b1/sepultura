# Entity_InteractiveCrate.gd
extends RigidBody2D

# --- VARIABILI ESPORTATE ---
@export var despawn_distance: float = 1500.0 # Distanza dal Duca oltre la quale la cassa scompare
@export var enable_despawn: bool = true # Abilita/disabilita il despawn per elementi posizionati manualmente
@export var max_hp: int = 50 # Vita massima della cassa
@export var current_hp: int = 50 # Vita attuale della cassa
@export var explosion_scene: PackedScene # Scena dell'esplosione (opzionale, se vuoi un effetto "esplosione" per la rottura)
@export var debris_scene: PackedScene # Scena dei detriti (opzionale, se vuoi detriti che volano via)

# --- NODI @onready ---
@onready var crate_sprite = $Crate_Sprite
@onready var crate_collision_shape = $Collision_Crate

var target_node: Node2D # Riferimento al Duca
var game_node_reference: Node2D # Riferimento al nodo Game

func _ready():
	current_hp = max_hp # Assicurati che la vita sia piena all'inizio

	# Per farla interagire con il Duca, attiva il mask del duca Nel nodo della cassa
	# Devi disattivare il mask della cassa NEL nodo del duca


# Funzione per ricevere danno
func take_damage(amount: int):
	current_hp -= amount
	current_hp = max(0, current_hp) # Clampa la vita a 0

	if current_hp <= 0:
		call_deferred("_break_crate") # Se la vita è a zero, si rompe!

func _break_crate():
	print("CASSA: Mi sono rotta!") # Debug

	# Disabilita le collisioni e la visibilità
	crate_sprite.hide()
	crate_collision_shape.set_deferred("disabled", true) # Disabilita la collisione
	set_physics_process(false) # Ferma l'elaborazione fisica per questo nodo

	# Istanzia gli effetti (esplosione o detriti)
	if explosion_scene:
		var explosion_instance = explosion_scene.instantiate()
		explosion_instance.global_position = global_position
		get_parent().add_child(explosion_instance)
	elif debris_scene:
		var debris_instance = debris_scene.instantiate()
		debris_instance.global_position = global_position
		get_parent().add_child(debris_instance)

	# Puoi aggiungere un Timer qui se vuoi che l'oggetto distrutto rimanga visibile
	# per un breve periodo prima di queue_free()
	queue_free() # Libera il nodo dalla scena

func _process(_delta):
	# Logica di despawn
	if enable_despawn:
		if target_node and is_instance_valid(target_node):
			var distance_to_target = global_position.distance_to(target_node.global_position)
			if distance_to_target > despawn_distance:
				queue_free() # La cassa scompare se troppo lontana dal Duca
	
func set_target(node: Node2D):
	target_node = node
	# print("CASSA: Target (Duca) assegnato: ", node.name) # DEBUG: Puoi riattivare per testare

func set_game_node_reference(node: Node2D):
	game_node_reference = node
	# print("CASSA: Riferimento Game node assegnato: ", node.name) # DEBUG: Puoi riattivare per testare
	
