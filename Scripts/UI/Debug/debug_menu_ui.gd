class_name RuntimeDebugMenuUI
extends Control

const STORY_EVENT_DIRECTORY: String = "res://Resources/StoryEvents"
const EMERGENCY_TIMELINE: StringName = &"StoreEmergencyStart"
const CombatOverlapDebug = preload("combat_overlap_debug.gd")
const CombatDamageDebug = preload("combat_damage_debug.gd")
const CombatHealthDebug = preload("combat_health_debug.gd")

@export var open_action: StringName = &"debug_menu"
@export var player_group: StringName = &"player"
@export var teleport_marker_group: StringName = &"debug_teleport_marker"
@export var mouse_mode_in_game: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
@export var mouse_mode_in_menu: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

var _paused_by_debug_menu: bool = false
var _combat_overlap_debug: Node = null
var _combat_damage_debug: Node = null
var _combat_health_debug: Node = null

var _quest_option: OptionButton = null
var _quest_event_type_option: OptionButton = null
var _quest_target_line: LineEdit = null
var _quest_amount_spin: SpinBox = null

var _time_block_option: OptionButton = null
var _print_schedule_check: CheckBox = null

var _story_event_option: OptionButton = null
var _story_events_by_id: Dictionary[StringName, StoryEventDefinition] = {}

var _teleport_option: OptionButton = null
var _close_after_teleport_check: CheckBox = null

var _money_amount_spin: SpinBox = null
var _item_id_line: LineEdit = null
var _item_amount_spin: SpinBox = null

var _flag_line: LineEdit = null
var _flag_enabled_check: CheckBox = null

var _status_label: RichTextLabel = null
var _log_label: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_combat_overlap_debug = CombatOverlapDebug.new()
	add_child(_combat_overlap_debug)
	_combat_damage_debug = CombatDamageDebug.new()
	add_child(_combat_damage_debug)
	_combat_health_debug = CombatHealthDebug.new()
	add_child(_combat_health_debug)
	_build_ui()
	_refresh_all_options()
	_refresh_status()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(open_action):
		get_viewport().set_input_as_handled()
		toggle_menu()
		return

	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_menu()


func open_menu() -> void:
	if visible:
		return

	_paused_by_debug_menu = get_tree().paused == false
	get_tree().paused = true
	visible = true
	Input.mouse_mode = mouse_mode_in_menu
	_refresh_all_options()
	_refresh_status()

	if _quest_option != null:
		_quest_option.grab_focus()


func close_menu() -> void:
	if visible == false:
		return

	visible = false
	if _paused_by_debug_menu:
		get_tree().paused = false
	_paused_by_debug_menu = false
	Input.mouse_mode = mouse_mode_in_game


func toggle_menu() -> void:
	if visible:
		close_menu()
	else:
		open_menu()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var background: ColorRect = ColorRect.new()
	background.color = Color(0.0, 0.0, 0.0, 0.45)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -420.0
	panel.offset_top = -300.0
	panel.offset_right = 420.0
	panel.offset_bottom = 300.0
	add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var main_layout: VBoxContainer = VBoxContainer.new()
	main_layout.add_theme_constant_override("separation", 10)
	margin.add_child(main_layout)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	main_layout.add_child(header)

	var title: Label = Label.new()
	title.text = "Runtime Debug"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_button: Button = Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close_menu)
	header.add_child(close_button)

	var tabs: TabContainer = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_layout.add_child(tabs)

	tabs.add_child(_build_quests_tab())
	tabs.add_child(_build_combat_tab())
	tabs.add_child(_build_time_tab())
	tabs.add_child(_build_story_events_tab())
	tabs.add_child(_build_teleport_tab())
	tabs.add_child(_build_inventory_tab())
	tabs.add_child(_build_flags_tab())
	tabs.add_child(_build_status_tab())

	_log_label = Label.new()
	_log_label.text = "Ready."
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_layout.add_child(_log_label)


