class_name PlayerCollectionService
extends Node

signal collectible_unlocked(collectible_id: StringName)
signal collection_changed()

var unlocked_collectibles: Dictionary[StringName, bool] = {}


func unlock_collectible(collectible_id: StringName) -> void:
	if collectible_id == &"" or has_collectible(collectible_id):
		return

	unlocked_collectibles[collectible_id] = true
	collectible_unlocked.emit(collectible_id)
	collection_changed.emit()


func has_collectible(collectible_id: StringName) -> bool:
	if collectible_id == &"" or unlocked_collectibles.has(collectible_id) == false:
		return false

	return bool(unlocked_collectibles[collectible_id])


func get_unlocked_collectibles() -> Array[StringName]:
	var result: Array[StringName] = []
	for collectible_id: StringName in unlocked_collectibles:
		if bool(unlocked_collectibles[collectible_id]):
			result.append(collectible_id)

	result.sort()
	return result


func get_collection_percent(total_known_collectibles: int = 0) -> float:
	if total_known_collectibles <= 0:
		return 0.0

	return clampf(float(get_unlocked_collectibles().size()) / float(total_known_collectibles), 0.0, 1.0)


func create_save_data() -> Dictionary:
	var saved_collectibles: Array[String] = []
	for collectible_id: StringName in get_unlocked_collectibles():
		saved_collectibles.append(String(collectible_id))

	return {
		"unlocked_collectibles": saved_collectibles,
	}


func load_save_data(data: Dictionary) -> void:
	unlocked_collectibles.clear()

	var saved_collectibles: Variant = data.get("unlocked_collectibles", [])
	if saved_collectibles is Array:
		for collectible_id_variant: Variant in saved_collectibles as Array:
			var collectible_id: StringName = StringName(String(collectible_id_variant))
			if collectible_id != &"":
				unlocked_collectibles[collectible_id] = true

	collection_changed.emit()
	for collectible_id: StringName in get_unlocked_collectibles():
		collectible_unlocked.emit(collectible_id)
