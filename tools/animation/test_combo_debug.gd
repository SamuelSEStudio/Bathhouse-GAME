extends SceneTree

var DebugBoxes: Script
const Settings = preload("res://Scripts/Game-Wide/Combat/AttackPlaybackSettings.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DebugBoxes = load("res://Scripts/UI/Debug/combat_overlap_debug.gd")
	var player = load("res://Scenes/Player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var machine = player.get_node("controllers/state_machine")
	var combo = machine.get_node("String_combo_state")
	combo.steps = combo.steps.duplicate()
	combo.steps[0] = combo.steps[0].duplicate(true)
	var step = combo.steps[0]
	step.playback = Settings.new()
	step.playback.start_time = 0.73
	step.playback.end_time = 1.46
	step.playback.playback_speed = 2.0
	step.playback.duration_override = -1.0
	step.cancel_open = 0.89
	step.cancel_close = 1.09
	machine.change_state(combo)
	var hit = player.get_node("AttackHitboxes").active_hitbox
	assert(hit != null)
	var debug = DebugBoxes.new()
	root.add_child(debug)
	debug.set_combo_windows_enabled(true)
	debug._refresh_boxes()
	var id: int = hit.get_instance_id()
	assert(debug._boxes.has(id))
	var visual: MeshInstance3D = debug._boxes[id].visual
	var original_material = debug._boxes[id].material
	var original_shape: Shape3D = hit.col.shape
	# Combo-only mode remains visible in recovery without enabling a damaging hitbox.
	assert(not debug.enabled)
	combo._t = 0.0
	debug._process(0.0)
	assert(visual.visible and visual.material_override.albedo_color == DebugBoxes.COMBO_WINDOW)
	assert(not combo.is_combo_window_open() and combo.can_accept_combo_input())
	combo._t = 0.1 # Source 0.93 at 2x speed: inside 0.89-1.09.
	assert(combo.is_combo_window_open())
	debug._process(0.0)
	assert(visual.visible and visual.material_override.albedo_color == DebugBoxes.COMBO_WINDOW)
	assert(not hit._active and not hit.monitoring)
	assert(hit.col.shape == original_shape)
	# Other limbs must not appear as available combo hitboxes.
	for entry: Dictionary in debug._boxes.values():
		if entry.area != hit:
			assert(not entry.visual.visible)
	debug.set_enabled(true)
	debug._boxes[id].flash = 0.2
	debug._process(0.0)
	assert(visual.material_override.albedo_color == DebugBoxes.COMBO_WINDOW)
	combo._t = 0.2
	debug._process(0.0)
	assert(visual.material_override.albedo_color == DebugBoxes.COMBO_WINDOW)
	# Input can still buffer after cancel close, even with damage collision disabled.
	var original_layer: int = hit.collision_layer
	hit.collision_layer = 0
	debug._process(0.0)
	assert(visual.visible and not hit._active and not hit.monitoring)
	assert(hit.collision_layer == 0)
	hit.collision_layer = original_layer
	combo._t = combo._step_duration
	debug._process(0.0)
	assert(visual.material_override.albedo_color == DebugBoxes.HIT_CONTACT)
	debug._process(0.3)
	assert(not visual.visible)
	# No valid branch removes purple; a clipped-out window still accepts buffering.
	combo._t = 0.1
	step.next_on_p = -1
	step.next_on_k = -1
	assert(not combo.is_combo_window_open())
	assert(not combo.can_accept_combo_input())
	step.next_on_p = 1
	step.cancel_open = 0.3
	step.cancel_close = 0.45
	combo.enter()
	combo._t = 0.1
	assert(not combo.is_combo_window_open())
	assert(combo.can_accept_combo_input())
	debug._process(0.0)
	assert(visual.visible and visual.material_override.albedo_color == DebugBoxes.COMBO_WINDOW)
	step.cancel_open = 0.89
	step.cancel_close = 1.09
	combo.enter()
	combo._t = 0.1
	assert(debug._combo_window_open(hit))
	var punch := InputEventAction.new()
	punch.action = &"Punch"
	punch.pressed = true
	combo.process_input(punch)
	assert(combo._step_index == 0, "Input must remain buffered until the physics tick")
	combo.process_physics(0.001)
	assert(combo._step_index == 1, "Purple did not match an actual chain opportunity")
	machine.change_state(combo.idle_state)
	assert(not debug._combo_window_open(hit))
	# Checkbox builds and toggles independently, and the preference survives recreation.
	var menu = load("res://Scripts/UI/Debug/debug_menu_ui.gd").new()
	menu._combat_overlap_debug = debug
	var tab: Control = menu._build_combat_tab()
	var checkbox: CheckBox = tab.get_child(1)
	assert(checkbox.text == "Show combo timing windows (purple)")
	checkbox.button_pressed = false
	assert(not debug.combo_windows_enabled and debug.enabled)
	checkbox.button_pressed = true
	assert(get_meta(DebugBoxes.COMBO_SETTING))
	tab.free()
	menu.free()
	debug.free()
	assert(visual.material_override == original_material)
	var replacement = DebugBoxes.new()
	root.add_child(replacement)
	assert(replacement.combo_windows_enabled)
	replacement.set_enabled(false)
	replacement.set_combo_windows_enabled(false)
	assert(replacement._boxes.is_empty())
	replacement.free()
	player.free()
	print("COMBO_DEBUG_TESTS_OK")
	quit()
