# HUD.gd
# The in-level HUD, built in code (Level.tscn only has the HUD CanvasLayer with this script).
#   top left:     card with your character, HP bar, level name, how many are left in the queue, what they throw
#   top center:   boss bar (level 5)
#   top right:    speedrun timer (endless mode: knockouts and the record), combo counter with its timer and money multiplier
#   bottom left:  power slots (dash, shaken can, burp, rakija) with cooldowns, plus chips for active buffs
#   bottom right: money
#   center:       message banner, level-complete card
# Level.gd talks to it through the set_* / show_* functions below.
extends CanvasLayer

const RED := Color(0.86, 0.09, 0.12)
const YELLOW := Color(1.0, 0.83, 0.1)
const PANEL_BG := Color(0.07, 0.05, 0.06, 0.84)
const TITLE_FONT := preload("res://Assets/Fonts/Bungee.ttf")
const COIN_TEX := preload("res://Assets/Images/Entities/novac.png")
const CharacterView := preload("res://Script/CharacterView.gd")

var _card: Control
var _timer_box: Control
var _hp_bar: HpBar
var _level_num: Label
var _level_title: Label
var _queue_label: Label
var _item_icon: TextureRect
var _item_label: Label
var _boss_box: VBoxContainer
var _boss_bar: HpBar
var _combo_box: VBoxContainer
var _combo_num: Label
var _combo_mult: Label
var _combo_timer: ColorRect
var _money_box: Control
var _money_label: Label
var _money_shown := -1
var _abilities: AbilityBar
var _controls: Label
var _banner: PanelContainer
var _banner_label: Label
var _banner_sub: Label
var _banner_tween: Tween
var _complete: ColorRect
var _complete_card: Control
var _complete_title: Label
var _complete_unlock: Label
var _complete_hint: Label
var _player: Node
var _timer_label: Label
var _timer_sub: Label
var _difficulty_chip: Label
var _complete_stats: Label


func _ready() -> void:
	_build_top_left()
	_build_boss_bar()
	_build_timer()
	_build_combo()
	_build_bottom()
	_build_banner()
	_build_complete()
	_ignore_mouse(self) # clicks must reach the player (throwing), never the HUD


# ---------------------------------------------------------------- API used by Level.gd
func set_health(current: int, maximum: int) -> void:
	_hp_bar.set_values(current, maximum)


func set_level(index: int, count: int, title: String) -> void:
	_level_num.text = "NIVO %d/%d" % [index, count]
	_level_title.text = title


func set_wave(wave: int, title: String) -> void:
	_level_num.text = "TALAS %d" % wave
	_level_title.text = title


func set_queue_text(text: String) -> void:
	_queue_label.text = text


func set_item_hint(item_name: String) -> void:
	_item_label.text = "gađaju te: " + item_name if item_name != "" else ""


func set_item_icon(tex: Texture2D) -> void:
	_item_icon.texture = tex
	_item_icon.visible = tex != null


func set_controls_text(text: String) -> void:
	_controls.text = text
	_controls.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(10.0)
	t.tween_property(_controls, "modulate:a", 0.0, 1.5) # the pause menu lists the controls too


func show_boss_bar(show_it: bool) -> void:
	_boss_box.visible = show_it


func set_boss_health(current: int, maximum: int) -> void:
	_boss_bar.set_values(current, maximum)


func show_intro(text: String) -> void:
	if text != "":
		flash_message(text, 2.4)


# The first line is big, the rest is smaller.
func flash_message(text: String, duration: float = 2.5) -> void:
	text = text.replace("\r", "") # Windows line endings in .tres texts would show as empty lines
	_banner_label.text = text.get_slice("\n", 0)
	_banner_sub.text = text.substr(_banner_label.text.length()).strip_edges()
	_banner_sub.visible = _banner_sub.text != ""
	if _banner_tween:
		_banner_tween.kill()
	_banner.reset_size()
	# in the free space between the level card and the timer, so it doesn't cover the queue;
	# in the boss fight it goes under her HP bar
	var left := _card.position.x + _card.get_combined_minimum_size().x
	var right := _banner.get_viewport_rect().size.x - 12.0 - _timer_box.get_combined_minimum_size().x
	_banner.position = Vector2((left + right - _banner.size.x) / 2.0, 76.0 if _boss_box.visible else 14.0)
	_banner.pivot_offset = _banner.size / 2.0
	_banner.scale = Vector2(0.6, 0.6)
	_banner.modulate.a = 0.0
	var t := create_tween()
	_banner_tween = t
	t.set_parallel(true)
	t.tween_property(_banner, "modulate:a", 1.0, 0.15)
	t.tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_interval(duration)
	t.chain().tween_property(_banner, "modulate:a", 0.0, 0.4)