func _build_combat_tab() -> Control:
	var root: VBoxContainer = _create_tab_root("Combat")
	var show_boxes: CheckBox = CheckBox.new()
	show_boxes.text = "Show hitboxes, hurtboxes and overlap flashes"
	show_boxes.button_pressed = _combat_overlap_debug.enabled
	show_boxes.toggled.connect(_combat_overlap_debug.set_enabled)
	root.add_child(show_boxes)
	var show_combos := CheckBox.new()
	show_combos.text = "Show combo timing windows (purple)"
	show_combos.button_pressed = _combat_overlap_debug.combo_windows_enabled
	show_combos.toggled.connect(_combat_overlap_debug.set_combo_windows_enabled)
	root.add_child(show_combos)
	var show_damage := CheckBox.new()
	show_damage.text = "Show damage values"
	show_damage.button_pressed = _combat_damage_debug.enabled
	show_damage.toggled.connect(_combat_damage_debug.set_enabled)
	root.add_child(show_damage)
	root.add_child(_create_label("Damage numbers appear above the character hit, after block reduction. Works without hitbox visuals."))
	var show_health := CheckBox.new()
	show_health.text = "Show enemy health"
	show_health.button_pressed = _combat_health_debug.enabled
	show_health.toggled.connect(_combat_health_debug.set_enabled)
	root.add_child(show_health)
	root.add_child(_create_label("Current/max health stays above each enemy's head and updates when they take damage."))
	root.add_child(_create_label("Amber = active hitbox. Blue = hurtbox."))
	root.add_child(_create_label("Opponent overlap: hitbox flashes RED, hurtbox flashes GREEN."))
	root.add_child(_create_label("PURPLE = a valid follow-up input can be accepted now. Single attacks use their Follow Up window and optional hit confirmation. String combos include their existing input buffer, so they can stay purple outside Cancel Open/Close. Purple takes priority over red. Works without the overlap checkbox."))
	root.add_child(_create_label("Flashes linger for 0.2 seconds so brief contacts are visible. They show overlap, not confirmed damage. Own-body and teammate overlaps are ignored."))
	root.add_child(_create_label("Close this menu to resume the fight. The checkbox stays set when changing scenes during this run."))
	return root


func _build_quests_tab() -> Control:
	var root: VBoxContainer = _create_tab_root("Quests")

	_quest_option = OptionButton.new()
	root.add_child(_create_label("Quest"))
	root.add_child(_quest_option)

	var quest_buttons: HBoxContainer = _create_button_row()
	quest_buttons.add_child(_create_button("Start Quest", _on_start_quest_pressed))
	quest_buttons.add_child(_create_button("Complete Quest", _on_complete_quest_pressed))
	quest_buttons.add_child(_create_button("Print Quest State", _on_print_quest_state_pressed))
	root.add_child(quest_buttons)

	root.add_child(_create_separator())
	root.add_child(_create_label("Notify Objective Event"))

	_quest_event_type_option = OptionButton.new()
	root.add_child(_quest_event_type_option)

	_quest_target_line = LineEdit.new()
	_quest_target_line.placeholder_text = "target_id, e.g. npc_store_owner"
	root.add_child(_quest_target_line)

	_quest_amount_spin = SpinBox.new()
	_quest_amount_spin.min_value = 1.0
	_quest_amount_spin.max_value = 999.0
	_quest_amount_spin.step = 1.0
	_quest_amount_spin.value = 1.0
	root.add_child(_quest_amount_spin)

	root.add_child(_create_button("Notify Event", _on_notify_quest_event_pressed))
	return root


func _build_time_tab() -> Control:
	var root: VBoxContainer = _create_tab_root("World Time")

	_time_block_option = OptionButton.new()
	_time_block_option.add_item("Morning", WorldState.TimeBlock.MORNING)
	_time_block_option.add_item("Day", WorldState.TimeBlock.DAY)
	_time_block_option.add_item("Evening", WorldState.TimeBlock.EVENING)
	_time_block_option.add_item("Night", WorldState.TimeBlock.NIGHT)
	root.add_child(_create_label("Time Block"))
	root.add_child(_time_block_option)
	root.add_child(_create_button("Set Time Block", _on_set_time_block_pressed))

	_print_schedule_check = CheckBox.new()
	_print_schedule_check.text = "Print Schedule Debug"
	_print_schedule_check.button_pressed = true
	root.add_child(_print_schedule_check)
	root.add_child(_create_button("Refresh NPC Schedules", _on_refresh_schedules_pressed))
	return root


