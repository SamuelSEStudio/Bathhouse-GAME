extends Area3D
class_name HitBox

const HitboxSettings = preload("res://Scripts/Game-Wide/Combat/AttackHitboxSettings.gd")

signal hit_landed(hitbox: HitBox, target: HurtBox, world_pos: Vector3)
## A resolved, unblocked hit on a living defender (including a finishing blow).
signal hit_confirmed(hitbox: HitBox, target: HurtBox, context: HitContext)
## Accepted contact, including blocks, carrying the exact data used for this target.
signal hit_resolved(hitbox: HitBox, target: HurtBox, context: HitContext)

@export var data: AttackData
@export var owner_combatant_path: NodePath
@export var target_world_size: Vector3 = Vector3(0.35, 0.25, 0.25)
@export var target_world_offset: Vector3 = Vector3(0.20, 0.10, 0.40)
@export var enforce_world_space: bool = true
@export var show_debug_mesh: bool = false
#@export var debug_mesh: MeshInstance3d#@export var debug_mesh: MeshInstance3d

var combatant: Combatant
var _active: bool = false
var _already_hit: Dictionary = {} #target -> hits count
var _activation_id: int = 0
var activation_allowed: bool = true # Managed attacks disarm all unselected hitboxes.
var current_hit_id: StringName = &""
var _attack_asset: AttackAsset
var _counter_data: AttackData

@onready var col: CollisionShape3D = $CollisionShape3D
@onready var dbg: MeshInstance3D = $MeshInstance3D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	monitorable = true
	monitoring = false
	combatant = get_node_or_null(owner_combatant_path) as Combatant
	
	_ensure_collision_shape()
	_apply_world_targets()
	area_entered.connect(_on_area_entered)
	_update_debug_visuals()
	var hb: HitBox = self as HitBox
	if hb != null:
		hb.hit_resolved.connect(_on_hit_resolved)
		
func _enter_tree() -> void:
	add_to_group("HitBoxes", true)
	
func _on_hit_resolved(_hitbox: HitBox, _target: HurtBox, context: HitContext) -> void:
	Hitstop_Loader.apply(context.attack.hitstop_sec,context.attack.hitstop_scale)
	CameraShake_Loader.kick(context.attack.camera_shake_dur,context.attack.camera_shake_mag)
	#
func _update_debug_visuals()-> void:
	if dbg != null:
		dbg.visible = show_debug_mesh and _active
		
func _ensure_collision_shape() -> void:
	if col == null:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		add_child(col, true)
		col.owner = owner
	var box: BoxShape3D = col.shape as BoxShape3D
	if box == null:
		box = BoxShape3D.new()
	else:
		box = box.duplicate() as BoxShape3D
	col.shape = box # Each actor/hitbox owns its mutable collision geometry.

func apply_attack_asset(asset: AttackAsset, settings: HitboxSettings = null) -> bool:
	deactivate()
	if asset == null or asset.data == null or col == null:
		return false
	if settings == null:
		# Compatibility for callers applying a single-hitbox asset directly.
		var entries := asset.get_hitbox_settings()
		if entries.size() != 1 or entries[0] == null:
			return false
		settings = entries[0]
	if settings.target_world_size.x <= 0.0 or settings.target_world_size.y <= 0.0 or settings.target_world_size.z <= 0.0:
		push_warning("Attack hitbox size must be positive for '%s'." % asset.move)
		return false
	data = asset.data
	_attack_asset = asset
	target_world_size = settings.target_world_size
	target_world_offset = settings.target_world_offset
	enforce_world_space = true
	show_debug_mesh = settings.show_debug_mesh
	_apply_world_targets()
	_update_debug_visuals()
	return true

func _apply_world_targets() -> void:
	var box := col.shape as BoxShape3D
	if box == null:
		return
	if enforce_world_space and target_world_size != Vector3.ZERO:
		var s: Vector3 = global_transform.basis.get_scale().abs()
		box.size = Vector3(
			target_world_size.x / max(0.0001, s.x),
			target_world_size.y / max(0.0001, s.y),
			target_world_size.z / max(0.0001, s.z)
		)
	if enforce_world_space:
		var parent3d: Node3D = get_parent() as Node3D
		if parent3d:
			var ps: Vector3 = parent3d.global_transform.basis.get_scale().abs()
			transform.origin = Vector3(
				target_world_offset.x / max(0.0001, ps.x),
				target_world_offset.y / max(0.0001, ps.y),
				target_world_offset.z / max(0.0001, ps.z)
			)
	if dbg != null:
		# Display the collision dimensions, including per-move size changes.
		var mesh := BoxMesh.new()
		mesh.size = box.size
		dbg.mesh = mesh

