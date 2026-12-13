# Cashier.gd
# The cashier in levels 1-4. She doesn't fight, she just won't stop talking.
extends Node2D

const YAP_LINES := [
	"...i onda ja njoj kažem...",
	"A jesi čula za Desu?",
	"Ma nemoj mi pričati!",
	"Samo da završim, sekund...",
	"...a onaj njen muž, joooj...",
	"Kakve su ti cene, bre...",
	"I šta mislite, šta je on rekao?",
	"Nemam sitno. Imate li sitno?",
	"...pa sam posle otišla kod sestre...",
	"Čekajte, menjam rolnu.",
]

@export var yap_interval: float = 2.6

@onready var bubble: Label = $Bubble
@onready var sprite: Sprite2D = $Sprite

var _voice := preload("res://Script/Babble.gd").new()

var _done := false
var _vip_timer := 0.0


func _ready() -> void:
	add_child(_voice)
	_next_line()
	var t := Timer.new()
	t.wait_time = yap_interval
	t.autostart = true
	t.timeout.connect(_next_line)
	add_child(t)


func _process(_delta: float) -> void:
	sprite.position.y = sin(Time.get_ticks_msec() / 160.0) * 1.5 # talking bob


func _next_line() -> void:
	if _done or _vip_timer > 0.0:
		return
	_talk(YAP_LINES.pick_random())


func _talk(text: String) -> void:
	bubble.text = text
	_voice.say(text)


# Easter egg: the VIP gets served instantly.
func serve_vip(duration: float) -> void:
	if _done:
		return
	_vip_timer = duration
	_talk("Izvolite, izvolite! Za vas odmah!")
	bubble.modulate = Color(1, 0.95, 0.6)
	get_tree().create_timer(duration).timeout.connect(func():
		_vip_timer = 0.0
		if not _done:
			bubble.modulate = Color.WHITE
			_next_line()
	)


# Called when the queue is cleared.
func call_next() -> void:
	_done = true
	_talk("Izvolite, sledeći!")
	bubble.modulate = Color(0.6, 1, 0.6)
