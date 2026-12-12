# BarrelExplosion.gd
extends Node2D

@onready var fire_particles = $Particles_Fire
@onready var smoke_particles = $Particles_Smoke
@onready var explosion_sound_player = $Audio_ExplosionSound
@onready var shockwave_area = $Area_Shockwave # Riferimento alla nuova Area2D
@onready var shockwave_timer = $Timer_Shockwave # RIFERIMENTO AL TIMER

@export var explosion_damage_radius = 100 # Raggio del danno diretto (più piccolo)
@export var explosion_damage_amount = 50  # Quantità di danno inflitto
@export var shockwave_force_magnitude = 1000 # La forza con cui l'onda respinge

func _ready():
	# Avvia gli effetti visivi e sonori
	if fire_particles:
		fire_particles.emitting = true
	if smoke_particles:
		smoke_particles.emitting = true
	if explosion_sound_player:
		explosion_sound_player.play()
	
	# Avvia il timer per la shockwave ---
	# ShockwaveArea è disattivata per default nell'inspector.
	# Questo timer la attiverà e la farà agire dopo un brevissimo delay.
	shockwave_timer.start()

	# Connetti il segnale per l'auto-eliminazione (se non l'hai già fatto)
	# Assicurati che almeno un sistema di particelle o il sound player abbiano il segnale 'finished'
	if fire_particles:
		fire_particles.finished.connect(Callable(self, "_on_explosion_finished"))
	elif smoke_particles: # Fallback se FireParticles non c'è
		smoke_particles.finished.connect(Callable(self, "_on_explosion_finished"))
	elif explosion_sound_player: # Fallback se nessun particle system è presente
		explosion_sound_player.finished.connect(Callable(self, "_on_explosion_finished"))
	else:
		# Se non c'è nulla da aspettare, libera subito
		queue_free()

# funzione chiamata dal ShockwaveTimer ---
func _on_shockwave_timer_timeout():
	# Attiviamo monitoring *direttamente* qui. Il timer ha già differito l'esecuzione.
	shockwave_area.monitoring = true 

	# Ora che monitoring è attiva, esegui la logica della shockwave
	apply_radial_damage_and_force()

func apply_radial_damage_and_force():
	# Ottieni tutti i corpi che si sovrappongono all'Area2D al momento dell'esplosione
	# Questo è più robusto che affidarsi solo ai segnali body_entered per un'esplosione istantanea
	var overlapping_bodies = shockwave_area.get_overlapping_bodies()
	print("DEBUG: Shockwave ha rilevato ", overlapping_bodies.size(), " corpi.") # NUOVA RIGA QUI

	for body in overlapping_bodies:
		print("DEBUG: Rilevato corpo: ", body.name, " di tipo ", body.get_class()) # NUOVA RIGA QUI
		# Calcola la direzione e la distanza dal centro dell'esplosione al corpo
		var direction_to_body = (body.global_position - global_position).normalized()
		var distance_to_body = global_position.distance_to(body.global_position)

		# --- Logica del Danno ---
		# Applica danno solo se il corpo è nel raggio di danno più piccolo
		if distance_to_body <= explosion_damage_radius:
			# chiama il metodo 'take_damage'
			if body.has_method("take_damage"):
				body.take_damage(explosion_damage_amount)
				print("ESPLOSIONE: Danno inflitto a: ", body.name, ". Danno: ", explosion_damage_amount) # DEBUG

			# Logica specifica per altri barili (se subiscono danno in qualche modo, es. per catena)
			# Ad esempio, se un altro barile è un CharacterBody2D e ha take_damage
			elif body is CharacterBody2D and body.get_collision_layer_value(7): # Se è su Layer 7
				if body.has_method("take_damage"): # E ha un metodo take_damage
					body.take_damage(explosion_damage_amount)
					print("DEBUG: Applicato danno a barile/oggetto distruttibile: ", body.name) # NUOVA RIGA QUI
					print("Explosion damaged another barrel/destructible object!")
				else: # Se non ha take_damage, ma è un barile che deve esplodere a contatto
					if body.has_method("explode"): # Se il barile ha una funzione explode
						body.explode() # Attiva l'esplosione a catena
						print("DEBUG: Attivata esplosione a catena per: ", body.name) # NUOVA RIGA QUI
					print("Explosion hit another barrel!")

		# --- Logica della Shockwave Fisica (Repulsione) ---
		# Applica la forza di repulsione
		# La forza è maggiore vicino al centro e diminuisce con la distanza
		# Usiamo il raggio di ShockwaveArea per il calcolo della forza
		var normalized_distance = clamp(distance_to_body / shockwave_area.shape_owner_get_shape(0, 0).radius, 0.0, 1.0)
		var force_multiplier = 1.0 - normalized_distance # Forza massima vicino, minima ai bordi
		var final_force = direction_to_body * shockwave_force_magnitude * force_multiplier

		if body is CharacterBody2D:
			# Per CharacterBody2D (Duca, Nemici, Casse future se CharacterBody2D)
			# Applica una forza impulsiva. Potresti aver bisogno di una funzione 'apply_knockback'
			# nel loro script o manipolare la loro velocità direttamente.
			if body.has_method("apply_knockback"):
				body.apply_knockback(final_force)
			else:
				# Fallback: manipola direttamente la velocity se non c'è apply_knockback
				body.velocity += final_force / body.mass if body.has_node("mass") else final_force / 10 # Dividi per massa se disponibile, altrimenti un valore arbitrario

		elif body is RigidBody2D:
			# Per RigidBody2D (oggetti fisici distruttibili, detriti)
			body.apply_central_impulse(final_force) # Applica una spinta istantanea

		elif body is StaticBody2D:
			# StaticBody2D (altri barili intatti come il tuo):
			# Non possono essere mossi da forze. L'unica interazione è il danno o l'attivazione.
			# La logica del danno è già sopra. Qui non facciamo altro per la repulsione.
			pass # Non applicare forza a StaticBody2D

func _on_explosion_finished():
	print("DEBUG: Particelle/Suono Finito, liberazione.")
	print("DEBUG: _on_explosion_finished è stata chiamata!")
	queue_free() # Libera la scena dell'esplosione quando gli effetti sono finiti
