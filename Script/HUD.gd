# HUD.gd
# Shows HP, level, how many people are left in the queue, the boss bar, and messages.
extends CanvasLayer

@onready var health_bar: TextureProgressBar = $HealthBar
@onready var level_label: Label = $LevelLabel
@onready var queue_label: Label = $QueueLabel
@onready var item_label: Label = $ItemLabel
@onready var boss_box: Control = $BossBox
@onready var boss_bar: ProgressBar = $BossBox/BossBar
@onready var message_label: Label = $MessageLabel
@onready var complete_panel: Control = $CompletePanel
@onready var complete_title: Label = $CompletePanel/VBox/Title
@onready var complete_hint: Label = $CompletePanel/VBox/Hint
@onready var complete_unlock: Label = $CompletePanel/VBox/Unlock
@onready var status_label: Label = $StatusLabel
@onready var money_label: Label = $MoneyLabel
@onready var combo_label: Label = $ComboLabel

var _message_tween: Tween


func _ready() -> void:
	_ignore_mouse(self) # clicks must reach the player (throwing), never the HUD
	boss_box.hide()
	complete_panel.hide()
	message_label.modulate.a = 0.0
	combo_label.hide()


func set_health(current: int, maximum: int) -> void:
	health_bar.max_value = maximum
	health_bar.value = current


func set_level(index: int, count: int, title: String) -> void:
	level_label.text = "Nivo %d/%d: %s" % [index, count, title]


func set_queue_text(text: String) -> void:
	queue_label.text = text


func set_item_hint(item_name: String) -> void:
	item_label.text = "Gađaju te: " + item_name if item_name != "" else ""


func show_boss_bar(show_it: bool) -> void:
	boss_box.visible = show_it


func set_boss_health(current: int, maximum: int) -> void:
	boss_bar.max_value = maximum
	boss_bar.value = current


func show_intro(text: String) -> void:
	if text != "":
		flash_message(text, 2.0)


func flash_message(text: String, duration: float = 2.5) -> void:
	message_label.text = text
	if _message_tween:
		_message_tween.kill()
	var t := create_tween()
	_message_tween = t
	t.tween_property(message_label, "modulate:a", 1.0, 0.2)
	t.tween_interval(duration)
	t.tween_property(message_label, "modulate:a", 0.0, 0.5)


func set_combo(count: int) -> void:
	combo_label.visible = count >= 2
	var mult := clampi(1 + count / 5, 1, 5)
	combo_label.text = "KOMBO x%d" % count + ("\nPARE x%d" % mult if mult > 1 else "")
	if count >= 2:
		combo_label.pivot_offset = Vector2(combo_label.size.x, 0.0) # grow to the left, stay on screen
		combo_label.scale = Vector2.ONE * 1.5
		create_tween().tween_property(combo_label, "scale", Vector2.ONE, 0.18)


func set_money(amount: int) -> void:
	money_label.text = "Pare: %d" % amount


func set_status(text: String) -> void:
	status_label.text = text


func show_level_complete(title: String, was_last: bool, unlock_text: String = "") -> void:
	complete_title.text = title
	complete_unlock.text = unlock_text
	complete_unlock.visible = unlock_text != ""
	complete_hint.text = "SPACE: kraj igre" if was_last else "SPACE: u prodavnicu"
	complete_panel.show()


func _ignore_mouse(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(child)
