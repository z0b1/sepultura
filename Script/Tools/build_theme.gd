# build_theme.gd
# Builds the game's UI theme (Assets/UI/sepultura_theme.tres). The theme is set as the project theme
# (gui/theme/custom), and GameState applies it again in case project.godot loses that setting.
# Re-run after changing colors here:
#   godot --headless --path . -s res://Script/Tools/build_theme.gd
# (or edit the .tres in the editor's theme editor and forget this script)
extends SceneTree

const OUT := "res://Assets/UI/sepultura_theme.tres"
const RED := Color(0.86, 0.09, 0.12)
const DARK_RED := Color(0.55, 0.05, 0.08)
const YELLOW := Color(1.0, 0.83, 0.1)
const BG := Color(0.13, 0.09, 0.10)
const BG_LIGHT := Color(0.20, 0.14, 0.15)


func _init() -> void:
	var body := FontVariation.new()
	body.base_font = load("res://Assets/Fonts/Baloo2.ttf") # rounded, easy to read, has č ć š ž đ
	body.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	body.fallbacks = [load("res://Assets/Fonts/Bungee.ttf")] # for any symbol Baloo lacks
	var title_font: Font = load("res://Assets/Fonts/Bungee.ttf")

	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 18

	# Labels: soft drop shadow everywhere so text reads on the busy shop floor
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	t.set_constant("shadow_offset_x", "Label", 2)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_color("font_outline_color", "Label", Color.BLACK)
	t.set_constant("line_spacing", "Label", -6) # Baloo has tall line metrics

	# Big headings ("SEPULTURA", "PRODAVNICA", "PAUZA"...): theme_type_variation = "TitleLabel"
	t.add_type("TitleLabel")
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", title_font)
	t.set_color("font_color", "TitleLabel", RED)
	t.set_color("font_outline_color", "TitleLabel", Color.BLACK)
	t.set_constant("outline_size", "TitleLabel", 14)
	t.set_color("font_shadow_color", "TitleLabel", Color(0, 0, 0, 0.8))
	t.set_constant("shadow_offset_x", "TitleLabel", 5)
	t.set_constant("shadow_offset_y", "TitleLabel", 6)
	t.set_font_size("font_size", "TitleLabel", 64)

	# Buttons: chunky Maxi red with a hard shadow, yellow on hover
	t.set_stylebox("normal", "Button", _box(BG_LIGHT, RED, 3))
	t.set_stylebox("hover", "Button", _box(RED, YELLOW, 3))
	t.set_stylebox("pressed", "Button", _box(DARK_RED, YELLOW, 3, 0))
	t.set_stylebox("hover_pressed", "Button", _box(DARK_RED, YELLOW, 3, 0))
	t.set_stylebox("disabled", "Button", _box(Color(0.12, 0.11, 0.11), Color(0.32, 0.28, 0.28), 2))
	var focus := _box(Color.TRANSPARENT, YELLOW, 3, 0)
	focus.draw_center = false
	focus.expand_margin_left = 3
	focus.expand_margin_right = 3
	focus.expand_margin_top = 3
	focus.expand_margin_bottom = 3
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", Color(1, 0.96, 0.9))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", YELLOW)
	t.set_color("font_hover_pressed_color", "Button", YELLOW)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.46, 0.46))
	t.set_color("font_outline_color", "Button", Color.BLACK)
	t.set_constant("outline_size", "Button", 4)

	# Panels / cards
	t.set_stylebox("panel", "PanelContainer", _box(BG, RED, 2, 5))
	t.set_stylebox("panel", "Panel", _box(BG, RED, 2, 5))

	# Progress bars (boss HP)
	t.set_stylebox("background", "ProgressBar", _box(Color(0.08, 0.05, 0.06, 0.9), Color.BLACK, 2, 0))
	t.set_stylebox("fill", "ProgressBar", _box(RED, Color.TRANSPARENT, 0, 0))

	# Tooltips
	t.set_stylebox("panel", "TooltipPanel", _box(Color(0.08, 0.06, 0.07, 0.95), YELLOW, 2, 0))
	t.set_color("font_color", "TooltipLabel", Color.WHITE)

	var err := ResourceSaver.save(t, OUT)
	print("theme saved: ", OUT, " err=", err)
	quit()


# A flat box with a border, rounded corners and a hard drop shadow (shadow 0 = flat, used when pressed).
func _box(bg: Color, border: Color, border_w: int, shadow := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(6)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 6
	s.content_margin_bottom = 8
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.6)
		s.shadow_offset = Vector2(0, shadow)
		s.shadow_size = 1
	return s
