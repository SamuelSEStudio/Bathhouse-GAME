class_name InteractableObject
extends Area3D

signal interacted(player: Player)

@export_group("Interaction")
@export var interact_name: String = ""
@export var is_interactable: bool = true
@export var requires_inspect_mode: bool = false


func can_interact(player: Player) -> bool:
	if player == null:
		return false

	if is_interactable == false:
		return false

	if requires_inspect_mode and player.first_person == false:
		return false

	return true


func interact(player: Player) -> void:
	if can_interact(player) == false:
		return

	if _perform_interaction(player):
		interacted.emit(player)


func _perform_interaction(_player: Player) -> bool:
	return true
