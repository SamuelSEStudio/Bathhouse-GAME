@tool
extends Resource
class_name AttackHitboxSettings
## One hitbox selected by an AttackAsset. Animation method keys own activation.

## Normally one bone. Additional names are fallback rig names, not extra hitboxes.
@export var bone_names: PackedStringArray = []
@export var node_name: StringName = &"HitBox"
@export var target_world_size: Vector3 = Vector3(0.1, 0.1, 0.1)
@export var target_world_offset: Vector3 = Vector3(0.0, 0.1, 0.0)
@export var show_debug_mesh: bool = false