func _build_story_events_tab() -> Control:
	var root: VBoxContainer = _create_tab_root("Story Events")

	_story_event_option = OptionButton.new()
	root.add_child(_create_label("Story Event"))
	root.add_child(_story_event_option)

	var event_buttons: HBoxContainer = _create_button_row()
	event_buttons.add_child(_create_button("Start Event", _on_start_story_event_pressed))
	event_buttons.add_child(_create_button("End Event", _on_end_story_event_pressed))
	event_buttons.add_child(_create_button("Toggle Event", _on_toggle_story_event_pressed))
	root.add_child(event_buttons)

	root.add_child(_create_button("Start Emergency Timeline", _on_start_emergency_timeline_pressed))
	return root


func _build_teleport_tab() -> Control:
	var root: VBoxContainer = _create_tab_root("Teleport")

	_teleport_option = OptionButton.new()
	root.add_child(_create_label("Destination"))
	root.add_child(_teleport_option)

	var teleport_buttons: HBoxContainer = _create_button_row()
	teleport_buttons.add_child(_create_button("Teleport Player", _on_teleport_player_pressed))
	teleport_buttons.add_child(_create_button("Refresh Markers", _refresh_teleport_options))
	root.add_child(teleport_buttons)

	_close_after_teleport_check = CheckBox.new()
	_close_after_teleport_check.text = "Close After Teleport"
	_close_after_teleport_check.button_pressed = true
	root.add_child(_close_after_teleport_check)
	return root


func _build_inventory_tab() -> Control:
	var root: VBoxContainer = _create_tab_root("Inventory")

	root.add_child(_create_label("Money"))
	_money_amount_spin = SpinBox.new()
	_money_amount_spin.min_value = 1.0
	_money_amount_spin.max_value = 999999.0
	_money_amount_spin.step = 1.0
	_money_amount_spin.value = 100.0
	root.add_child(_money_amount_spin)

	var money_buttons: HBoxContainer = _create_button_row()
	money_buttons.add_child(_create_button("Add Money", _on_add_money_pressed))
	money_buttons.add_child(_create_button("Spend Money", _on_spend_money_pressed))
	root.add_child(money_buttons)

	root.add_child(_create_separator())
	root.add_child(_create_label("Items"))

	_item_id_line = LineEdit.new()
	_item_id_line.placeholder_text = "item_id, e.g. item_canned_coffee"
	root.add_child(_item_id_line)

	_item_amount_spin = SpinBox.new()
	_item_amount_spin.min_value = 1.0
	_item_amount_spin.max_value = 999.0
	_item_amount_spin.step = 1.0
	_item_amount_spin.value = 1.0
	root.add_child(_item_amount_spin)

	var item_buttons: HBoxContainer = _create_button_row()
	item_buttons.add_child(_create_button("Add Item", _on_add_item_pressed))
	item_buttons.add_child(_create_button("Remove Item", _on_remove_item_pressed))
	root.add_child(item_buttons)
	return root


func _build_flags_tab() -> Control:
	var root: VBoxContainer = _create_tab_root("Flags")

	_flag_line = LineEdit.new()
	_flag_line.placeholder_text = "story_flag_id"
	root.add_child(_create_label("Story Flag"))
	root.add_child(_flag_line)

	_flag_enabled_check = CheckBox.new()
	_flag_enabled_check.text = "Enabled"
	_flag_enabled_check.button_pressed = true
	root.add_child(_flag_enabled_check)

	var flag_buttons: HBoxContainer = _create_button_row()
	flag_buttons.add_child(_create_button("Set Story Flag", _on_set_story_flag_pressed))
	flag_buttons.add_child(_create_button("Clear Story Flag", _on_clear_story_flag_pressed))
	root.add_child(flag_buttons)
	return root


func _build_status_tab() -> Control:
	var root: VBoxContainer = _create_tab_root("Status")

	_status_label = RichTextLabel.new()
	_status_label.fit_content = true
	_status_label.bbcode_enabled = false
	_status_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_status_label)
	root.add_child(_create_button("Refresh Status", _refresh_status))
	return root


func _refresh_all_options() -> void:
	_refresh_quest_options()
	_refresh_quest_event_type_options()
	_refresh_story_event_options()
	_refresh_teleport_options()
	_refresh_time_option_from_world()


