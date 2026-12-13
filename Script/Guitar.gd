# Guitar.gd
# The guitar from the shop: it spins around the player and whacks everyone it touches.
# Player_Drunk creates it in _apply_upgrades() when the "gitara" upgrade is bought.
# Held by the neck, so the body is on the outside.
extends Node2D

const TEXTURE := preload("res://Assets/Images/Entities/gitara.png")
const INNER_RADIUS := 20.0    # where the guitar starts, measured from the player
const LENGTH := 56.0
const HIT_WIDTH := 20.0       # how close to the guitar an enemy has to be
const HIT_COOLDOWN := 0.4     # the same enemy can't be hit more often than this
const KNOCKBACK := 260.0
const ACTIVE_TIME := 4.0      # it spins for a while...
const REST_TIME := 3.0        # ...then the drunk needs a break (cooldown)

var damage := 8
var spin_speed := 6.5         # radians per second
var player: Node2D

var _recent_hits := {}        # enemy instance id -> seconds until it can be hit again
var cycle_time := 0.0         # 0..ACTIVE_TIME spinning, then resting until ACTIVE_TIME + REST_TIME


func setup(owner_player: Node2D, level: int) -> void:
	player = owner_player
	damage = 8 + 5 * (level - 1)
	spin_speed = 6.5 + 1.0 * (level - 1)


func _ready() -> void:
	position = Vector2(0, -8)
	z_index = 3
	visible = false
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.scale = Vector2.ONE * (LENGTH / TEXTURE.get_width())
	sprite.position.x = INNER_RADIUS + LENGTH / 2.0
	sprite.flip_h = true
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if not player.controls_enabled:
		return
	cycle_time = fmod(cycle_time + delta, ACTIVE_TIME + REST_TIME)
	var resting := cycle_time > ACTIVE_TIME
	if not resting and not visible: # it starts spinning
		GameState.sfx.play("guitar")
	visible = not resting
	if resting:
		return
	rotation = wrapf(rotation + spin_speed * delta, 0.0, TAU)
	for id in _recent_hits.keys():
		_recent_hits[id] -= delta
		if _recent_hits[id] <= 0.0:
			_recent_hits.erase(id)

	var raging: bool = player.rage_timer > 0.0
	modulate = Color(1, 0.6, 0.4) if raging else Color.WHITE
	var dir := Vector2.from_angle(global_rotation)
	var from := global_position + dir * INNER_RADIUS
	var to := global_position + dir * (INNER_RADIUS + LENGTH)
	for e in get_tree().get_nodes_in_group("enemies"):
		if _recent_hits.has(e.get_instance_id()) or not e.has_method("take_damage"):
			continue
		var closest := Geometry2D.get_closest_point_to_segment(e.global_position, from, to)
		if closest.distance_to(e.global_position) > HIT_WIDTH or _shelf_between(e.global_position):
			continue
		_recent_hits[e.get_instance_id()] = HIT_COOLDOWN
		if e.has_method("apply_knockback"):
			e.apply_knockback(player.global_position.direction_to(e.global_position) * KNOCKBACK)
		e.take_damage(damage * 2 if raging else damage)


# No hitting people through shelves and walls (the counter is low enough to reach over).
func _shelf_between(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(player.global_position, point, 1 << 4)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()
