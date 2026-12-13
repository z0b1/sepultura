# Easter_VIP.gd
# Easter egg: once in a while a VIP in a suit walks in, goes straight past the whole queue
# ("preko reda"), gets served by the cashier on the spot, and leaves.
# You can hit him with cans: he staggers, says something, and coins fall out of his pocket.
# After a few hits he has had enough and runs out of the store.
# Triggers: a small random chance per level (Level.vip_chance), or type V-U-C-I-C during a level.
extends CharacterBody2D

enum Step { WALK_IN, AT_TILL, WALK_OUT, FLEE, GONE }

const LINES_IN := ["Samo da prođem...", "Ja sam ovde samo na sekund.", "Izvinite, hitno je.", "Pustite, pustite..."]
const LINES_OUT := ["Hvala, hvala.", "Vidimo se!", "Sve je pod kontrolom."]
const HIT_LINES := [
	"Pogledajte, molim vas... ovo je napad!",
	"Ovo je hibridni rat!",
	"Ja sam vam rekao, biće bolje!",
	"Nikada se nećemo predati!",
	"Znate li vi ko je ovde radio dvadeset sati dnevno?!",
	"To su sve plaćenici!",
	"Ja ne mogu više... ali hoću!",
	"Imamo najveći rast u regionu!",
]
const FLEE_LINES := [
	"Odlazim! Sve ću vas prijaviti!",
	"Vidimo se na konferenciji za štampu!",
	"Ovo ćete gledati na svim televizijama!",
]
const QUEUE_LINES := ["A red?!", "Preko reda?!", "Pa mi čekamo od jutros!", "Ej, bre!", "Opet on...", "Nema veze, čekaćemo..."]

@export var speed: float = 115.0
@export var time_at_till: float = 2.8
@export var hits_to_flee: int = 3

@onready var sprite: Sprite2D = $Sprite

var level: Node
var _step := Step.GONE
var _target := Vector2.ZERO
var _exit := Vector2.ZERO
var _timer := 0.0
var _t := 0.0
var _hits := 0
var _flash := 0.0
var _stagger := 0.0


func start(the_level: Node, from: Vector2, till: Vector2) -> void:
	level = the_level
	global_position = from
	_exit = from
	_target = till
	_step = Step.WALK_IN
	add_to_group("enemies") # so beer cans hit him (he has no get_angry, so he never counts as a shopper)
	_say(LINES_IN.pick_random(), Color(0.85, 0.9, 1))
	if level.hud and level.hud.has_method("flash_message"):
		level.hud.flash_message("Neko ide PREKO REDA!", 1.8)


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	sprite.self_modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
	if _stagger > 0.0:
		_stagger -= delta
		sprite.rotation = sin(_t * 30.0) * 0.25
		return
	match _step:
		Step.WALK_IN:
			if _walk_to(_target, delta):
				_step = Step.AT_TILL
				_timer = time_at_till
				_arrive()
		Step.AT_TILL:
			sprite.rotation = 0.0
			_timer -= delta
			if _timer <= 0.0:
				_step = Step.WALK_OUT
				_say(LINES_OUT.pick_random(), Color(0.85, 0.9, 1))
		Step.WALK_OUT, Step.FLEE:
			if _walk_to(_exit, delta):
				_step = Step.GONE
				var t := create_tween()
				t.tween_property(self, "modulate:a", 0.0, 0.4)
				t.tween_callback(queue_free)


# Returns true when he has arrived.
func _walk_to(to: Vector2, delta: float) -> bool:
	if global_position.distance_to(to) < 6.0:
		return true
	var dir: Vector2 = level.map.walk_direction(global_position, to) if level and level.map else global_position.direction_to(to)
	global_position += dir * speed * (3.0 if _step == Step.FLEE else 1.0) * delta
	if absf(dir.x) > 0.1:
		sprite.flip_h = dir.x < 0.0
	sprite.rotation = sin(_t * 10.0) * 0.06 # confident little strut
	return false


func _arrive() -> void:
	# the cashier stops talking for once
	if level.cashier and level.cashier.has_method("serve_vip"):
		level.cashier.serve_vip(time_at_till)
	# and the people who have been waiting are not amused
	var shoppers: Array = level.queue_members.duplicate()
	shoppers.shuffle()
	for i in mini(3, shoppers.size()):
		var s = shoppers[i]
		if is_instance_valid(s):
			level.spawn_floating_text(s.global_position + Vector2(0, -56), QUEUE_LINES.pick_random(), Color(1, 0.8, 0.5))


# Hit by a can (or a burp / explosion).
func take_damage(_amount: int) -> void:
	if _step == Step.FLEE or _step == Step.GONE:
		return
	_hits += 1
	_flash = 0.12
	_stagger = 0.45
	if level and level.has_method("spawn_coins"):
		level.spawn_coins(global_position, randi_range(1, 3)) # it falls out of his pocket
	if _hits >= hits_to_flee:
		_step = Step.FLEE
		remove_from_group("enemies")
		_say(FLEE_LINES.pick_random(), Color(1, 0.6, 0.6))
	else:
		_say(HIT_LINES.pick_random(), Color(1, 0.9, 0.6))


func apply_knockback(_force: Vector2) -> void:
	pass


func _say(text: String, color: Color) -> void:
	if level and level.has_method("spawn_floating_text"):
		level.spawn_floating_text(global_position + Vector2(0, -62), text, color)
