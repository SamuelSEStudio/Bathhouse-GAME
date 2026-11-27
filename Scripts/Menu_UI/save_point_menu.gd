class_name SavePointMenu
extends CanvasLayer

signal closed

@onready var prompt_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/PromptLabel
@onready var status_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/StatusLabel
@onready var save_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SaveButton
@onready var load_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/LoadButton
@onready var cancel_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CancelButton

var _save_point: SavePoint = null
var _closing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	save_button.pressed.connect(_on_save_pressed)
	load_button.pressed.connect(_on_load_pressed)
	cancel_button.pressed.connect(close)
	save_button.grab_focus()


func setup(save_point: SavePoint) -> void:
	_save_point = save_point
	load_button.disabled = SaveManager.has_save() == false
	status_label.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _on_save_pressed() -> void:
	_set_buttons_disabled(true)
	if SaveManager.save_at_point(_save_point):
		prompt_label.text = "Progress saved."
		status_label.text = "You will return to this save point."
		await get_tree().create_timer(0.65).timeout
		close()
	else:
		status_label.text = "Save failed. Check the debugger for details."
		_set_buttons_disabled(false)


func _on_load_pressed() -> void:
	_set_buttons_disabled(true)
	status_label.text = "Loading..."
	var loaded: bool = await SaveManager.load_game()
	if loaded:
		close()
	else:
		status_label.text = "Load failed. Check the debugger for details."
		_set_buttons_disabled(false)


func _set_buttons_disabled(disabled: bool) -> void:
	save_button.disabled = disabled
	load_button.disabled = disabled or SaveManager.has_save() == false
	cancel_button.disabled = disabled


func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	queue_free()
