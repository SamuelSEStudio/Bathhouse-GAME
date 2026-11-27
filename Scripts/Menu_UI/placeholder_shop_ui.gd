class_name PlaceholderShopUI
extends CanvasLayer

signal close_requested

const SHOP_ITEM_ROW_SCENE: PackedScene = preload(
	"res://Scenes/Menus_UI/shop_item_row.tscn"
)

@onready var title_label: Label = $"Container/Panel/MargnContainer/VboxContainer/Title Label"
@onready var shop_id_label: Label = $"Container/Panel/MargnContainer/VboxContainer/Shop Id Label"
@onready var item_list_container: VBoxContainer = $Container/Panel/MargnContainer/VboxContainer/ItemListContainer
@onready var buy_button: Button = $Container/Panel/MargnContainer/VboxContainer/BuyButton
@onready var sell_button: Button = $Container/Panel/MargnContainer/VboxContainer/SellButton
@onready var exit_button: Button = $Container/Panel/MargnContainer/VboxContainer/ExitButton

var current_service_definition: ServiceDefinition = null
var current_shop_definition: ShopDefinition = null
var current_shop_id: StringName = &""
var selected_entry: ShopStockEntry = null
var status_message: String = ""


func _ready() -> void:
	buy_button.pressed.connect(_on_buy_pressed)
	sell_button.pressed.connect(_on_sell_pressed)
	exit_button.pressed.connect(_on_leave_pressed)
	sell_button.disabled = true
	sell_button.text = "Sell (later)"

	_refresh_ui()
	exit_button.grab_focus()


func setup(shop_id: StringName) -> void:
	current_shop_id = shop_id

	if is_node_ready():
		_refresh_ui()


func setup_service(service_definition: ServiceDefinition) -> void:
	current_service_definition = service_definition

	if current_service_definition != null:
		current_shop_id = current_service_definition.service_id
		current_shop_definition = current_service_definition.shop_definition

	if is_node_ready():
		_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close_requested.emit()
		get_viewport().set_input_as_handled()


func _refresh_ui() -> void:
	_refresh_labels()
	_rebuild_item_rows()
	_refresh_buy_button()


func _refresh_labels() -> void:
	if current_service_definition != null and current_service_definition.display_name != "":
		title_label.text = current_service_definition.display_name
	else:
		title_label.text = "SHOP"

	if status_message != "":
		shop_id_label.text = status_message
		return

	if current_shop_definition != null:
		if current_shop_definition.description != "":
			shop_id_label.text = current_shop_definition.description
		else:
			shop_id_label.text = "Shop ID: %s" % String(current_shop_definition.shop_id)
	elif current_shop_id != &"":
		shop_id_label.text = "Shop ID: %s" % String(current_shop_id)
	else:
		shop_id_label.text = "Placeholder service"


func _rebuild_item_rows() -> void:
	for child: Node in item_list_container.get_children():
		child.queue_free()

	selected_entry = null

	if current_shop_definition == null:
		return

	var available_stock: Array[ShopStockEntry] = current_shop_definition.get_available_stock()

	for entry: ShopStockEntry in available_stock:
		var row_instance: Node = SHOP_ITEM_ROW_SCENE.instantiate()
		var row: ShopItemRow = row_instance as ShopItemRow

		if row == null:
			push_warning("Shop item row scene root must use ShopItemRow.")
			row_instance.queue_free()
			continue

		item_list_container.add_child(row)
		row.setup(entry)
		row.item_selected.connect(_on_item_row_selected)

	if item_list_container.get_child_count() > 0:
		var first_row: ShopItemRow = item_list_container.get_child(0) as ShopItemRow
		if first_row != null:
			first_row.grab_row_focus()

func _refresh_buy_button() -> void:
	if selected_entry == null:
		buy_button.text = "Buy"
		buy_button.disabled = true
		return

	buy_button.disabled = selected_entry.is_in_stock() == false
	buy_button.text = "Buy %s" % selected_entry.get_display_name()


func _on_item_row_selected(entry: ShopStockEntry) -> void:
	selected_entry = entry
	status_message = ""
	_refresh_labels()
	_refresh_buy_button()

	print("Selected shop item: %s" % selected_entry.get_display_name())


func _on_buy_pressed() -> void:
	if selected_entry == null:
		_show_status("Choose an item first.")
		return

	if selected_entry.item == null or selected_entry.item.item_id == &"":
		_show_status("That item cannot be bought yet.")
		return

	if selected_entry.is_in_stock() == false:
		_show_status("%s is out of stock." % selected_entry.get_display_name())
		return

	var player_inventory: PlayerInventoryService = _get_player_inventory()
	if player_inventory == null:
		_show_status("Player inventory is unavailable.")
		return

	var price: int = selected_entry.get_price()
	if player_inventory.get_money() < price:
		_show_status("Not enough money.")
		return

	if player_inventory.spend_money(price) == false:
		_show_status("Not enough money.")
		return

	player_inventory.add_item(selected_entry.item.item_id, 1)
	if selected_entry.has_limited_stock():
		selected_entry.stock_amount = maxi(selected_entry.stock_amount - 1, 0)

	_notify_quest_buy_item(selected_entry)
	_notify_quest_spend_money(price)
	_show_status("Bought %s." % selected_entry.get_display_name())
	_refresh_ui()


func _on_sell_pressed() -> void:
	print("PLACEHOLDER SELL selected for shop: %s" % String(current_shop_id))


func _on_leave_pressed() -> void:
	close_requested.emit()


func _notify_quest_buy_item(entry: ShopStockEntry) -> void:
	if entry == null or entry.item == null or entry.item.item_id == &"":
		return

	var quest_manager: Node = get_tree().root.get_node_or_null("QuestManager")
	if quest_manager != null and quest_manager.has_method("notify_event"):
		print("SHOP QUEST EVENT: BUY_ITEM %s" % String(entry.item.item_id))
		quest_manager.call(
			"notify_event",
			QuestEnums.ObjectiveType.BUY_ITEM,
			entry.item.item_id,
			1
		)


func _notify_quest_spend_money(amount: int) -> void:
	if amount <= 0:
		return

	var quest_manager: Node = get_tree().root.get_node_or_null("QuestManager")
	if quest_manager != null and quest_manager.has_method("notify_event"):
		print("SHOP QUEST EVENT: SPEND_MONEY %s" % str(amount))
		quest_manager.call(
			"notify_event",
			QuestEnums.ObjectiveType.SPEND_MONEY,
			&"money",
			amount
		)


func _show_status(message: String) -> void:
	status_message = message
	_refresh_labels()


func _get_player_inventory() -> PlayerInventoryService:
	return get_tree().root.get_node_or_null("PlayerInventory") as PlayerInventoryService
