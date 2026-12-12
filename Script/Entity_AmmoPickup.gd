# Entity_AmmoPickup.gd
extends Area2D

# --- VARIABILI ESPORTATE (Configurazione del Pickup) ---
@export var ammo_amount: int = 20 # Quante munizioni dà questo pickup
@export_enum("PISTOL", "ASSAULT_RIFLE", "SHOTGUN") var target_weapon_type_name: String = "ASSAULT_RIFLE" # A quale arma dà munizioni (se specifico)
@export var despawn_distance: float = 1200.0 # Distanza dal Duca oltre la quale il pickup scompare (valore leggermente inferiore per i pickup)
@export var enable_despawn: bool = true # Abilita/disabilita il despawn per elementi posizionati manualmente

# --- NODI @onready ---
@onready var pickup_sound_player = $Audio_PickupPlayer # Riferimento al nodo AudioStreamPlayer2D
var target_node: Node2D # Riferimento al Duca
var game_node_reference: Node2D # Riferimento al nodo Game (utile se dovessi passare riferimenti al game per altri scopi futuri)
var duca_script_ref: Script # Riferimento allo script Duca.gd per accedere all'enum WeaponType

func _ready():
	# Carica il riferimento allo script del Duca per accedere all'enum WeaponType
	duca_script_ref = preload("res://Script/Duca.gd")

	# Collega il segnale 'body_entered' a una funzione per rilevare la collisione
	body_entered.connect(Callable(self, "_on_body_entered"))
	
	# Aggiungi il pickup a un gruppo per facilitare la ricerca
	add_to_group("ammo_pickups")

func _on_body_entered(body: PhysicsBody2D):
	# Controlla se il corpo che è entrato è il Duca (controllando il suo gruppo)
	if body.is_in_group("player"):
		# Ottieni il tipo di arma target dal nome stringa
		var weapon_type_enum = get_weapon_type_enum(target_weapon_type_name)
		
		if weapon_type_enum != null: # Assicurati che l'enum sia valido
			# Chiamiamo la funzione 'add_ammo' sul Duca
			if body.has_method("add_ammo"):
				body.add_ammo(weapon_type_enum, ammo_amount)

		# Riproduci il suono di pickup (se esiste)
		# if pickup_sound_player:
			# pickup_sound_player.play()
			# Aspetta che il suono finisca prima di liberare il nodo,
			# altrimenti il suono si interrompe bruscamente.
			# Puoi anche scegliere di liberarlo subito se il suono è molto breve.
			# await pickup_sound_player.finished
		
		# Distruggi il pickup dopo aver dato le munizioni
		queue_free()

# Helper function per convertire il nome stringa dell'arma nel suo valore enum
func get_weapon_type_enum(weapon_name: String):
	# Usa il riferimento allo script per accedere all'enum
	if duca_script_ref and duca_script_ref.has_method("get_weapon_type_from_string"):
		return duca_script_ref.get_weapon_type_from_string(weapon_name)
	else:
		# Se il Duca non ha la funzione get_weapon_type_from_string, usiamo un fallback manuale
		# Questo richiede che gli enum abbiano un ordine specifico
		match weapon_name:
			"PISTOL": return duca_script_ref.WeaponType.PISTOL if duca_script_ref else null
			"ASSAULT_RIFLE": return duca_script_ref.WeaponType.ASSAULT_RIFLE if duca_script_ref else null
			"SHOTGUN": return duca_script_ref.WeaponType.SHOTGUN if duca_script_ref else null
			_: return null

# --- FUNZIONI SETTER ---
func set_target(node: Node2D):
	target_node = node
	# print("AMMO_PICKUP: Target (Duca) assegnato.")

func set_game_node_reference(node: Node2D):
	game_node_reference = node
	# print("AMMO_PICKUP: Riferimento Game node assegnato.")

# --- LOGICA DI DESPAWN ---
func _process(_delta):
	if enable_despawn:
		if target_node and is_instance_valid(target_node):
			var distance_to_target = global_position.distance_to(target_node.global_position)
			if distance_to_target > despawn_distance:
				queue_free() # Il pickup scompare se troppo lontano dal Duca