func _refresh_quest_options() -> void:
	if _quest_option == null:
		return

	_quest_option.clear()
	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_manager == null or quest_manager.quest_registry == null:
		return

	for quest: QuestDefinition in quest_manager.quest_registry.quests:
		if quest == null or quest.quest_id == &"":
			continue

		var label: String = String(quest.quest_id)
		if quest.display_name != "":
			label = "%s (%s)" % [quest.display_name, String(quest.quest_id)]

		_quest_option.add_item(label)
		_quest_option.set_item_metadata(_quest_option.get_item_count() - 1, quest.quest_id)


func _refresh_quest_event_type_options() -> void:
	if _quest_event_type_option == null or _quest_event_type_option.get_item_count() > 0:
		return

	var names: Array = QuestEnums.ObjectiveType.keys()
	for name_variant: Variant in names:
		var event_name: String = String(name_variant)
		var event_value: int = int(QuestEnums.ObjectiveType[event_name])
		_quest_event_type_option.add_item(event_name.capitalize(), event_value)
		_quest_event_type_option.set_item_metadata(
			_quest_event_type_option.get_item_count() - 1,
			event_value
		)


func _refresh_story_event_options() -> void:
	if _story_event_option == null:
		return

	_story_events_by_id.clear()
	_story_event_option.clear()
	_collect_story_events_from_scene()
	_collect_story_events_from_directory(STORY_EVENT_DIRECTORY)

	var event_ids: Array[StringName] = []
	for event_id_variant: Variant in _story_events_by_id:
		event_ids.append(StringName(String(event_id_variant)))
	event_ids.sort()

	for event_id: StringName in event_ids:
		var event_definition: StoryEventDefinition = _story_events_by_id[event_id]
		if event_definition == null:
			continue

		var label: String = String(event_id)
		if event_definition.display_name != "":
			label = "%s (%s)" % [event_definition.display_name, String(event_id)]

		_story_event_option.add_item(label)
		_story_event_option.set_item_metadata(_story_event_option.get_item_count() - 1, event_id)


func _refresh_time_option_from_world() -> void:
	if _time_block_option == null:
		return

	var world_state: WorldState = _get_world_state()
	if world_state == null:
		return

	var current_time_block: int = world_state.get_current_time_block()
	for index: int in range(_time_block_option.get_item_count()):
		if _time_block_option.get_item_id(index) == current_time_block:
			_time_block_option.select(index)
			return


func _refresh_teleport_options() -> void:
	if _teleport_option == null:
		return

	_teleport_option.clear()
	var markers: Array[Node] = get_tree().get_nodes_in_group(teleport_marker_group)
	markers.sort_custom(Callable(self, "_sort_teleport_markers"))

	for marker_node: Node in markers:
		var marker: Node3D = marker_node as Node3D
		if marker == null:
			continue

		var label: String = _get_teleport_marker_label(marker)
		_teleport_option.add_item(label)
		_teleport_option.set_item_metadata(_teleport_option.get_item_count() - 1, marker.get_path())


func _on_start_quest_pressed() -> void:
	var quest_id: StringName = _get_selected_quest_id()
	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_id == &"" or quest_manager == null:
		_log("No quest selected.")
		return

	if quest_manager.debug_start_quest_by_id(quest_id):
		_log("Debug started quest and prepared prerequisites: %s" % String(quest_id))
	else:
		_log("Could not debug start quest: %s" % String(quest_id))

	_refresh_status()


func _on_complete_quest_pressed() -> void:
	var quest_id: StringName = _get_selected_quest_id()
	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_id == &"" or quest_manager == null:
		_log("No quest selected.")
		return

	if quest_manager.debug_complete_quest_by_id(quest_id):
		_log("Debug completed quest: %s" % String(quest_id))
	else:
		_log("Could not debug complete quest: %s" % String(quest_id))

	_refresh_status()


func _on_print_quest_state_pressed() -> void:
	var quest_id: StringName = _get_selected_quest_id()
	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_id == &"" or quest_manager == null:
		_log("No quest selected.")
		return

	var status: String = "not tracked"
	if quest_manager.active_quests.has(quest_id):
		status = "active"
	elif quest_manager.completed_quests.has(quest_id):
		status = "completed"
	elif quest_manager.failed_quests.has(quest_id):
		status = "failed"

	print("DEBUG QUEST STATE: %s is %s" % [String(quest_id), status])
	_log("Printed quest state for %s." % String(quest_id))