func set_combo(count: int) -> void:
	_combo_box.visible = count >= 2
	if count < 2:
		return
	var mult := clampi(1 + count / 5, 1, 5)
	_combo_num.text = "x%d" % count
	_combo_mult.text = "PARE x%d" % mult
	_combo_mult.visible = mult > 1
	_combo_num.pivot_offset = Vector2(_combo_num.size.x, _combo_num.size.y / 2.0) # grow to the left
	_combo_num.scale = Vector2.ONE * 1.6
	create_tween().tween_property(_combo_num, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_money(amount: int) -> void:
	if amount == _money_shown:
		return
	var went_up := amount > _money_shown and _money_shown >= 0
	_money_shown = amount
	_money_label.text = str(amount)
	if went_up:
		_money_box.pivot_offset = _money_box.size
		_money_box.scale = Vector2.ONE * 1.15
		create_tween().tween_property(_money_box, "scale", Vector2.ONE, 0.15)


# The power slots read cooldowns straight from the player every frame.
func set_player(p: Node) -> void:
	_player = p
	_abilities.player = p


func show_level_complete(title: String, was_last: bool, unlock_text: String = "", stats_text: String = "") -> void:
	_complete_title.text = title
	_complete_stats.text = stats_text
	_complete_stats.visible = stats_text != ""
	_complete_unlock.text = unlock_text
	_complete_unlock.visible = unlock_text != ""
	_complete_hint.text = "kraj igre" if was_last else "u prodavnicu"
	if GameState.endless:
		_complete_hint.text += " (%d sekundi)" % int(GameState.ENDLESS_SHOP_TIME)
	_complete.show()
	await get_tree().process_frame
	_complete_card.pivot_offset = _complete_card.size / 2.0
	_complete_card.scale = Vector2(0.7, 0.7)
	create_tween().tween_property(_complete_card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	if GameState.endless: # knockouts matter here, not the time
		_timer_label.text = "UBIJENO %d" % GameState.kills
		_timer_label.add_theme_color_override("font_color", YELLOW if GameState.kills_record else Color(0.75, 0.92, 1))
		_timer_sub.text = "NOVI REKORD!" if GameState.kills_record else "rekord %d" % GameState.best_kills
	else:
		_timer_label.text = GameState.format_time(GameState.run_time)
		_timer_sub.text = ("nivo " if GameState.run_official else "VEŽBA · nivo ") + GameState.format_time(GameState.level_time)
	if is_instance_valid(_player):
		_abilities.queue_redraw()
		if _combo_box.visible:
			_combo_timer.scale.x = clampf(_player.combo_timer / _player.combo_time, 0.0, 1.0)


# ---------------------------------------------------------------- building
func _build_top_left() -> void:
	var card := _panel(PANEL_BG, RED)
	card.position = Vector2(12, 12)
	add_child(card)
	_card = card
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var portrait := CharacterView.new()
	portrait.custom_minimum_size = Vector2(56, 56)
	row.add_child(portrait)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	col.add_child(title_row)
	_level_num = _label("NIVO 1/5", 14, YELLOW, TITLE_FONT)
	title_row.add_child(_level_num)
	_level_title = _label("", 16, Color.WHITE)
	title_row.add_child(_level_title)

	_hp_bar = HpBar.new()
	_hp_bar.custom_minimum_size = Vector2(240, 20)
	_hp_bar.fill_color = Color(0.9, 0.15, 0.17)
	col.add_child(_hp_bar)

	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	col.add_child(info)
	_queue_label = _label("U redu: 0", 15, YELLOW)
	info.add_child(_queue_label)
	info.add_child(_label("·", 15, Color(1, 1, 1, 0.5)))
	_item_label = _label("", 15, Color(0.85, 0.85, 0.85))
	info.add_child(_item_label)
	_item_icon = TextureRect.new()
	_item_icon.custom_minimum_size = Vector2(28, 28)
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_item_icon.hide()
	info.add_child(_item_icon)
	_difficulty_chip = _label("", 13, GameState.difficulty_color())
	_difficulty_chip.text = "Težina: " + GameState.difficulty_name()
	_difficulty_chip.tooltip_text = GameState.difficulty_text()
	col.add_child(_difficulty_chip)


func _build_boss_bar() -> void:
	_boss_box = VBoxContainer.new()
	_boss_box.add_theme_constant_override("separation", 2)
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.offset_left = -120 # a bit right of center so it clears the level card
	_boss_box.offset_right = 340
	_boss_box.offset_top = 16
	add_child(_boss_box)
	var name_label := _label("KASIRKA · KRALJICA BRBLJANJA", 17, Color(1, 0.9, 0.85), TITLE_FONT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_constant_override("outline_size", 6)
	_boss_box.add_child(name_label)
	_boss_bar = HpBar.new()
	_boss_bar.custom_minimum_size = Vector2(460, 22)
	_boss_bar.fill_color = Color(0.8, 0.1, 0.5)
	_boss_bar.markers = [0.66, 0.33] # phase changes
	_boss_bar.show_numbers = false
	_boss_box.add_child(_boss_bar)
	_boss_box.hide()


func _build_combo() -> void:
	_combo_box = VBoxContainer.new()
	_combo_box.add_theme_constant_override("separation", 0)
	_combo_box.anchor_left = 1.0
	_combo_box.anchor_right = 1.0
	_combo_box.offset_left = -200
	_combo_box.offset_right = -18
	_combo_box.offset_top = 66
	add_child(_combo_box)
	var small := _label("KOMBO", 16, Color(1, 0.78, 0.55), TITLE_FONT)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_box.add_child(small)
	_combo_num = _label("x2", 46, Color(1, 0.55, 0.12), TITLE_FONT)
	_combo_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_num.add_theme_constant_override("outline_size", 10)
	_combo_box.add_child(_combo_num)
	var timer_bg := ColorRect.new()
	timer_bg.color = Color(0, 0, 0, 0.55)
	timer_bg.custom_minimum_size = Vector2(0, 6)
	_combo_box.add_child(timer_bg)
	_combo_timer = ColorRect.new()
	_combo_timer.color = Color(1, 0.55, 0.12)
	_combo_timer.set_anchors_preset(Control.PRESET_FULL_RECT)
	timer_bg.resized.connect(func(): _combo_timer.pivot_offset = Vector2(timer_bg.size.x, 0))
	timer_bg.add_child(_combo_timer)
	_combo_mult = _label("PARE x2", 18, YELLOW, TITLE_FONT)
	_combo_mult.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_box.add_child(_combo_mult)
	_combo_box.hide()


func _build_timer() -> void:
	var box := _panel(PANEL_BG, Color(0.55, 0.85, 1))
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -12
	box.offset_right = -12
	box.offset_top = 12
	add_child(box)
	_timer_box = box
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	box.add_child(col)
	_timer_label = _label("0:00.00", 20, Color(0.75, 0.92, 1), TITLE_FONT)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_label.custom_minimum_size = Vector2(120, 0)
	col.add_child(_timer_label)
	_timer_sub = _label("", 12, Color(1, 1, 1, 0.7))
	_timer_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_timer_sub)


func _build_bottom() -> void:
	_abilities = AbilityBar.new()
	_abilities.anchor_top = 1.0
	_abilities.anchor_bottom = 1.0
	_abilities.offset_left = 14
	_abilities.offset_right = 480
	_abilities.offset_top = -110
	_abilities.offset_bottom = -18
	add_child(_abilities)

	var money := _panel(PANEL_BG, YELLOW)
	money.anchor_left = 1.0
	money.anchor_right = 1.0
	money.anchor_top = 1.0
	money.anchor_bottom = 1.0
	money.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	money.grow_vertical = Control.GROW_DIRECTION_BEGIN
	money.offset_left = -12
	money.offset_top = -12
	money.offset_right = -12
	money.offset_bottom = -12
	add_child(money)
	_money_box = money
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	money.add_child(row)
	var coin := TextureRect.new()
	coin.texture = COIN_TEX
	coin.custom_minimum_size = Vector2(46, 32)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(coin)
	_money_label = _label("0", 24, YELLOW, TITLE_FONT)
	_money_label.custom_minimum_size = Vector2(48, 0)
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_money_label)

	_controls = _label("", 13, Color(1, 1, 1, 0.9))
	_controls.anchor_left = 0.5
	_controls.anchor_right = 0.5
	_controls.anchor_top = 1.0
	_controls.anchor_bottom = 1.0
	_controls.offset_left = -268
	_controls.offset_right = 442
	_controls.offset_top = -60
	_controls.offset_bottom = -16
	_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_controls)


