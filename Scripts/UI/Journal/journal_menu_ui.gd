class_name JournalMenuUI
extends Control

@export var open_action: StringName = &"open_journal"
@export var mouse_mode_in_game: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
@export var mouse_mode_in_menu: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

@onready var title_label: Label = $Panel/MarginContainer/MainLayout/Header/TitleLabel as Label
@onready var money_label: Label = $Panel/MarginContainer/MainLayout/Header/MoneyLabel as Label
@onready var time_label: Label = $Panel/MarginContainer/MainLayout/Header/TimeLabel as Label
@onready var status_button: Button = $Panel/MarginContainer/MainLayout/TabButtons/StatusButton as Button
@onready var inventory_button: Button = $Panel/MarginContainer/MainLayout/TabButtons/InventoryButton as Button
@onready var quests_button: Button = $Panel/MarginContainer/MainLayout/TabButtons/QuestsButton as Button
@onready var collection_button: Button = $Panel/MarginContainer/MainLayout/TabButtons/CollectionButton as Button
@onready var status_page: VBoxContainer = $Panel/MarginContainer/MainLayout/ScrollContainer/ContentRoot/StatusPage as VBoxContainer
@onready var inventory_page: VBoxContainer = $Panel/MarginContainer/MainLayout/ScrollContainer/ContentRoot/InventoryPage as VBoxContainer
@onready var quests_page: VBoxContainer = $Panel/MarginContainer/MainLayout/ScrollContainer/ContentRoot/QuestsPage as VBoxContainer
@onready var collection_page: VBoxContainer = $Panel/MarginContainer/MainLayout/ScrollContainer/ContentRoot/CollectionPage as VBoxContainer

var current_tab_id: StringName = &"status"
var _paused_by_journal: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	status_button.pressed.connect(func() -> void: show_tab(&"status"))
	inventory_button.pressed.connect(func() -> void: show_tab(&"inventory"))
	quests_button.pressed.connect(func() -> void: show_tab(&"quests"))
	collection_button.pressed.connect(func() -> void: show_tab(&"collection"))

	var inventory: PlayerInventoryService = _get_player_inventory()
	if inventory != null:
		if inventory.money_changed.is_connected(_on_inventory_data_changed) == false:
			inventory.money_changed.connect(_on_inventory_data_changed)
		if inventory.inventory_changed.is_connected(_on_inventory_data_changed) == false:
			inventory.inventory_changed.connect(_on_inventory_data_changed)

	var collection: PlayerCollectionService = _get_player_collection()
	if collection != null and collection.collection_changed.is_connected(_on_collection_data_changed) == false:
		collection.collection_changed.connect(_on_collection_data_changed)

	show_tab(current_tab_id)


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close_menu()
		return

	if event.is_action_pressed(open_action):
		get_viewport().set_input_as_handled()
		toggle_menu()


func open_menu() -> void:
	if visible or _can_open_menu() == false:
		return

	_paused_by_journal = get_tree().paused == false
	get_tree().paused = true
	visible = true
	Input.mouse_mode = mouse_mode_in_menu
	refresh_all()
	show_tab(current_tab_id)
	status_button.grab_focus()


func close_menu() -> void:
	if visible == false:
		return

	visible = false
	if _paused_by_journal:
		get_tree().paused = false
	_paused_by_journal = false
	Input.mouse_mode = mouse_mode_in_game


func toggle_menu() -> void:
	if visible:
		close_menu()
	else:
		open_menu()


func show_tab(tab_id: StringName) -> void:
	current_tab_id = tab_id
	status_page.visible = tab_id == &"status"
	inventory_page.visible = tab_id == &"inventory"
	quests_page.visible = tab_id == &"quests"
	collection_page.visible = tab_id == &"collection"

	status_button.button_pressed = tab_id == &"status"
	inventory_button.button_pressed = tab_id == &"inventory"
	quests_button.button_pressed = tab_id == &"quests"
	collection_button.button_pressed = tab_id == &"collection"


func refresh_all() -> void:
	refresh_status_page()
	refresh_inventory_page()
	refresh_quests_page()
	refresh_collection_page()


func refresh_status_page() -> void:
	var inventory: PlayerInventoryService = _get_player_inventory()
	var money: int = inventory.get_money() if inventory != null else 0

	money_label.text = "Money: %s" % money
	time_label.text = "Time: %s" % _get_time_block_label()

	_clear_children(status_page)
	_add_text_row(status_page, "Money: %s" % money)
	_add_text_row(status_page, "Time: %s" % _get_time_block_label())
	_add_text_row(status_page, "Day: 1")


