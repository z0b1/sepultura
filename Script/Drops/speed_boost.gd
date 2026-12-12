# SpeedBoost.gd
extends Area2D

@export var duration: float = 5.0 # Durata del power-up in secondi
@export var speed_multiplier: float = 1.5 # Moltiplicatore di velocità
@export var despawn_distance: float = 1200.0
@export var enable_despawn: bool = true

var target_node: Node2D
var game_node_reference: Node2D

func _ready():
	# Qui potresti fare un check se il player/game node e' stato impostato, per sicurezza
	game_node_reference = get_tree().get_first_node_in_group("game_root")
	if game_node_reference:
		target_node = game_node_reference.get_node("Duca") if game_node_reference.has_node("Duca") else null

func _process(_delta):
	# Logica di despawn, identica a quella della moneta
	if enable_despawn and target_node and is_instance_valid(target_node):
		var distance_to_target = global_position.distance_to(target_node.global_position)
		if distance_to_target > despawn_distance:
			queue_free()

func _on_body_entered(body: PhysicsBody2D):
	if body.is_in_group("player"):
		if body.has_method("activate_speed_boost"):
			# Passa la durata e il moltiplicatore al Duca
			body.activate_speed_boost(speed_multiplier, duration)
		queue_free()
