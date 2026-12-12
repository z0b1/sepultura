# Duca.gd
extends CharacterBody2D 

# --- NODI @onready ---
@onready var shoot_sound_player = $"ShootSound"
@onready var player_sprite = $"PlayerSprite"
@onready var weapon_sprite = $WeaponSprite

# --- VARIABILI ESPORTATE (Configurazione del Duca) ---
@export var base_speed: float = 300 # Velocità del Duca, regolabile dall'Inspector!
@export var max_hp = 300 # Vita massima del Duca, regolabile nell'Inspector

# --- VARIABILI INTERNE DEL DUCA ---
var current_hp = max_hp # Vita attuale del Duca, inizializzata alla vita massima
var health_bar: TextureProgressBar # Riferimento alla HealthBar (passato da Game)
var game_node_reference: Node2D = null 
var facing_direction = Vector2.UP # Direzione in cui il Duca sta guardando
var projectile_scene: PackedScene # Scena del proiettile, caricata dal Duca
var knockback_velocity = Vector2.ZERO # Knockback per effetto shockwave

# --- VARIABILI PER SPEED BOOST ---
var current_speed: float = base_speed
var speed_boost_active: bool = false
var speed_boost_timer: float = 0.0
# --- VARIABILI PER SHIELD POWER UP ---
var is_shield_active: bool = false
var shield_timer: float = 0.0
var is_invulnerable: bool = false

# --- SISTEMA ARMI ---
enum WeaponType { PISTOL, ASSAULT_RIFLE, SHOTGUN } # Tipi di arma
var current_weapon: WeaponType = WeaponType.PISTOL # Arma attualmente equipaggiata

# Dizionario per configurare le proprietà di ogni arma
var weapon_config = {
	WeaponType.PISTOL: {
		"projectile_damage": 10, # Danno per proiettile della pistola
		"fire_rate": 0.2,       # Tempo in secondi tra uno sparo e l'altro (cooldown)
		"projectiles_per_shot": 1, # Numero di proiettili sparati per click
		"spread_angle": 0.0,    # Angolo di dispersione per shot (in gradi, 0 per nessun spread)
		"burst_count": 1,       # Numero di proiettili in una raffica (solo per raffica)
		"burst_delay": 0.0,     # Ritardo tra i proiettili di una raffica (solo per raffica)
		"sprite_path": "res://Assets/Images/Pistol.png", # Controlla percorso
		"max_ammo": -1,      # Munizioni massime per il mitra
		"initial_ammo": -1    # Munizioni iniziali del mitra
	},
	WeaponType.ASSAULT_RIFLE: {
		"projectile_damage": 7,  # Danno per proiettile del mitra (leggermente meno della pistola)
		"fire_rate": 0.1,        # Tempo in secondi tra un proiettile e l'altro della raffica (VELOCE)
		"projectiles_per_shot": 1, # Questo è per singolo proiettile per "sotto-sparo"
		"spread_angle": 2.0,     # Leggero spread per il mitra
		"burst_count": 3,        # 3 proiettili per raffica
		"burst_delay": 0.05,     # Breve ritardo tra i colpi della raffica
		"sprite_path": "res://Assets/Images/Rifle.png", # Controlla percorso
		"max_ammo": 150,      # Munizioni massime per il mitra
		"initial_ammo": 60    # Munizioni iniziali del mitra
	},
	WeaponType.SHOTGUN: {
		"projectile_damage": 5,  # Danno per pallino dello shotgun
		"fire_rate": 0.8,        # Cooldown dello shotgun (più lento)
		"projectiles_per_shot": 5, # 5 pallini per shot
		"spread_angle": 25.0,    # Ampio spread per lo shotgun
		"burst_count": 1,       # Non spara a raffica (spara tutti insieme)
		"burst_delay": 0.0,    # solo per raffica
		"sprite_path": "res://Assets/Images/Shotgun.png", # Controlla percorso
		"max_ammo": 30,       # Munizioni massime per lo shotgun
		"initial_ammo": 10    # Munizioni iniziali dello shotgun
	}
}
var current_ammo_counts: Dictionary = {} # Dizionario per tenere traccia delle munizioni attuali per ogni arma
var can_shoot = true # Flag per il cooldown di sparo principale
var burst_current_shots = 0 # Contatore per i colpi di raffica
var burst_timer: Timer # Timer per i colpi della raffica
# SEGNALE: Emesso quando le munizioni del Duca cambiano
signal ammo_changed(weapon_type_name: String, current_ammo: int, max_ammo: int)