func refresh_inventory_page() -> void:
	_clear_children(inventory_page)

	var inventory: PlayerInventoryService = _get_player_inventory()
	if inventory == null:
		_add_text_row(inventory_page, "No inventory manager found.")
		return

	var items: Dictionary = inventory.get_all_items()
	if items.is_empty():
		_add_text_row(inventory_page, "No inventory items yet.")
		return

	var item_ids: Array[StringName] = []
	for item_id_variant: Variant in items:
		item_ids.append(StringName(String(item_id_variant)))
	item_ids.sort()

	for item_id: StringName in item_ids:
		_add_text_row(inventory_page, "%s x%s" % [String(item_id), str(int(items[item_id]))])


func refresh_quests_page() -> void:
	_clear_children(quests_page)

	var quest_manager: QuestManagerService = get_tree().root.get_node_or_null("QuestManager") as QuestManagerService
	if quest_manager == null:
		_add_text_row(quests_page, "No quest manager found.")
		return

	var has_rows: bool = false
	has_rows = _add_quest_group(quests_page, "Active Quests", quest_manager, quest_manager.active_quests) or has_rows
	has_rows = _add_quest_group(quests_page, "Completed Quests", quest_manager, quest_manager.completed_quests) or has_rows

	if has_rows == false:
		_add_text_row(quests_page, "No quests tracked yet.")


func refresh_collection_page() -> void:
	_clear_children(collection_page)

	var collection: PlayerCollectionService = _get_player_collection()
	if collection == null:
		_add_text_row(collection_page, "No collection manager found.")
		return

	var collectible_ids: Array[StringName] = collection.get_unlocked_collectibles()
	if collectible_ids.is_empty():
		_add_text_row(collection_page, "No collectibles unlocked yet.")
		return

	for collectible_id: StringName in collectible_ids:
		_add_text_row(collection_page, String(collectible_id))


func _add_quest_group(
	container: VBoxContainer,
	heading: String,
	quest_manager: QuestManagerService,
	source: Dictionary[StringName, QuestState]
) -> bool:
	if source.is_empty():
		return false

	_add_heading_row(container, heading)
	var quest_ids: Array[StringName] = []
	for quest_id_variant: Variant in source:
		quest_ids.append(StringName(String(quest_id_variant)))
	quest_ids.sort()

	for quest_id: StringName in quest_ids:
		var state: QuestState = source.get(quest_id) as QuestState
		if state == null:
			continue

		var definition: QuestDefinition = null
		if quest_manager.quest_registry != null:
			definition = quest_manager.quest_registry.get_quest(quest_id)

		_add_quest_row(container, quest_id, definition, state)

	return true


func _add_quest_row(
	container: VBoxContainer,
	quest_id: StringName,
	definition: QuestDefinition,
	state: QuestState
) -> void:
	var quest_name: String = String(quest_id)
	if definition != null and definition.display_name != "":
		quest_name = definition.display_name

	_add_text_row(container, quest_name)

	if definition != null and definition.description != "":
		_add_text_row(container, "  %s" % definition.description)

	if definition == null:
		return

	for objective: QuestObjectiveDefinition in definition.objectives:
		if objective == null or objective.objective_id == &"":
			continue

		var objective_state: QuestObjectiveState = state.objective_states.get(
			objective.objective_id
		) as QuestObjectiveState
		var marker: String = "[ ]"
		var progress: String = ""
		if objective_state != null:
			marker = "[x]" if objective_state.completed else "[ ]"
			progress = " (%s/%s)" % [
				str(objective_state.current_amount),
				str(objective_state.required_amount),
			]

		_add_text_row(container, "  %s %s%s" % [marker, objective.display_text, progress])


func _clear_children(container: VBoxContainer) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _add_heading_row(container: VBoxContainer, text: String) -> void:
	var label: Label = _create_label(text)
	label.add_theme_font_size_override("font_size", 18)
	container.add_child(label)


func _add_text_row(container: VBoxContainer, text: String) -> void:
	container.add_child(_create_label(text))


func _create_label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _get_time_block_label() -> String:
	var world_state: WorldState = get_tree().root.get_node_or_null("World_State") as WorldState
	if world_state == null:
		return "Day"

	var raw_label: String = String(world_state.get_time_block_name())
	if raw_label == "":
		return "Day"

	return raw_label.capitalize()


func _can_open_menu() -> bool:
	var pause_menu: Control = get_node_or_null("../PauseMenuUI") as Control
	if pause_menu != null and pause_menu.visible:
		return false

	var player: Player = get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return true

	if player.in_talk or player.in_fight or player.can_move == false:
		return false

	return true


func _get_player_inventory() -> PlayerInventoryService:
	return get_tree().root.get_node_or_null("PlayerInventory") as PlayerInventoryService


func _get_player_collection() -> PlayerCollectionService:
	return get_tree().root.get_node_or_null("PlayerCollection") as PlayerCollectionService


func _on_inventory_data_changed(_value: Variant = null) -> void:
	if visible:
		refresh_status_page()
		refresh_inventory_page()


func _on_collection_data_changed() -> void:
	if visible:
		refresh_collection_page()
