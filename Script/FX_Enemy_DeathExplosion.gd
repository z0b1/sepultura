# Explosion.gd (Questo sarà ora solo per il nemico e future esplosioni semplici)
extends CPUParticles2D

@onready var explosion_sound_player = $"Audio_ExplosionSound"

func _ready():
	# Avvia l'emissione delle particelle (se One Shot è true)
	emitting = true

	# Connettiti al segnale 'finished' del nodo delle particelle
	finished.connect(Callable(self, "queue_free"))

	# verifica che esista e riproduci audio
	if explosion_sound_player:
		explosion_sound_player.play()
	
