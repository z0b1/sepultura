# EndlessWaves.gd
# Endless mode: makes the LevelData for any wave number.
# The look (item they throw, kind of shop, music) goes around levels 1-5 again and again,
# the numbers only go up. Wave 5, 10, 15... is the cashier.
# GameState adds the dynamic difficulty on top, same as for normal levels.
extends RefCounted

const THEMES := 5
const MAX_QUEUE := 20
const MAX_ALIVE := 35   # no more people cutting in while this many are in the shop


# Which level 1-5 this wave borrows its look from.
static func theme(wave: int) -> int:
	return (wave - 1) % THEMES + 1


static func is_boss_wave(wave: int) -> bool:
	return theme(wave) == THEMES


static func make(wave: int) -> LevelData:
	var data := (load("res://Levels/level_%d.tres" % theme(wave)) as LevelData).duplicate() as LevelData
	var n := wave - 1
	if data.is_boss:
		var lap := n / THEMES # 0 for the first cashier, 1 for the second...
		data.boss_hp = roundi(data.boss_hp * (1.0 + 0.35 * lap))
		data.shopper_hp += 20 * lap
		data.throw_damage += 5 * lap
		data.reinforcement_max = 6 + 4 * lap # she can't call people forever, or you could farm kills
		return data
	data.queue_length = mini(8 + 2 * n, MAX_QUEUE)
	data.shopper_hp = 16 + 6 * n
	data.shopper_speed = minf(115.0 + 12.0 * n, 205.0)
	data.aggro_range = minf(200.0 + 20.0 * n, 400.0)
	data.chaser_ratio = minf(0.2 + 0.06 * n, 0.7)
	data.patience = maxf(7.0 - 0.8 * n, 2.0)
	data.throw_damage = 3 + 2 * n # no limit: sooner or later it gets everyone
	data.throw_interval = maxf(2.4 - 0.2 * n, 1.1)
	data.throw_speed = minf(250.0 + 20.0 * n, 420.0)
	data.reinforcement_interval = maxf(3.5 - 0.4 * n, 0.9)
	data.reinforcement_max = 4 + 4 * n
	if data.queue_length > 12: # a long line needs a big shop
		data.map_size = Vector2i(36, 23)
	return data


# Damage multiplier for things LevelData doesn't cover: punches, and the cashier's attacks.
static func damage_mult(wave: int) -> float:
	return 1.0 + 0.06 * (wave - 1)