func _ready():
	# Inizializza il timer per lo sparo principale
	var main_shoot_timer = Timer.new()
	add_child(main_shoot_timer)
	main_shoot_timer.one_shot = true
	main_shoot_timer.timeout.connect(func(): can_shoot = true) # Connetti al timeout per reimpostare can_shoot

	# Inizializza il timer per i colpi a raffica
	burst_timer = Timer.new()
	add_child(burst_timer)
	burst_timer.one_shot = true
	burst_timer.timeout.connect(Callable(self, "_on_burst_timer_timeout"))

	# Assicurati che il duca sia visibile
	player_sprite.show()
	# Imposta l'arma iniziale
	_equip_weapon(current_weapon)

	# Assicurati che la HP bar sia aggiornata all'avvio
	if health_bar:
		health_bar.max_value = max_hp
		health_bar.value = current_hp
		
	# Inizializza le munizioni per tutte le armi
	_initialize_ammo()
	# Imposta l'arma iniziale (che ora triggererà anche l'aggiornamento dell'HUD delle munizioni)
	_equip_weapon(current_weapon)

# Inizializza le munizioni di tutte le armi
func _initialize_ammo():
	for weapon_type_enum in WeaponType.values():
		var weapon_props = weapon_config[weapon_type_enum]
		current_ammo_counts[weapon_type_enum] = weapon_props["initial_ammo"]

# --- FUNZIONI DI INPUT ---
func _input(event):
	# Gestione del click del mouse per sparare
	if event.is_action_pressed("player_shoot") and can_shoot:
		_start_shooting_sequence()

	# Gestione del cambio arma con tasti numerici
	if event.is_action_pressed("equip_weapon_1"):
		_equip_weapon(WeaponType.PISTOL)
	if event.is_action_pressed("equip_weapon_2"):
		_equip_weapon(WeaponType.ASSAULT_RIFLE)
	if event.is_action_pressed("equip_weapon_3"):
		_equip_weapon(WeaponType.SHOTGUN)
	# tasti per altre armi qui :
	# if event.is_action_pressed("equip_weapon_4"):
		# _equip_weapon(WeaponType.LASER)

func _process(_delta):
	pass
# --- ANIMAZIONE SPRITE (DA IMPLEMENTARE QUI) ---

func _physics_process(delta):
	var direction = Vector2.ZERO
	if Input.is_action_pressed("player_right"):
		direction.x += 1
	if Input.is_action_pressed("player_left"):
		direction.x -= 1
	if Input.is_action_pressed("player_down"):
		direction.y += 1
	if Input.is_action_pressed("player_up"):
		direction.y -= 1
		
	if direction.length_squared() > 0:
		facing_direction = direction.normalized()
	velocity = direction.normalized() * current_speed # Calcola la velocità 

	# Rotazione del Duca e dell'arma verso il mouse
	var mouse_pos = get_global_mouse_position()
	facing_direction = (mouse_pos - global_position).normalized()
	
	# Ruota il PlayerSprite e WeaponSprite verso il mouse
	player_sprite.look_at(mouse_pos)
	weapon_sprite.look_at(mouse_pos)
	
	# Applica il knockback
	if knockback_velocity.length() > 0.1: # Se c'è una spinta residua
		velocity += knockback_velocity # Aggiungi alla velocity esistente
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 500 * delta) # Diminuisci la spinta nel tempo
	
	# Gestione del timer del boost
	if speed_boost_active:
		speed_boost_timer -= delta
		if speed_boost_timer <= 0:
			current_speed = base_speed # Resetta la velocità
			speed_boost_active = false
			print("DUCA: Speed Boost terminato.")
			
	# Gestione del timer dello scudo
	if is_shield_active:
		shield_timer -= delta
		if shield_timer <= 0:
			is_shield_active = false
			is_invulnerable = false  # Il Duca non è più invulnerabile
			print("DUCA: Scudo disattivato.")
			# Ripristina il Duca alla normalità
	move_and_slide() # Gestisce movimento e collisioni

func apply_knockback(force: Vector2):
	knockback_velocity = force

# --- FUNZIONI DI SPARO ---
func _start_shooting_sequence():
	var current_weapon_props = weapon_config[current_weapon]
	var current_ammo = current_ammo_counts[current_weapon]
	# Controlla se l'arma ha munizioni infinite o se ne ha a sufficienza per almeno un colpo di raffica
	if current_weapon_props["max_ammo"] == -1 or current_ammo > 0:
		can_shoot = false # Impedisce ulteriori input di sparo finché la sequenza non è finita
		burst_current_shots = 0 # Resetta il contatore dei colpi della raffica
		_shoot_single_projectile_or_burst() # Inizia la sequenza di sparo
	else:
		print("DUCA: Click! ... Click! (Munizioni esaurite per ", WeaponType.keys()[current_weapon], ")")
		# AGGIUNGERE SUONO "arma scarica"
		pass # Non fa nulla se le munizioni sono finite

