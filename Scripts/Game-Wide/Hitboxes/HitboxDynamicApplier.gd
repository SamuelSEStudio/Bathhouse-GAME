extends Node
class_name HitboxRuntimeApplier
## Selects an AttackAsset before playback. Animation tracks own hit timing.

@export var skel: Skeleton3D
@export var profile: HitProfile
var active_move: StringName = &""
## First selected hitbox, retained for existing single-hitbox callers.
var active_hitbox: HitBox
## Selected/armed hitboxes; animation tracks decide which are actually active.
var active_hitboxes: Array[HitBox] = []
var active_asset: AttackAsset
var _attack_animator: AnimationPlayer
var _attack_animation: StringName = &""

func _ready() -> void:
	end_attack()

func end_attack() -> void:
	active_move = &""
	active_hitbox = null
	active_hitboxes.clear()
	active_asset = null
	_attack_animator = null
	_attack_animation = &""
	if skel == null:
		return
	for node in skel.find_children("*", "HitBox", true, false):
		var hitbox := node as HitBox
		hitbox.activation_allowed = false
		hitbox.deactivate()

func apply_move(move: StringName, animator: AnimationPlayer = null, animation: StringName = &"") -> bool:
	end_attack()
	if skel == null or profile == null:
		push_warning("Attack hitboxes: assign Skeleton and Profile.")
		return false
	var asset: AttackAsset = profile.find_by_move(move)
	if asset == null or asset.data == null:
		push_warning("Attack hitboxes: missing move or AttackData for '%s'." % move)
		return false
	var settings := asset.get_hitbox_settings()
	if not asset.validate_hits():
		return false
	var selected: Array[HitBox] = []
	for entry in settings:
		if entry == null:
			push_warning("Attack hitboxes: empty Hitboxes entry for '%s'." % move)
			return false
		var hitbox: HitBox = null
		for bone_name in entry.bone_names:
			if skel.find_bone(bone_name) == -1:
				continue
			var attachment := skel.get_node_or_null("BA_HIT_%s" % bone_name)
			if attachment != null:
				hitbox = attachment.get_node_or_null(NodePath(entry.node_name)) as HitBox
			if hitbox != null:
				break
		if hitbox == null:
			push_warning("Attack hitboxes: build '%s' on its bone before using move '%s'." % [entry.node_name, move])
			return false
		if hitbox in selected:
			push_warning("Attack hitboxes: duplicate selection '%s' for '%s'." % [entry.node_name, move])
			return false
		selected.append(hitbox)
	# Prepare everything while disarmed. A missing/invalid entry cannot leave a
	# half-configured attack enabled or inherit the previous attack's hitboxes.
	for index in selected.size():
		if not selected[index].apply_attack_asset(asset, settings[index]):
			return false
	for hitbox in selected:
		hitbox.activation_allowed = true
	active_move = move
	active_hitboxes.assign(selected)
	active_hitbox = active_hitboxes[0]
	active_asset = asset
	_attack_animator = animator
	_attack_animation = animation
	return true

func is_counter_vulnerable() -> bool:
	if active_asset == null or not active_asset.can_be_counter_hit:
		return false
	if not active_asset.use_counter_window:
		return true
	if active_asset.counter_close <= active_asset.counter_open or not is_instance_valid(_attack_animator):
		return false
	if _attack_animation == &"" or _attack_animator.assigned_animation != _attack_animation:
		return false
	if not _attack_animator.is_playing():
		return false
	var time := _attack_animator.current_animation_position
	return time >= active_asset.counter_open and time < active_asset.counter_close

static func prepare(actor: Node, move: StringName, animation: StringName = &"") -> bool:
	var applier := actor.get_node_or_null("AttackHitboxes") as HitboxRuntimeApplier
	# Actors without this component retain their existing authored hitboxes.
	return applier.apply_move(move, actor.get("animation_player") as AnimationPlayer, animation) if applier != null else true

static func finish(actor: Node) -> void:
	var applier := actor.get_node_or_null("AttackHitboxes") as HitboxRuntimeApplier
	if applier != null:
		applier.end_attack()