func _build_banner() -> void:
	_banner = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.03, 0.04, 0.82)
	style.border_color = YELLOW
	style.border_width_top = 3
	style.border_width_bottom = 3
	style.set_corner_radius_all(4)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	_banner.add_theme_stylebox_override("panel", style)
	_banner.modulate.a = 0.0
	add_child(_banner)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", -2)
	_banner.add_child(lines)
	_banner_label = _label("", 26, Color(1, 0.95, 0.75))
	_banner_label.add_theme_constant_override("outline_size", 6)
	_banner_sub = _label("", 17, Color(1, 1, 1, 0.9))
	for l in [_banner_label, _banner_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(l)


func _build_complete() -> void:
	_complete = ColorRect.new()
	_complete.color = Color(0.04, 0.02, 0.03, 0.72)
	_complete.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_complete)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_complete.add_child(center)
	var card := _panel(Color(0.12, 0.08, 0.09, 0.97), YELLOW, 3)
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)
	_complete_card = card
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)
	_complete_title = Label.new()
	_complete_title.theme_type_variation = &"TitleLabel"
	_complete_title.add_theme_color_override("font_color", YELLOW)
	_complete_title.add_theme_font_size_override("font_size", 42)
	_complete_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_complete_title)
	_complete_unlock = _label("", 22, Color(0.6, 1, 0.45))
	_complete_unlock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_unlock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_complete_unlock)
	_complete_stats = _label("", 18, Color(0.75, 0.92, 1))
	_complete_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_complete_stats)
	var hint := HBoxContainer.new()
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	hint.add_theme_constant_override("separation", 10)
	col.add_child(hint)
	hint.add_child(key_cap("SPACE", 18))
	_complete_hint = _label("u prodavnicu", 22, Color.WHITE)
	hint.add_child(_complete_hint)
	_complete.hide()