func activate(duration_seconds: float = 0.10) -> void:
	if not activation_allowed:
		return
	# Legacy keys always return to this move's default, never the last named hit.
	if _attack_asset != null:
		data = _attack_asset.data
	current_hit_id = &""
	_counter_data = null
	_begin_activation(duration_seconds)

## Animation method key: select a strike on the current Attack Asset, then activate.
## Works with the same hand repeatedly; does not alter shared hitbox geometry/data.
func activate_hit(hit_id: StringName, duration_seconds: float = 0.10) -> void:
	if not activation_allowed:
		return
	var definition = _attack_asset.find_hit(hit_id) if _attack_asset != null else null
	if definition == null:
		deactivate()
		push_warning("Hitbox '%s': unknown Hit ID '%s' on the current Attack Asset." % [name, hit_id])
		return
	data = definition.normal_data if definition.normal_data != null else _attack_asset.data
	_counter_data = definition.counter_hit_data
	current_hit_id = hit_id
	_begin_activation(duration_seconds)

func _begin_activation(duration_seconds: float) -> void:
	_activation_id += 1
	var activation := _activation_id
	_active = true
	_already_hit.clear()
	monitoring = true
	_update_debug_visuals()
	print("[HitBox]", name, "Active for ", duration_seconds, "s")
	_scan_overlaps_next_frame(_activation_id)
	var t: SceneTreeTimer = get_tree().create_timer(duration_seconds, false)
	t.timeout.connect(func():
		if activation == _activation_id:
			deactivate()
	)

func _scan_overlaps_next_frame(activation: int) -> void:
	# A second strike can begin while the hand is still inside a hurtbox. An
	# area_entered signal alone would miss it. Wait for updated physics overlaps.
	await get_tree().physics_frame
	_scan_existing_overlaps.call_deferred(activation)

func _scan_existing_overlaps(activation: int) -> void:
	if not _active or activation != _activation_id:
		return
	for area in get_overlapping_areas():
		if not _active or activation != _activation_id:
			break
		var hurt := area as HurtBox
		if hurt == null or not is_instance_valid(hurt.combatant):
			continue
		# Do not double-count targets already delivered by area_entered this window.
		if not _already_hit.has(hurt.combatant.get_instance_id()):
			_on_area_entered(hurt)
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func begin_active(frames: int)-> void:
	var hz: int = Engine.get_physics_ticks_per_second()
	var sec: float = float(frames) / float(hz)
	activate(sec)

func deactivate()->void:
	_activation_id += 1
	_active = false
	monitoring = false
	if _attack_asset != null:
		data = _attack_asset.data
	_counter_data = null
	current_hit_id = &""
	_update_debug_visuals()

func _on_area_entered(other: Area3D) -> void:
	if not _active: return
	var hb: HurtBox = other as HurtBox
	if hb == null or not is_instance_valid(combatant): return
	
	var my_team: int = 0
	my_team = int(combatant.team_id)
	if data == null or hb.combatant == null: 
		#if data == null:
			#print("no data")
		#elif hb.combatant == null:
			#print("no combatant")
		return
	if hb.owner_team == my_team: return
	
	var key: int = hb.combatant.get_instance_id()
	var hits_so_far: int = int(_already_hit.get(key, 0))
	var allowed_hits: int = 1
	var multi_enabled: bool = false
	if data != null:
		multi_enabled = data.can_multi_hit
	if multi_enabled:
		allowed_hits = max(1, data.max_hits_per_target)
	else:
		allowed_hits = 1
		
	if hits_so_far >= allowed_hits:
		return

	_already_hit[key] = hits_so_far + 1
	
	var ctx: HitContext = HitContext.new()
	ctx.attacker = combatant as Node3D                  # who hit
	ctx.attack = data                                   # template (AttackData)
	ctx.normal_attack = data
	ctx.counter_attack = _counter_data
	ctx.move_id = _attack_asset.move if _attack_asset != null else &""
	ctx.hit_id = current_hit_id
	ctx.activation_id = _activation_id
	ctx.damage = data.damage                            # base damage (mods later in Combatant)
	ctx.hitstun_frames = data.hitstun_frames            # base hitstun frames
	ctx.world_contact = global_transform.origin         # simple contact point (or use a real collision point)
	
	var activation := _activation_id
	hb.combatant.receive_hit_ctx(ctx)
	if not ctx.hit_accepted:
		return
	if not ctx.was_blocked and activation == _activation_id:
		hit_confirmed.emit(self, hb, ctx)
	hit_resolved.emit(self, hb, ctx)
	emit_signal("hit_landed",self, hb, ctx.world_contact)
	
#func set_debug_visible(v: bool)-> void:
	#if is_instance_valid(debug_mesh):
		#debug_mesh.visible = v
