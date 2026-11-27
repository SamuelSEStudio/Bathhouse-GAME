extends Node
## Observe resolved damage; never infer damage from hitbox overlap.

const SETTING: StringName = &"combat_damage_values_debug_enabled"
var enabled: bool = false
var _combatants: Dictionary = {}
var _labels: Array[Label3D] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().node_added.connect(_on_node_added)
	set_enabled(bool(get_tree().get_meta(SETTING, false)))


func set_enabled(value: bool) -> void:
	enabled = value
	get_tree().set_meta(SETTING, value)
	if value:
		_collect_combatants.call_deferred(get_tree().root)
	else:
		_clear()


func _on_node_added(node: Node) -> void:
	if enabled and node is Combatant:
		_register.call_deferred(node)


func _collect_combatants(node: Node) -> void:
	if not enabled or not is_instance_valid(node):
		return
	_register(node)
	for child: Node in node.get_children():
		_collect_combatants(child)


func _register(node: Node) -> void:
	if not enabled or not is_instance_valid(node) or not node is Combatant:
		return
	var combatant: Combatant = node as Combatant
	if not combatant.is_inside_tree() or _combatants.has(combatant.get_instance_id()):
		return
	_combatants[combatant.get_instance_id()] = combatant
	combatant.got_hit.connect(_show_damage.bind(combatant))
	combatant.tree_exiting.connect(_unregister.bind(combatant))


func _unregister(combatant: Combatant) -> void:
	if not is_instance_valid(combatant):
		return
	var hit_callback: Callable = _show_damage.bind(combatant)
	var exit_callback: Callable = _unregister.bind(combatant)
	if combatant.got_hit.is_connected(hit_callback):
		combatant.got_hit.disconnect(hit_callback)
	if combatant.tree_exiting.is_connected(exit_callback):
		combatant.tree_exiting.disconnect(exit_callback)
	_combatants.erase(combatant.get_instance_id())


func _show_damage(damage: int, combatant: Combatant) -> void:
	if not enabled or not is_instance_valid(combatant):
		return
	var anchor: Node3D = combatant.body if is_instance_valid(combatant.body) else combatant
	var stacked: int = 0
	for existing: Label3D in _labels:
		if is_instance_valid(existing) and existing.get_meta(&"target_id") == combatant.get_instance_id():
			stacked += 1
	var label := Label3D.new()
	label.text = str(damage)
	label.font_size = 56
	label.outline_size = 12
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.9, 0.3)
	label.set_meta(&"target_id", combatant.get_instance_id())
	add_child(label)
	label.global_position = anchor.global_position + Vector3(0.22 * (stacked % 3 - 1), 1.8 + stacked * 0.25, 0.0)
	_labels.append(label)
	# Label-owned tweens stop automatically when the toggle removes the labels.
	var tween: Tween = label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 0.65, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9)
	tween.finished.connect(func():
		_labels.erase(label)
		label.queue_free()
	)


func _clear() -> void:
	for combatant: Combatant in _combatants.values():
		_unregister(combatant)
	_combatants.clear()
	for label: Label3D in _labels:
		if is_instance_valid(label):
			label.visible = false
			label.queue_free()
	_labels.clear()


func _exit_tree() -> void:
	_clear()
