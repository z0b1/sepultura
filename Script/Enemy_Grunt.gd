# Enemy_Grunt.gd
extends CharacterBody2D
# --- NODI @onready ---
@onready var enemy_sprite = $"EnemySprite" 

# --- VARIABILI ESPORTATE ---
@export var speed = 100 # Velocità base del nemico
@export var damage_cooldown = 0.5 # Tempo in secondi tra un danno e l'altro del nemico
@export var max_hp = 3 # Vita del nemico
@export var score_value = 100 # Punti assegnati quando il nemico viene distrutto
@export var attack_range = 50 # Distanza dal Duca per considerare l'attacco
@export var retreat_speed_multiplier = 3.5 # Moltiplicatore velocità per l'indietreggio (più veloce)
@export var retreat_duration = 0.2 # Tempo in secondi di indietreggio
@export var push_force_on_enemy_collision = 40 # Forza di spinta tra nemici
@export var ExplosionScene: PackedScene
@export var despawn_distance: float = 1000.0 # Distanza dal Duca oltre la quale il nemico scompare
# in numero assoluto. piu è alto e piu spinge via i nemici

# --- VARIABILI INTERNE DEL NEMICO ---
var current_hp = max_hp # Vita attuale del nemico
var can_deal_damage_to_player = true # Flag per controllare se il nemico può fare danno

var target_node: Node2D # Riferimento al nodo che il nemico deve inseguire (il Duca)
var game_node_reference: Node2D # Riferimento al nodo Game.gd
var knockback_velocity = Vector2.ZERO # Knockback per effetto shockwave

var current_state = ENEMY_STATE.CHASING # Stato attuale del nemico
enum ENEMY_STATE { CHASING, RETREATING, DEAD, WANDERING } # Stati del nemico

func _ready():
	
	current_hp = max_hp # Assicurati che la vita sia inizializzata correttamente
	add_to_group("enemies")

# passa il riferimento a Duca.gd al nemico
func set_target(node: Node2D):
	target_node = node

# passa il riferimento a Game.gd al nemico
func set_game_node_reference(node: Node2D):
	game_node_reference = node

func _process(_delta):
	pass
	
func _physics_process(delta):
	if not is_instance_valid(target_node): #controlla validità del target
		current_state = ENEMY_STATE.WANDERING
		velocity = Vector2.ZERO # Ferma il movimento se il target non esiste
		return # Esci da _physics_process se il target non è valido
	
	var target_velocity = Vector2.ZERO # variabile temporanea per la velocity desiderata
	
	match current_state:
		ENEMY_STATE.CHASING:
			var distance_to_target = global_position.distance_to(target_node.global_position)

			if distance_to_target > attack_range:
				target_velocity = (target_node.global_position - global_position).normalized() * speed
			else:
				target_velocity = Vector2.ZERO # Fermati per attaccare
				if can_deal_damage_to_player:
					_deal_damage_to_player() # Dopo aver fatto danno, _deal_damage_to_player() chiamerà _start_retreat()

		ENEMY_STATE.RETREATING:
			pass
	
		ENEMY_STATE.WANDERING:
			# da implementare il wandering
			target_velocity = Vector2.ZERO # Per ora, si ferma
		
		ENEMY_STATE.DEAD:
			velocity = Vector2.ZERO # Non si muove quando è morto
			return # Non elaborare oltre
			
	if current_state != ENEMY_STATE.RETREATING:
		velocity = target_velocity
		
	# gestione collisione con altri nemici, per evitare sovrapposizione
	for i in get_slide_collision_count():
		var collision = get_slide_collision(i)
		var collided_body = collision.get_collider()
		# se scontra un altro nemico lo spinge via 
		if collided_body and is_instance_valid(collided_body) and collided_body.is_in_group("enemies"):
			var push_direction = (global_position - collided_body.global_position).normalized()
			velocity += push_direction * push_force_on_enemy_collision
	
	# Applica il knockback
	if knockback_velocity.length() > 0.1: # Se c'è una spinta residua
		velocity += knockback_velocity # Aggiungi alla velocity esistente
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 500 * delta) # Diminuisci la spinta nel tempo

	move_and_slide()
	
	# Controllo della distanza per il despawn
	if target_node: # Assicurati che il nemico abbia un target (il Duca)
		var distance_to_target = global_position.distance_to(target_node.global_position)
		if distance_to_target > despawn_distance:
			queue_free() # Il nemico scompare se troppo lontano dal Duca

func apply_knockback(force: Vector2):
	knockback_velocity = force

# --- FUNZIONI DI COMBATTIMENTO ---
func _deal_damage_to_player():
	if not target_node or not is_instance_valid(target_node): #controlla la validità
		return # Il target non esiste più

	var damage_amount = 5 # il danno che fa il nemico
	if target_node.has_method("take_damage"):
		target_node.take_damage(damage_amount)
		can_deal_damage_to_player = false # Inizia il cooldown
		
		# avvia il timer per il cooldown del danno
		get_tree().create_timer(damage_cooldown).timeout.connect(func(): can_deal_damage_to_player = true)
		
		_start_retreat() # Inizia l'indietreggio dopo aver colpito

func _start_retreat():
	current_state = ENEMY_STATE.RETREATING
	if not is_instance_valid(target_node):
		current_state = ENEMY_STATE.CHASING  # Fallback
		return
	# Calcola la direzione opposta al Duca
	var retreat_direction = (global_position - target_node.global_position).normalized()
	
	# Imposta la velocità per indietreggiare, moltiplicata per il multiplier iniziale
	velocity = retreat_direction * speed * retreat_speed_multiplier

	# Dopo un breve periodo, ferma l'indietreggio e torna a inseguire
	get_tree().create_timer(retreat_duration).timeout.connect(func():
		current_state = ENEMY_STATE.CHASING
		velocity = Vector2.ZERO # Assicurati che si fermi l'indietreggio
	)

func take_damage(amount: int):
	current_hp -= amount
	
	if current_hp <= 0:
		current_state = ENEMY_STATE.DEAD # Imposta lo stato a morto
		
		# Notifica il Game.gd prima di ogni altra cosa
		if game_node_reference:
			# Notifica il Game.gd di eseguire il drop
			if game_node_reference.has_method("spawn_drop"):
				game_node_reference.spawn_drop(self.global_position)
			
			# Notifica il Game.gd del punteggio
			if game_node_reference.has_method("notify_enemy_destroyed"):
				game_node_reference.notify_enemy_destroyed(score_value)
			else:
				print("ENEMY: ERRORE: notify_enemy_destroyed non trovato nel Game node.")
		else:
			print("ENEMY: ERRORE: game_node_reference non impostato per notificare il Game node.")

		# Istanzia l'esplosione
		if ExplosionScene:
			var explosion_instance = ExplosionScene.instantiate()
			explosion_instance.global_position = global_position
			get_parent().add_child(explosion_instance)
		else:
			print("ENEMY: ERRORE: ExplosionScene non assegnata nell'Inspector!")

		# Il nemico si disabilita
		hide()
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		if $Collision_EnemyGrunt:
			$Collision_EnemyGrunt.set_deferred("disabled", true)

		# Infine, rimuovi il nemico
		queue_free()
