# Entity_Monolith.gd
extends StaticBody2D

@export var despawn_distance: float = 2500.0 # Un raggio maggiore per i monoliti
@export var enable_despawn: bool = true # Abilita/disabilita il despawn per elementi posizionati manualmente

var target_node: Node2D # Riferimento al Duca
var game_node_reference: Node2D # Riferimento al nodo Game

func _ready():
	# Qui puoi aggiungere qualsiasi logica iniziale per il monolite, se necessaria
	pass

func set_target(node: Node2D):
	target_node = node
	# print("MONOLITE: Target (Duca) assegnato.") # DEBUG

func set_game_node_reference(node: Node2D):
	game_node_reference = node
	# print("MONOLITE: Riferimento Game node assegnato.") # DEBUG

func _process(_delta):
	# Logica di despawn
	if enable_despawn:
		if target_node and is_instance_valid(target_node):
			var distance_to_target = global_position.distance_to(target_node.global_position)
			if distance_to_target > despawn_distance:
				queue_free() # Il monolite scompare se troppo lontano dal Duca
