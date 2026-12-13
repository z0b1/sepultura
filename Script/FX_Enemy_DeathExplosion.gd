# FX_Enemy_DeathExplosion.gd
# A burst of particles when someone is knocked out. Removes itself when it's done.
extends CPUParticles2D


func _ready() -> void:
	emitting = true
	finished.connect(queue_free)