func _on_notify_quest_event_pressed() -> void:
	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_manager == null:
		_log("QuestManager is missing.")
		return

	var target_id: StringName = StringName(_quest_target_line.text.strip_edges())
	if target_id == &"":
		_log("Enter a target ID before notifying an event.")
		return

	var objective_type: int = int(_quest_event_type_option.get_selected_metadata())
	var amount: int = maxi(roundi(_quest_amount_spin.value), 1)
	quest_manager.notify_event(objective_type, target_id, amount)
	_log(
		"Notified quest event %s -> %s x%s."
		% [_quest_event_type_option.get_item_text(_quest_event_type_option.get_selected()), String(target_id), str(amount)]
	)
	_refresh_status()


func _on_set_time_block_pressed() -> void:
	var world_state: WorldState = _get_world_state()
	if world_state == null:
		_log("World_State is missing.")
		return

	var time_block: int = _time_block_option.get_selected_id()
	world_state.set_time_block(time_block)
	_refresh_all_npc_schedules()
	_log("Set time block to %s." % _time_block_option.get_item_text(_time_block_option.get_selected()))
	_refresh_status()


func _on_refresh_schedules_pressed() -> void:
	var refreshed_count: int = _refresh_all_npc_schedules()
	_log("Refreshed %s NPC schedules." % str(refreshed_count))


func _on_start_story_event_pressed() -> void:
	var event_definition: StoryEventDefinition = _get_selected_story_event()
	if event_definition == null:
		_log("No story event selected.")
		return

	var changed: bool = StoryEventManager.start_event(event_definition)
	_log("Started story event %s: %s." % [String(event_definition.event_id), str(changed)])
	_refresh_status()


func _on_end_story_event_pressed() -> void:
	var event_definition: StoryEventDefinition = _get_selected_story_event()
	if event_definition == null:
		_log("No story event selected.")
		return

	var changed: bool = StoryEventManager.end_event(event_definition.event_id)
	_log("Ended story event %s: %s." % [String(event_definition.event_id), str(changed)])
	_refresh_status()


func _on_toggle_story_event_pressed() -> void:
	var event_definition: StoryEventDefinition = _get_selected_story_event()
	if event_definition == null:
		_log("No story event selected.")
		return

	var changed: bool = StoryEventManager.toggle_event(event_definition)
	_log("Toggled story event %s: %s." % [String(event_definition.event_id), str(changed)])
	_refresh_status()


func _on_start_emergency_timeline_pressed() -> void:
	Dialogic.start_timeline(String(EMERGENCY_TIMELINE))
	_log("Started timeline: %s." % String(EMERGENCY_TIMELINE))


func _on_teleport_player_pressed() -> void:
	var player: Player = get_tree().get_first_node_in_group(player_group) as Player
	if player == null:
		_log("No player found in group %s." % String(player_group))
		return

	var marker: Node3D = _get_selected_teleport_marker()
	if marker == null:
		_log("No teleport marker selected.")
		return

	player.global_transform = marker.global_transform
	player.velocity = Vector3.ZERO
	player.set_default_cam()
	_log("Teleported player to %s." % _get_teleport_marker_label(marker))
	_refresh_status()

	if _close_after_teleport_check != null and _close_after_teleport_check.button_pressed:
		close_menu()


func _on_add_money_pressed() -> void:
	var inventory: PlayerInventoryService = _get_player_inventory()
	if inventory == null:
		_log("PlayerInventory is missing.")
		return

	var amount: int = maxi(roundi(_money_amount_spin.value), 1)
	inventory.add_money(amount)
	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_manager != null:
		quest_manager.notify_event(QuestEnums.ObjectiveType.EARN_MONEY, &"money", amount)

	_log("Added %s money. Total: %s." % [str(amount), str(inventory.get_money())])
	_refresh_status()


func _on_spend_money_pressed() -> void:
	var inventory: PlayerInventoryService = _get_player_inventory()
	if inventory == null:
		_log("PlayerInventory is missing.")
		return

	var amount: int = maxi(roundi(_money_amount_spin.value), 1)
	if inventory.spend_money(amount) == false:
		_log("Could not spend %s money. Total: %s." % [str(amount), str(inventory.get_money())])
		return

	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_manager != null:
		quest_manager.notify_event(QuestEnums.ObjectiveType.SPEND_MONEY, &"money", amount)

	_log("Spent %s money. Total: %s." % [str(amount), str(inventory.get_money())])
	_refresh_status()


