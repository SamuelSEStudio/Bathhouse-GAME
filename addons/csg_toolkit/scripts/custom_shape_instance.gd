@tool
class_name CsgCustomShapeInstance
extends Node3D

var _material: Material

@export var material: Material:
	get:
		return _material
	set(value):
		_material = value
		_apply_material()


func _ready() -> void:
	_apply_material()


func _apply_material() -> void:
	if not is_inside_tree():
		return

	var stack: Array[Node] = [self]
	while stack.is_empty() == false:
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			(current as MeshInstance3D).material_override = _material

		for child in current.get_children():
			stack.append(child)
