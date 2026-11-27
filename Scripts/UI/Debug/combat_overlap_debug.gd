extends Node
## Visual-only observer of the existing combat areas. Never changes collision or damage.

const SETTING: StringName = &"combat_overlap_debug_enabled"
const COMBO_SETTING: StringName = &"combat_combo_windows_debug_enabled"
const FLASH_SECONDS: float = 0.20
const HIT_IDLE: Color = Color(1.0, 0.65, 0.08, 0.25)
const HURT_IDLE: Color = Color(0.1, 0.6, 1.0, 0.20)
const HIT_CONTACT: Color = Color(1.0, 0.04, 0.04, 0.65)
const HURT_CONTACT: Color = Color(0.05, 1.0, 0.15, 0.65)
const COMBO_WINDOW: Color = Color(0.7, 0.15, 1.0, 0.75)

var enabled: bool = false
var combo_windows_enabled: bool = false
var _boxes: Dictionary = {}


func _ready() -> void:
	# Freeze flashes with gameplay when the debug menu pauses the scene.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().node_added.connect(_on_node_added)
	combo_windows_enabled = bool(get_tree().get_meta(COMBO_SETTING, false))
	set_enabled(bool(get_tree().get_meta(SETTING, false)))


func set_enabled(value: bool) -> void:
	enabled = value
	get_tree().set_meta(SETTING, value)
	_update_enabled()


func set_combo_windows_enabled(value: bool) -> void:
	combo_windows_enabled = value
	get_tree().set_meta(COMBO_SETTING, value)
	_update_enabled()


func _update_enabled() -> void:
	var show_any := enabled or combo_windows_enabled
	set_process(show_any)
	set_physics_process(show_any)
	if show_any:
		# A menu can become ready before its sibling characters build their shapes.
		_refresh_boxes.call_deferred()
	else:
		_restore_boxes()


func _refresh_boxes() -> void:
	if enabled or combo_windows_enabled:
		_collect_boxes(get_tree().root)
		_process(0.0)


func _exit_tree() -> void:
	_restore_boxes()


func _collect_boxes(node: Node) -> void:
	_register_box(node)
	for child: Node in node.get_children():
		_collect_boxes(child)


func _on_node_added(node: Node) -> void:
	if (enabled or combo_windows_enabled) and (node is HitBox or node is HurtBox):
		# Let the area's ready/setup code finish first.
		_register_box.call_deferred(node)


func _register_box(node: Node) -> void:
	if not (enabled or combo_windows_enabled) or not is_instance_valid(node) or not node.is_inside_tree():
		return
	if not (node is HitBox or node is HurtBox) or _boxes.has(node.get_instance_id()):
		return
	var area: Area3D = node as Area3D
	var collision: CollisionShape3D = area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var visual: MeshInstance3D = area.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if collision == null or visual == null or not collision.shape is BoxShape3D:
		return
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	var entry: Dictionary = {
		"area": area, "collision": collision, "visual": visual,
		"mesh": visual.mesh, "material": visual.material_override,
		"transform": visual.transform, "visible": visual.visible,
		"shadow": visual.cast_shadow, "flash": 0.0,
	}
	_boxes[area.get_instance_id()] = entry
	# Each visual gets its own resources; authored/shared collision shapes stay untouched.
	visual.mesh = BoxMesh.new()
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if area is HitBox:
		area.area_entered.connect(_on_overlap.bind(area))


func _physics_process(_delta: float) -> void:
	# Also covers enabling the checkbox while already overlapping.
	for entry: Dictionary in _boxes.values():
		var area: Area3D = entry.area
		if is_instance_valid(area) and area is HitBox and area._active and area.monitoring:
			for other: Area3D in area.get_overlapping_areas():
				_on_overlap(other, area)


func _on_overlap(other: Area3D, hit: HitBox) -> void:
	if not enabled or not is_instance_valid(hit) or not hit._active or not hit.monitoring:
		return
	var hurt: HurtBox = other as HurtBox
	if hurt == null or not is_instance_valid(hurt):
		return
	# Exclude the attacker's own body and teammates, as normal hit resolution does.
	if hit.combatant != null:
		if hurt.combatant == hit.combatant or hurt.owner_team == hit.combatant.team_id:
			return
	for area: Area3D in [hit, hurt]:
		var id: int = area.get_instance_id()
		if _boxes.has(id):
			_boxes[id].flash = FLASH_SECONDS


func _process(delta: float) -> void:
	for id: int in _boxes.keys():
		var entry: Dictionary = _boxes[id]
		if not is_instance_valid(entry.area) or not is_instance_valid(entry.visual):
			_boxes.erase(id)
			continue
		var area: Area3D = entry.area
		var collision: CollisionShape3D = entry.collision
		var visual: MeshInstance3D = entry.visual
		if not is_instance_valid(collision) or not collision.shape is BoxShape3D:
			visual.visible = false
			continue
		entry.flash = maxf(0.0, float(entry.flash) - delta)
		var flashing: bool = float(entry.flash) > 0.0
		var is_hit: bool = area is HitBox
		var active: bool = area._active and area.monitoring if is_hit else area.monitorable
		var combo_open: bool = combo_windows_enabled and is_hit and _combo_window_open(area as HitBox)
		visual.visible = combo_open or (not collision.disabled and area.collision_layer != 0 and enabled and (active or flashing))
		# Match the real collider, including its local offset/rotation and inherited bone scale.
		(visual.mesh as BoxMesh).size = (collision.shape as BoxShape3D).size
		visual.transform = collision.transform
		var color: Color = HIT_IDLE if is_hit else HURT_IDLE
		if flashing:
			color = HIT_CONTACT if is_hit else HURT_CONTACT
		if combo_open:
			color = COMBO_WINDOW
		(visual.material_override as StandardMaterial3D).albedo_color = color


func _combo_window_open(hit: HitBox) -> bool:
	if not is_instance_valid(hit.combatant) or not hit.activation_allowed:
		return false
	var machine: Node = hit.combatant.state_machine
	if not is_instance_valid(machine):
		return false
	var state = machine.get("current_state")
	if not is_instance_valid(state) or not state.has_method("can_accept_combo_input"):
		return false
	# Highlight only hitboxes selected for this move, including multi-limb attacks.
	var actor := hit.combatant.body
	if is_instance_valid(actor):
		var applier := actor.get_node_or_null("AttackHitboxes") as HitboxRuntimeApplier
		if applier != null and hit not in applier.active_hitboxes:
			return false
	return state.can_accept_combo_input()


func _restore_boxes() -> void:
	for entry: Dictionary in _boxes.values():
		var area: Area3D = entry.area
		if not is_instance_valid(area) or not is_instance_valid(entry.visual):
			continue
		var visual: MeshInstance3D = entry.visual
		visual.mesh = entry.mesh
		visual.material_override = entry.material
		visual.transform = entry.transform
		visual.visible = entry.visible
		visual.cast_shadow = entry.shadow
		if area is HitBox:
			var callback: Callable = _on_overlap.bind(area)
			if area.area_entered.is_connected(callback):
				area.area_entered.disconnect(callback)
			area._update_debug_visuals()
	_boxes.clear()
