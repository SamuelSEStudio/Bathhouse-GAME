@tool
extends Resource
class_name AttackAsset

const HitboxSettings = preload("res://Scripts/Game-Wide/Combat/AttackHitboxSettings.gd")
const HitDefinition = preload("res://Scripts/Game-Wide/Combat/AttackHitDefinition.gd")

@export var move: StringName = &""              # e.g., &"Jab"
@export var data: AttackData                    # gameplay (damage, hitstun, etc.)

@export_group("Named Hits")
## Optional strike definitions selected by activate_hit(hit_id, duration).
## Regular activate(duration) always uses the main Data, even after a named hit.
@export var hits: Array[HitDefinition] = []

@export_group("Counter-Hit Vulnerability")
## Can the fighter performing THIS move be counter-hit? Off preserves old behaviour.
## This does not grant a counter bonus to this move's outgoing hits.
@export var can_be_counter_hit: bool = false
## Off: vulnerable for the whole time this move is selected, including recovery.
## On: vulnerable only inside Counter Open/Close in the original animation timeline.
@export var use_counter_window: bool = false
## Inclusive start in original clip seconds, not elapsed time after playback trimming.
## Reading the live clip position automatically respects playback start and speed.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var counter_open: float = 0.0
## Exclusive end in original clip seconds. Must be greater than Counter Open.
## This window is independent of combo/cancel and hitbox activation windows.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var counter_close: float = 0.3

@export_group("Multiple Hitboxes")
## Optional. When populated, these entries REPLACE the single-hitbox settings below.
## Entries share the main Data unless an activation selects a Named Hit override.
@export var hitboxes: Array[HitboxSettings] = []

@export_group("Single Hitbox")
## Used only when Hitboxes is empty. Additional bone names are rig fallbacks.
# attach + geometry (scale-proof; HitBox converts to local)
@export var bone_names: PackedStringArray = []  # e.g., ["mixamorig_LeftHand"]
@export var node_name: StringName = &"HitBox"   # e.g., "HitBox_L"
@export var target_world_size: Vector3 = Vector3(0.1, 0.1, 0.1)
@export var target_world_offset: Vector3 = Vector3(0.0, 0.1, 0.0)
@export var show_debug_mesh: bool = false

func get_hitbox_settings() -> Array[HitboxSettings]:
	if not hitboxes.is_empty():
		return hitboxes
	# Preserve saved single-hitbox assets without migrating their resources.
	var single := HitboxSettings.new()
	single.bone_names = bone_names
	single.node_name = node_name
	single.target_world_size = target_world_size
	single.target_world_offset = target_world_offset
	single.show_debug_mesh = show_debug_mesh
	return [single]

func validate_hits() -> bool:
	var seen: Dictionary = {}
	for hit in hits:
		if hit == null or String(hit.hit_id).strip_edges().is_empty() or seen.has(hit.hit_id):
			push_warning("Attack '%s': Named Hits need non-empty, unique Hit IDs and no empty entries." % move)
			return false
		seen[hit.hit_id] = true
	return true

func find_hit(hit_id: StringName) -> HitDefinition:
	for hit in hits:
		if hit != null and hit.hit_id == hit_id:
			return hit
	return null
