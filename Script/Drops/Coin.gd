# Coin.gd
extends Area2D

# --- VARIABILI AGGIUNTE PER IL DESPAWN E RIFERIMENTI (VERIFICA/AGGIUNGI) ---
@export var despawn_distance: float = 1200.0
@export var enable_despawn: bool = true 
var target_node: Node2D # Riferimento al Duca
var game_node_reference: Node2D # Riferimento al nodo Game

@export var coin_value: int = 1

func _ready():
	# Qui potresti fare un check se il player/game node e' stato impostato, per sicurezza
	game_node_reference = get_tree().get_first_node_in_group("game_root")
	if game_node_reference:
		target_node = game_node_reference.get_node("Duca") if game_node_reference.has_node("Duca") else null

func _process(_delta):
	if enable_despawn:
		if target_node and is_instance_valid(target_node):
			var distance_to_target = global_position.distance_to(target_node.global_position)
			if distance_to_target > despawn_distance:
				queue_free()
	
func _on_body_entered(body: PhysicsBody2D):
	# Controlla se il corpo che è entrato è il Duca
	if body.is_in_group("player"):
		print("COIN: Collisione con il Duca rilevata.")
		
		# Verifica se game_node_reference è valido prima di usarlo
		if game_node_reference and is_instance_valid(game_node_reference):
			print("COIN: game_node_reference è valido. Valore di coin_value: ", coin_value)
			# Notifica il nodo Game che una moneta è stata raccolta
			if game_node_reference.has_method("on_coin_collected"):
				game_node_reference.on_coin_collected(coin_value)
			else:
				print("COIN: ERRORE! game_node_reference non ha la funzione 'on_coin_collected'.")
		else:
			print("COIN: ERRORE! game_node_reference è null o non valido. Impossibile aggiornare le monete.")
 
		queue_free() # Rimuovi la moneta dalla scena