# ---------------------------------------------------------------- helpers
func _panel(bg: Color, border: Color, border_w := 2) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.border_width_left = border_w + 3
	s.set_corner_radius_all(8)
	s.content_margin_left = 12
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_offset = Vector2(0, 4)
	s.shadow_size = 2
	p.add_theme_stylebox_override("panel", s)
	return p


func _label(text: String, size: int, color: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	if font:
		l.add_theme_font_override("font", font)
	return l


# A little keyboard key, e.g. [SPACE]. Also used by the pause menu.
static func key_cap(text: String, size: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.92, 0.9, 0.86)
	s.border_color = Color(0.45, 0.42, 0.4)
	s.border_width_bottom = 4
	s.set_corner_radius_all(5)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 2
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.12, 0.1, 0.1))
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _ignore_mouse(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(child)


# ---------------------------------------------------------------- HP bar with a lagging "damage" part
class HpBar extends Control:
	var value := 1.0
	var max_value := 1.0
	var lag := 1.0             # the light part that catches up after a hit
	var fill_color := Color.RED
	var markers: Array = []    # fractions where to draw small ticks
	var show_numbers := true
	var _flash := 0.0

	func set_values(current: float, maximum: float) -> void:
		if current < value:
			_flash = 1.0
		value = current
		max_value = maxf(1.0, maximum)
		if lag < value:
			lag = value
		queue_redraw()

	func _process(delta: float) -> void:
		if lag > value or _flash > 0.0:
			lag = move_toward(lag, value, max_value * 0.6 * delta)
			_flash = maxf(0.0, _flash - delta * 4.0)
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r.grow(2), Color.BLACK)
		draw_rect(r, Color(0.16, 0.1, 0.11))
		var w := size.x
		draw_rect(Rect2(0, 0, w * clampf(lag / max_value, 0, 1), size.y), Color(1, 0.9, 0.75))
		var fill_w := w * clampf(value / max_value, 0, 1)
		draw_rect(Rect2(0, 0, fill_w, size.y), fill_color.lerp(Color.WHITE, _flash * 0.6))
		draw_rect(Rect2(0, 0, fill_w, size.y * 0.35), Color(1, 1, 1, 0.18)) # shine
		for m in markers:
			draw_line(Vector2(w * m, 0), Vector2(w * m, size.y), Color(0, 0, 0, 0.7), 2)
		if show_numbers:
			var font := get_theme_default_font()
			var txt := "%d / %d" % [int(value), int(max_value)]
			var fs := int(size.y * 0.8)
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var pos := Vector2((w - tw) / 2.0, size.y / 2.0 + fs * 0.36)
			draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color.BLACK)
			draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


