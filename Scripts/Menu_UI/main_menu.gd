extends Control
## Edit labels, layout, background and Theme on the scene's Control nodes.
## Add or reorder MenuMap resources below to change the available maps.

const MapEntry = preload("res://Scripts/Menu_UI/menu_map.gd")

@export var village_maps: Array[MapEntry] = []
@export var fight_maps: Array[MapEntry] = []
@export var village_heading: String = "Village"
@export var fight_heading: String = "Fight"
@export var empty_list_text: String = "No maps available yet."
@export var load_error_text: String = "Could not load this map. Check its scene path."
@export var back_action: StringName = &"ui_cancel"

@onready var home: VBoxContainer = %Home
@onready var map_selection: VBoxContainer = %MapSelection
@onready var map_list: VBoxContainer = %MapList
@onready var map_button_template: Button = %MapButtonTemplate
@onready var status_label: Label = %StatusLabel
@onready var village_button: Button = %VillageButton
@onready var fight_button: Button = %FightButton

var _category_button: Button
var _loading: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	Engine.time_scale = 1.0
	GameManager.mode = GameManager.Mode.EXPLORATION
	GameManager.end_npc_dialogue()
	if Dialogic.current_timeline != null:
		Dialogic.end_timeline(true)
	TrainingFlow.return_scene_path = ""
	TrainingFlow.return_player_xform = Transform3D.IDENTITY
	TrainingFlow.current_entrance_id = &""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	village_button.pressed.connect(_show_maps.bind(village_maps, village_heading, village_button))
	fight_button.pressed.connect(_show_maps.bind(fight_maps, fight_heading, fight_button))
	%BackButton.pressed.connect(_show_home)
	%ExitButton.pressed.connect(_exit_game)
	_show_home()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(back_action) and map_selection.visible and not _loading:
		get_viewport().set_input_as_handled()
		_show_home()


func _show_home() -> void:
	map_selection.hide()
	home.show()
	status_label.text = ""
	if _category_button != null:
		_category_button.grab_focus()
	else:
		village_button.grab_focus()


func _show_maps(maps: Array[MapEntry], heading: String, source: Button) -> void:
	_category_button = source
	home.hide()
	map_selection.show()
	%MapHeading.text = heading
	status_label.text = ""
	for child: Node in map_list.get_children():
		map_list.remove_child(child)
		child.queue_free()
	var first_button: Button = null
	for entry: MapEntry in maps:
		if entry == null:
			continue
		var button: Button = map_button_template.duplicate() as Button
		button.text = entry.display_name
		button.pressed.connect(_load_map.bind(entry.scene_path))
		map_list.add_child(button)
		button.show()
		if first_button == null:
			first_button = button
	if first_button != null:
		first_button.grab_focus()
	else:
		status_label.text = empty_list_text
		%BackButton.grab_focus()


func _load_map(scene_path: String) -> void:
	if _loading:
		return
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path, "PackedScene"):
		status_label.text = load_error_text
		return
	_loading = true
	# Direct Fight launches can use the arena's existing return-from-training flow.
	TrainingFlow.return_scene_path = scene_file_path
	var error: Error = get_tree().change_scene_to_file(scene_path)
	if error != OK:
		TrainingFlow.return_scene_path = ""
		_loading = false
		status_label.text = load_error_text
		push_warning("Main menu could not load %s (error %s)." % [scene_path, error])


func _exit_game() -> void:
	get_tree().quit()
