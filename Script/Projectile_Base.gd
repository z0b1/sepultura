# projectile.gd
extends Area2D

# --- VARIABILI ---
@export var max_lifetime: float = 1.5 # Tempo in secondi prima che il proiettile si distrugga

var game_node_reference: Node2D = null
var speed = 450
var direction = Vector2.UP 
var destroy_area_limits: Rect2 # Limiti area proiettile
var damage_amount = 3 # Danno inflitto dal proiettile
var owner_node: Node2D = null # Chi ha sparato questo proiettile?

func _ready():
	# Crea un Timer per autodistruggere il proiettile dopo un certo tempo
	var timer = Timer.new()
	add_child(timer) # Aggiunge il timer come figlio del proiettile
	timer.wait_time = max_lifetime
	timer.one_shot = true # Il timer scatta una sola volta
	timer.timeout.connect(queue_free) # Collega il segnale timeout alla distruzione del proiettile
	timer.start() # Avvia il timer

func _process(delta):
	global_position += direction * speed * delta
	
func _on_body_entered(body: PhysicsBody2D):

	# Ignora il nodo che ha sparato il proiettile!
	if body == owner_node:
		return # Se il proiettile colpisce il suo proprietario, non fare nulla e non distruggerti

		# CONTROLLIAMO SE IL CORPO PUÒ PRENDERE DANNO! (Sia Duca che Nemici)
	if body.has_method("take_damage"): # ha la funzione take damage?
		body.take_damage(damage_amount)
		print("PROIETTILE: Danno inflitto a: ", body.name, ". Danno: ", damage_amount) # DEBUG
		queue_free() # Distrugge il proiettile dopo aver fatto il suo dovere
		return # Esci dalla funzione dopo aver fatto danno

	# SE NON HA LA FUNZIONE TAKE_DAMAGE, ALLORA DEVE ESSERE QUALCOSA CHE FERMA IL PROIETTILE SENZA SUBIRE DANNO
	# Questo include i muri e oggetti statici che sono su Layer 5 (Static_Environment).
	if (body.collision_layer & (1 << (5 - 1))): # Se il corpo è sul Layer 5 (Static_Environment)
		queue_free() # Distrugge il proiettile
		return # Esci dopo aver colpito l'ambiente

	else:
		# Se non ha preso danno e non è l'ambiente, il proiettile semplicemente sparisce
		print("PROIETTILE: Colpito un corpo non dannaggiabile o non Boundary. Nome: ", body.name, ". Sparisco.") # DEBUG
		queue_free() # Fallo sparire e basta
