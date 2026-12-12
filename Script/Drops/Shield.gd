# Shield.gd
extends Area2D

# --- VARIABILI ---
@export var duration: float = 15.0 # Durata dello scudo in secondi
@export var despawn_distance: float = 1200.0
@export var enable_despawn: bool = true

var target_node: Node2D
var game_node_reference: Node2D

func _ready():
	game_node_reference = get_tree().get_first_node_in_group("game_root")
	if game_node_reference:
		target_node = game_node_reference.get_node("Duca") if game_node_reference.has_node("Duca") else null

func _process(_delta):
	if enable_despawn and target_node and is_instance_valid(target_node):
		var distance_to_target = global_position.distance_to(target_node.global_position)
		if distance_to_target > despawn_distance:
			queue_free()

func _on_body_entered(body: PhysicsBody2D):
	if body.is_in_group("player"):
		if body.has_method("activate_shield"):
			body.activate_shield(duration)
		queue_free()