func _on_add_item_pressed() -> void:
	var inventory: PlayerInventoryService = _get_player_inventory()
	if inventory == null:
		_log("PlayerInventory is missing.")
		return

	var item_id: StringName = StringName(_item_id_line.text.strip_edges())
	if item_id == &"":
		_log("Enter an item ID before adding an item.")
		return

	var amount: int = maxi(roundi(_item_amount_spin.value), 1)
	inventory.add_item(item_id, amount)
	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_manager != null:
		quest_manager.notify_event(QuestEnums.ObjectiveType.COLLECT_ITEM, item_id, amount)

	_log("Added item %s x%s. Total: %s." % [String(item_id), str(amount), str(inventory.get_item_count(item_id))])
	_refresh_status()


func _on_remove_item_pressed() -> void:
	var inventory: PlayerInventoryService = _get_player_inventory()
	if inventory == null:
		_log("PlayerInventory is missing.")
		return

	var item_id: StringName = StringName(_item_id_line.text.strip_edges())
	if item_id == &"":
		_log("Enter an item ID before removing an item.")
		return

	var amount: int = maxi(roundi(_item_amount_spin.value), 1)
	if inventory.remove_item(item_id, amount) == false:
		_log("Could not remove item %s x%s. Total: %s." % [String(item_id), str(amount), str(inventory.get_item_count(item_id))])
		return

	var quest_manager: QuestManagerService = _get_quest_manager()
	if quest_manager != null:
		quest_manager.notify_event(QuestEnums.ObjectiveType.DELIVER_ITEM, item_id, amount)

	_log("Removed item %s x%s. Total: %s." % [String(item_id), str(amount), str(inventory.get_item_count(item_id))])
	_refresh_status()


func _on_set_story_flag_pressed() -> void:
	var flag_name: StringName = StringName(_flag_line.text.strip_edges())
	var world_state: WorldState = _get_world_state()
	if flag_name == &"" or world_state == null:
		_log("Enter a story flag and make sure World_State exists.")
		return

	world_state.set_story_flag(flag_name, _flag_enabled_check.button_pressed)
	_log("Set flag %s to %s." % [String(flag_name), str(_flag_enabled_check.button_pressed)])
	_refresh_status()


func _on_clear_story_flag_pressed() -> void:
	var flag_name: StringName = StringName(_flag_line.text.strip_edges())
	var world_state: WorldState = _get_world_state()
	if flag_name == &"" or world_state == null:
		_log("Enter a story flag and make sure World_State exists.")
		return

	world_state.clear_story_flag(flag_name)
	_log("Cleared flag %s." % String(flag_name))
	_refresh_status()


func _refresh_status() -> void:
	if _status_label == null:
		return

	var world_state: WorldState = _get_world_state()
	var quest_manager: QuestManagerService = _get_quest_manager()
	var inventory: PlayerInventoryService = _get_player_inventory()
	var current_scene: Node = get_tree().current_scene
	var time_label: String = "Unknown"
	if world_state != null:
		time_label = String(world_state.get_time_block_name()).capitalize()

	var active_quest_count: int = 0
	var completed_quest_count: int = 0
	if quest_manager != null:
		active_quest_count = quest_manager.active_quests.size()
		completed_quest_count = quest_manager.completed_quests.size()

	var money: int = 0
	var item_count: int = 0
	if inventory != null:
		money = inventory.get_money()
		item_count = inventory.get_all_items().size()

	var status_lines: PackedStringArray = [
		"Time Block: %s" % time_label,
		"Money: %s" % str(money),
		"Inventory Item Types: %s" % str(item_count),
		"Active Quests: %s" % str(active_quest_count),
		"Completed Quests: %s" % str(completed_quest_count),
		"Active Story Events: %s" % _get_active_story_event_count_label(),
		"Scene: %s" % (current_scene.scene_file_path if current_scene != null else "Unknown"),
	]
	_status_label.text = "\n".join(status_lines)


func _refresh_all_npc_schedules() -> int:
	var npcs: Array[Node] = get_tree().get_nodes_in_group("npcs")
	var refreshed_count: int = 0

	for npc_node: Node in npcs:
		var npc: NPCBase = npc_node as NPCBase
		if npc == null:
			continue

		npc.refresh_schedule()
		refreshed_count += 1

		if _print_schedule_check != null and _print_schedule_check.button_pressed:
			if npc.has_method("_debug_print_schedule"):
				npc.call("_debug_print_schedule")

	print("DEBUG MENU: refreshed %s NPC schedules." % str(refreshed_count))
	return refreshed_count