# ---------------------------------------------------------------- power slots
# One square per power: icon, key, cooldown shade with seconds, dash charges. Buffs are chips above.
class AbilityBar extends Control:
	const SLOT := 58.0
	const GAP := 10.0
	const YELLOW := Color(1.0, 0.83, 0.1)
	const SPEED_TEX := preload("res://Assets/Images/Drops/Powerup_Speed.png")
	const CAN_TEX := preload("res://Assets/Images/Entities/piva.png")
	const GUITAR_TEX := preload("res://Assets/Images/Entities/gitara.png")
	const GuitarScript := preload("res://Script/Guitar.gd")
	var player: Node

	func _slots() -> Array:
		var p := player
		var list := []
		list.append({"key": "R", "icon": CAN_TEX, "cd": p.reload_cd, "cd_max": p.reload_time,
			"count": "%d/%d" % [p.ammo, p.mag_size], "empty": p.ammo <= 0})
		var charges: int = p.dash_charges
		var max_ch: int = p.max_dash_charges()
		list.append({"key": "SPACE", "icon": SPEED_TEX,
			"cd": 0.0 if charges > 0 else p.dash_cd, "cd_max": p.dash_recharge,
			"count": "%d/%d" % [charges, max_ch] if max_ch > 1 else ""})
		list.append({"key": "D.KLIK", "icon": CAN_TEX, "tint": Color(1, 0.7, 0.4),
			"cd": p.heavy_cd, "cd_max": p.heavy_cooldown})
		if GameState.has_ability("burp"):
			list.append({"key": "E", "draw": "burp", "cd": p.burp_cd, "cd_max": p.burp_cooldown})
		if GameState.has_ability("rakija"):
			list.append({"key": "Q", "draw": "rakija", "cd": p.rakija_cd, "cd_max": p.rakija_cooldown})
		for c in p.get_children():
			if c.get_script() == GuitarScript:
				var total: float = c.ACTIVE_TIME + c.REST_TIME
				var rest: float = total - c.cycle_time if c.cycle_time > c.ACTIVE_TIME else 0.0
				list.append({"key": "AUTO", "icon": GUITAR_TEX, "cd": rest, "cd_max": c.REST_TIME})
		return list

	func _chips() -> Array:
		var p := player
		var chips := []
		if GameState.has_ability("double"):
			chips.append(["Dupla limenka", Color(0.55, 0.85, 1)])
		if GameState.has_ability("dash"):
			chips.append(["Drugi vetar", Color(0.55, 0.85, 1)])
		if p.rage_timer > 0.0:
			chips.append(["BES %.0fs" % ceilf(p.rage_timer), Color(1, 0.4, 0.3)])
		if p.extra_cans > 0:
			chips.append(["Šestopak x%d" % p.extra_cans, YELLOW])
		if p.speed_boost_timer > 0.0:
			chips.append(["Kafa %.0fs" % ceilf(p.speed_boost_timer), Color(0.85, 0.65, 0.45)])
		if p.shield_hits > 0:
			chips.append(["Kesa x%d" % p.shield_hits, Color(0.5, 0.85, 1)])
		return chips

	func _draw() -> void:
		if not is_instance_valid(player):
			return
		var font := get_theme_default_font()
		var base_y := size.y - SLOT
		# chips row
		var x := 0.0
		for chip in _chips():
			var tw := font.get_string_size(chip[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var r := Rect2(x, base_y - 32, tw + 18, 22)
			draw_style_box(_round(Color(0.07, 0.05, 0.06, 0.85), chip[1], 11), r)
			draw_string(font, Vector2(x + 9, r.end.y - 6), chip[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, chip[1])
			x += r.size.x + 6
		# slots
		x = 0.0
		for s in _slots():
			var r := Rect2(x, base_y, SLOT, SLOT)
			var ready: bool = s.cd <= 0.0
			var border := YELLOW if ready else Color(0.4, 0.35, 0.35)
			if s.get("empty", false) and int(Time.get_ticks_msec() / 200) % 2 == 0:
				border = Color(1, 0.25, 0.2) # out of cans: blink
			draw_style_box(_round(Color(0.07, 0.05, 0.06, 0.88), border, 8), r)
			var inner := r.grow(-10)
			if s.has("icon"):
				var tex: Texture2D = s.icon
				var k := minf(inner.size.x / tex.get_width(), inner.size.y / tex.get_height())
				var ts := tex.get_size() * k
				draw_texture_rect(tex, Rect2(inner.get_center() - ts / 2.0, ts), false, s.get("tint", Color.WHITE))
			elif s.draw == "burp":
				var c := inner.get_center()
				for i in 3:
					draw_arc(c, 5.0 + i * 7.0, 0, TAU, 28, Color(0.6, 1, 0.5, 1.0 - i * 0.25), 3.0)
			elif s.draw == "rakija":
				var c := inner.get_center() + Vector2(0, 3)
				draw_rect(Rect2(c.x - 9, c.y - 6, 18, 22), Color(0.85, 0.95, 1, 0.9))
				draw_rect(Rect2(c.x - 4, c.y - 18, 8, 12), Color(0.85, 0.95, 1, 0.9))
				draw_rect(Rect2(c.x - 5, c.y - 21, 10, 4), Color(0.86, 0.09, 0.12))
				draw_rect(Rect2(c.x - 7, c.y + 2, 14, 8), Color(0.86, 0.09, 0.12))
			if not ready:
				var frac := clampf(s.cd / maxf(0.01, s.cd_max), 0.0, 1.0)
				var h := (SLOT - 4) * frac
				draw_rect(Rect2(r.position.x + 2, r.end.y - 2 - h, SLOT - 4, h), Color(0, 0, 0, 0.65))
				var secs := "%.0f" % ceilf(s.cd) if s.cd >= 1.0 else "%.1f" % s.cd
				var sw := font.get_string_size(secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				var sp := Vector2(r.get_center().x - sw / 2.0, r.get_center().y + 6)
				draw_string_outline(font, sp, secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color.BLACK)
				draw_string(font, sp, secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
			if s.get("count", "") != "":
				draw_string_outline(font, r.position + Vector2(5, 16), s.count, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
				draw_string(font, r.position + Vector2(5, 16), s.count, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, YELLOW)
			# key badge
			var kw := font.get_string_size(s.key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var kr := Rect2(r.get_center().x - kw / 2.0 - 5, r.end.y - 8, kw + 10, 16)
			draw_style_box(_round(Color(0.92, 0.9, 0.86), Color(0.45, 0.42, 0.4), 4), kr)
			draw_string(font, Vector2(kr.position.x + 5, kr.end.y - 4), s.key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.12, 0.1, 0.1))
			x += SLOT + GAP

	func _round(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = border
		s.set_border_width_all(2)
		s.set_corner_radius_all(radius)
		return s