func _shoot_single_projectile_or_burst():
	var current_weapon_props = weapon_config[current_weapon]
	var burst_count = current_weapon_props["burst_count"]
	var burst_delay = current_weapon_props["burst_delay"]
	var current_ammo = current_ammo_counts[current_weapon] # Recupera le munizioni attuali
	
	# Controlla le munizioni PRIMA di sparare un proiettile nella raffica
	if current_weapon_props["max_ammo"] != -1 and current_ammo <= 0:
		# Se le munizioni sono finite e non è un'arma infinita, ferma la raffica
		can_shoot = true # Riabilita lo sparo per permettere di cambiare arma
		return

	if burst_current_shots < burst_count:
		_shoot_projectile() # Spara un singolo proiettile o la raffica immediata (come lo shotgun)
		# Consuma le munizioni (se non sono infinite)
		if current_weapon_props["max_ammo"] != -1:
			current_ammo_counts[current_weapon] -= 1
			_emit_ammo_changed_signal() # Emetti il segnale di cambio munizioni
			# Se le munizioni sono finite dopo questo sparo, ferma la raffica e riabilita lo sparo
			if current_ammo_counts[current_weapon] <= 0:
				can_shoot = true
				burst_timer.stop() # Assicurati che il timer della raffica si fermi
				burst_current_shots = burst_count # Imposta per terminare la sequenza
				print("DUCA: Munizioni esaurite per ", WeaponType.keys()[current_weapon], "!")
				return # Esci, non sparare più colpi di raffica

		burst_current_shots += 1
		if burst_current_shots < burst_count: # Se ci sono ancora colpi nella raffica
			burst_timer.wait_time = burst_delay
			burst_timer.start() # Avvia il timer per il prossimo colpo della raffica
		else:
			# Ultimo colpo della raffica, inizia il cooldown generale dell'arma
			get_tree().create_timer(current_weapon_props["fire_rate"]).timeout.connect(func(): can_shoot = true)
	else:
		# non dovrebbe servire, ma per sicurezza, riabilita lo sparo.
		can_shoot = true

func _on_burst_timer_timeout():
	_shoot_single_projectile_or_burst() # Continua la raffica

func _shoot_projectile():
	if not projectile_scene:
		print("DUCA: ERRORE: Scena Proiettile non impostata!")
		return

	var current_weapon_props = weapon_config[current_weapon]
	var projectiles_per_shot = current_weapon_props["projectiles_per_shot"]
	var spread_angle = current_weapon_props["spread_angle"]
	var damage = current_weapon_props["projectile_damage"]

	for i in range(projectiles_per_shot):
		var projectile_instance = projectile_scene.instantiate()
		get_parent().add_child(projectile_instance)

		# Calcola la direzione con spread
		var angle_offset = 0.0
		if projectiles_per_shot > 1:
			# Calcola un offset per distribuire i proiettili nello spread_angle
			angle_offset = randf_range(-spread_angle / 2.0, spread_angle / 2.0)
		
		var final_direction = facing_direction.rotated(deg_to_rad(angle_offset)).normalized()
		
		# Posiziona il proiettile alla punta dell'arma
		var muzzle_node = weapon_sprite.get_node_or_null("Muzzle") # Assicurati di avere un Marker2D chiamato "Muzzle" sotto WeaponSprite
		if muzzle_node:
			projectile_instance.global_position = muzzle_node.global_position
		else:
			# Fallback se Muzzle non esiste, posiziona al centro dell'arma
			projectile_instance.global_position = weapon_sprite.global_position + (weapon_sprite.transform.x * weapon_sprite.texture.get_width() / 2)

		projectile_instance.direction = final_direction
		projectile_instance.damage_amount = damage # Imposta il danno del proiettile!
		projectile_instance.owner_node = self # <--- AGGIUNGI QUESTA RIGA QUI! (Duca è il proprietario di *questa specifica istanza*)

	# Riproduci il suono dello sparo
	if shoot_sound_player:
		shoot_sound_player.play()

# --- FUNZIONI DI GESTIONE ARMI ---
func _equip_weapon(weapon: WeaponType):
	if current_weapon == weapon:
		return # Non fare nulla se l'arma è già equipaggiata

	current_weapon = weapon
	print("DUCA: Equipaggiata arma: ", WeaponType.keys()[weapon]) # Debug, mostra il nome dell'arma

	# Aggiorna lo sprite dell'arma
	var sprite_path = weapon_config[current_weapon]["sprite_path"]
	if ResourceLoader.exists(sprite_path):
		var new_texture = load(sprite_path)
		if new_texture:
			weapon_sprite.texture = new_texture
		else:
			print("DUCA: ERRORE: Impossibile caricare la texture per ", WeaponType.keys()[weapon], ": ", sprite_path)
	else:
		print("DUCA: ERRORE: Percorso sprite non trovato per ", WeaponType.keys()[weapon], ": ", sprite_path)
	
	# Resetta eventuali stati di sparo o timer attivi
	can_shoot = true
	burst_current_shots = 0
	burst_timer.stop()
	_emit_ammo_changed_signal() # Emetti il segnale per aggiornare l'HUD delle munizioni quando cambi arma