func _collect_story_events_from_scene() -> void:
	var current_scene: Node = get_tree().current_scene
	if current_scene == null:
		return

	_collect_story_events_from_node(current_scene)


func _collect_story_events_from_node(node: Node) -> void:
	if node is StoryEventDialogueBridge:
		var bridge: StoryEventDialogueBridge = node as StoryEventDialogueBridge
		for event_definition: StoryEventDefinition in bridge.event_definitions:
			_add_story_event_definition(event_definition)

	if node is StoryEventRuntimeDebug:
		var debug: StoryEventRuntimeDebug = node as StoryEventRuntimeDebug
		_add_story_event_definition(debug.festival_day_event)

	for child: Node in node.get_children():
		_collect_story_events_from_node(child)


func _collect_story_events_from_directory(directory_path: String) -> void:
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return

	directory.list_dir_begin()
	var file_name: String = directory.get_next()
	while file_name != "":
		if directory.current_is_dir() == false and file_name.get_extension() == "tres":
			var resource_path: String = directory_path.path_join(file_name)
			var event_definition: StoryEventDefinition = load(resource_path) as StoryEventDefinition
			_add_story_event_definition(event_definition)

		file_name = directory.get_next()
	directory.list_dir_end()


func _add_story_event_definition(event_definition: StoryEventDefinition) -> void:
	if event_definition == null or event_definition.event_id == &"":
		return

	_story_events_by_id[event_definition.event_id] = event_definition


func _get_selected_quest_id() -> StringName:
	if _quest_option == null or _quest_option.get_item_count() == 0:
		return &""

	return StringName(String(_quest_option.get_selected_metadata()))


func _get_selected_story_event() -> StoryEventDefinition:
	if _story_event_option == null or _story_event_option.get_item_count() == 0:
		return null

	var event_id: StringName = StringName(String(_story_event_option.get_selected_metadata()))
	return _story_events_by_id.get(event_id) as StoryEventDefinition


func _get_selected_teleport_marker() -> Node3D:
	if _teleport_option == null or _teleport_option.get_item_count() == 0:
		return null

	var marker_path: NodePath = _teleport_option.get_selected_metadata() as NodePath
	if marker_path.is_empty():
		return null

	return get_node_or_null(marker_path) as Node3D


func _get_teleport_marker_label(marker: Node3D) -> String:
	if marker.has_method("get_debug_teleport_label"):
		return String(marker.call("get_debug_teleport_label"))

	return marker.name.capitalize()


func _sort_teleport_markers(left: Node, right: Node) -> bool:
	var left_node: Node3D = left as Node3D
	var right_node: Node3D = right as Node3D
	if left_node == null or right_node == null:
		return left.name < right.name

	return _get_teleport_marker_label(left_node).naturalnocasecmp_to(_get_teleport_marker_label(right_node)) < 0


func _get_active_story_event_count_label() -> String:
	var story_manager: Node = get_tree().root.get_node_or_null("StoryEventManager")
	if story_manager == null:
		return "StoryEventManager missing"

	var active_events: Variant = story_manager.get("_active_events")
	if active_events is Dictionary:
		return str((active_events as Dictionary).size())

	return "Unknown"


func _create_tab_root(tab_name: String) -> VBoxContainer:
	var root: VBoxContainer = VBoxContainer.new()
	root.name = tab_name
	root.add_theme_constant_override("separation", 8)
	return root


func _create_button_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	return row


func _create_button(text: String, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(callback)
	return button


func _create_label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _create_separator() -> HSeparator:
	return HSeparator.new()


func _log(message: String) -> void:
	print("DEBUG MENU: %s" % message)
	if _log_label != null:
		_log_label.text = message


func _get_world_state() -> WorldState:
	return get_tree().root.get_node_or_null("World_State") as WorldState


func _get_quest_manager() -> QuestManagerService:
	return get_tree().root.get_node_or_null("QuestManager") as QuestManagerService


func _get_player_inventory() -> PlayerInventoryService:
	return get_tree().root.get_node_or_null("PlayerInventory") as PlayerInventoryService
