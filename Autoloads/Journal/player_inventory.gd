class_name PlayerInventoryService
extends Node

signal money_changed(new_amount: int)
signal item_changed(item_id: StringName, new_amount: int)
signal inventory_changed()

var money: int = 0
var inventory_items: Dictionary[StringName, int] = {}


func add_money(amount: int) -> void:
	if amount <= 0:
		return

	money += amount
	money_changed.emit(money)
	inventory_changed.emit()


func spend_money(amount: int) -> bool:
	if amount <= 0:
		return true

	if money < amount:
		return false

	money -= amount
	money_changed.emit(money)
	inventory_changed.emit()
	return true


func get_money() -> int:
	return money


func add_item(item_id: StringName, amount: int = 1) -> void:
	if item_id == &"" or amount <= 0:
		return

	var new_amount: int = get_item_count(item_id) + amount
	inventory_items[item_id] = new_amount
	item_changed.emit(item_id, new_amount)
	inventory_changed.emit()


func remove_item(item_id: StringName, amount: int = 1) -> bool:
	if item_id == &"" or amount <= 0:
		return true

	var current_amount: int = get_item_count(item_id)
	if current_amount < amount:
		return false

	var new_amount: int = current_amount - amount
	if new_amount <= 0:
		inventory_items.erase(item_id)
	else:
		inventory_items[item_id] = new_amount

	item_changed.emit(item_id, new_amount)
	inventory_changed.emit()
	return true


func get_item_count(item_id: StringName) -> int:
	if item_id == &"" or inventory_items.has(item_id) == false:
		return 0

	return inventory_items[item_id]


func has_item(item_id: StringName, amount: int = 1) -> bool:
	if item_id == &"":
		return false

	return get_item_count(item_id) >= amount


func get_all_items() -> Dictionary:
	return inventory_items.duplicate()


func create_save_data() -> Dictionary:
	var saved_items: Dictionary = {}
	for item_id: StringName in inventory_items:
		saved_items[String(item_id)] = inventory_items[item_id]

	return {
		"money": money,
		"items": saved_items,
	}


func load_save_data(data: Dictionary) -> void:
	money = maxi(int(data.get("money", 0)), 0)
	inventory_items.clear()

	var saved_items: Variant = data.get("items", {})
	if saved_items is Dictionary:
		for item_id_variant: Variant in saved_items as Dictionary:
			var item_id: StringName = StringName(String(item_id_variant))
			var amount: int = int((saved_items as Dictionary)[item_id_variant])
			if item_id != &"" and amount > 0:
				inventory_items[item_id] = amount

	money_changed.emit(money)
	inventory_changed.emit()
	for item_id: StringName in inventory_items:
		item_changed.emit(item_id, inventory_items[item_id])
