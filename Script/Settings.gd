# Settings.gd (created by GameState, reach it with GameState.settings)
# What the player picked in the settings panel (SettingsPanel.gd). Saved together with the progress.
extends Node

signal changed

const VOLUME_STEPS := 10
const DEFAULTS := {"music": VOLUME_STEPS, "sfx": VOLUME_STEPS, "fullscreen": false, "shake": true}
const BUSES := {"music": &"Music", "sfx": &"SFX"}

var values := DEFAULTS.duplicate()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # F11 works in the pause menu too


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_F11 and event.pressed and not event.echo:
		change("fullscreen", not values.fullscreen)


func change(setting: String, value: Variant) -> void:
	values[setting] = value
	apply()
	GameState.save_game()
	changed.emit()


func apply() -> void:
	for setting in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[setting])
		var volume := float(values[setting]) / VOLUME_STEPS
		AudioServer.set_bus_mute(bus, volume <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume * volume, 0.001))) # squared sounds more even
	# the game window inside the Godot editor can't go fullscreen
	if not Engine.is_embedded_in_editor():
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		var is_fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if is_fullscreen != values.fullscreen: # leaves a maximized window alone
			DisplayServer.window_set_mode(mode)


func write(cfg: ConfigFile) -> void:
	for setting in values:
		cfg.set_value("settings", setting, values[setting])


func read(cfg: ConfigFile) -> void:
	for setting in DEFAULTS:
		values[setting] = cfg.get_value("settings", setting, DEFAULTS[setting])