# Funzione per aggiungere munizioni al Duca
func add_ammo(weapon_type_to_add: WeaponType, amount: int):
	var current_ammo = current_ammo_counts.get(weapon_type_to_add, 0) # Prendi le munizioni attuali, default 0
	var max_ammo = weapon_config[weapon_type_to_add]["max_ammo"]

	if max_ammo == -1: # Munizioni infinite, non fare nulla
		return

	var new_ammo = current_ammo + amount
	current_ammo_counts[weapon_type_to_add] = mini(new_ammo, max_ammo) # Assicurati di non superare il massimo

	print("DUCA: Aggiunte ", amount, " munizioni per ", WeaponType.keys()[weapon_type_to_add], ". Totale: ", current_ammo_counts[weapon_type_to_add])
	
	# Se l'arma equipaggiata è quella a cui abbiamo aggiunto munizioni, aggiorna l'HUD
	if current_weapon == weapon_type_to_add:
		_emit_ammo_changed_signal()

# Emette il segnale per aggiornare l'HUD delle munizioni
func _emit_ammo_changed_signal():
	var current_ammo = current_ammo_counts[current_weapon]
	var max_ammo = weapon_config[current_weapon]["max_ammo"]
	var weapon_name = WeaponType.keys()[current_weapon] # Ottieni il nome stringa dell'arma
	ammo_changed.emit(weapon_name, current_ammo, max_ammo)

# Helper function per convertire il nome stringa di un'arma nel suo valore enum
func get_weapon_type_from_string(weapon_name: String):
	match weapon_name:
		"PISTOL": return WeaponType.PISTOL
		"ASSAULT_RIFLE": return WeaponType.ASSAULT_RIFLE
		"SHOTGUN": return WeaponType.SHOTGUN
		_: return null # Ritorna null se il nome non corrisponde a nessun enum

# funzione chiamata da Game.gd per dare al Duca un riferimento a Game
func set_game_node_reference(node: Node2D):
	game_node_reference = node

# Funzione per il boost di velocità
func activate_speed_boost(multiplier: float, duration: float):
	current_speed = base_speed * multiplier
	speed_boost_active = true
	speed_boost_timer = duration
	print("DUCA: Speed Boost attivato!")
# Funzione per il powerup scudo
func activate_shield(duration: float):
	if not is_shield_active:
		is_shield_active = true
		is_invulnerable = true  # Il Duca diventa invulnerabile
		shield_timer = duration
		# QUI Aggiungere una sprite per lo scudo?
		print("DUCA: Scudo attivato!")

# FUNZIONI DI DANNO E MORTE
func take_damage(amount: int):
	if not is_invulnerable: # Controlla se il Duca non è invulnerabile
		current_hp -= amount
		current_hp = max(0, current_hp)
		print("DUCA: Ho subito ", amount, " danni! Vita rimanente: ", current_hp) # Messaggio di debug
	
	if health_bar:
		health_bar.value = current_hp

	if current_hp <= 0:
		print("DUCA: Sono stato sconfitto!")
		# Notifica il nodo Game che il Duca è morto
		if game_node_reference and game_node_reference.has_method("on_duca_died"):
			game_node_reference.on_duca_died()
		else:
			print("DUCA: ERRORE: game_node_reference non impostato o on_duca_died non trovato per notificare la morte.")
		
		var game_node = get_parent()
		if game_node and game_node.has_method("game_over"):
			game_node.game_over()
		else:
			print("DUCA: ERRORE: Impossibile trovare il nodo Game o la funzione game_over!")
	
		# Disattiva il Duca prima di liberarlo
		hide()
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		if $Collision_Player:
			$Collision_Player.set_deferred("disabled", true)

		queue_free() # Libera il nodo Duca dalla scena, rendendolo completamente inattivo.

# --- FUNZIONI SETTER (chiamate da Game.gd) ---
func set_projectile_scene(scene: PackedScene):
	projectile_scene = scene

func set_health_bar(bar: TextureProgressBar):
	health_bar = bar
	# Inizializza la barra con i valori attuali
	if health_bar:
		health_bar.max_value = max_hp
		health_bar.value = current_hp
