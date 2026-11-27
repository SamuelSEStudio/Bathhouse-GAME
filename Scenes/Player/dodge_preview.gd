extends Node3D
## Select any library clip from the dropdown. 1/2/3 keep the original dodge shortcuts.

const DODGES := ["lean_back", "lean_left", "lean_right"]
const SETTINGS := {
	"lean_back": preload("res://Resources/DodgePlayback/LeanBack.tres"),
	"lean_left": preload("res://Resources/DodgePlayback/LeanLeft.tres"),
	"lean_right": preload("res://Resources/DodgePlayback/LeanRight.tres"),
}
var clips: Array[String] = []
var selected := 0
var full_clip := false
var status: Label
var selector: OptionButton
@onready var animator: AnimationPlayer = $AnimationPlayer

func _enter_tree() -> void:
	# Keep gameplay method tracks in the real library; this scene only previews poses.
	# Prepare before the child AnimationPlayer's autoplay builds its track cache.
	var preview_player := get_node("AnimationPlayer") as AnimationPlayer
	var preview_library := preview_player.get_animation_library("dodge").duplicate(true) as AnimationLibrary
	for key in preview_library.get_animation_list():
		var animation := preview_library.get_animation(key)
		for track in range(animation.get_track_count() - 1, -1, -1):
			if animation.track_get_type(track) == Animation.TYPE_METHOD:
				animation.remove_track(track)
	preview_player.remove_animation_library("dodge")
	preview_player.add_animation_library("dodge", preview_library)

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	for clip in DODGES:
		clips.append(clip)
	for clip in animator.get_animation_library("dodge").get_animation_list():
		if String(clip) not in clips:
			clips.append(String(clip))
	selector = OptionButton.new()
	selector.position = Vector2(20, 20)
	selector.custom_minimum_size = Vector2(350, 35)
	for clip in clips:
		selector.add_item(clip)
	selector.item_selected.connect(_select_clip)
	layer.add_child(selector)
	status = Label.new()
	status.position = Vector2(20, 65)
	status.add_theme_font_size_override("font_size", 20)
	layer.add_child(status)
	replay()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1: selected = 0
		KEY_2: selected = 1
		KEY_3: selected = 2
		KEY_F: full_clip = not full_clip
		KEY_SPACE: pass
		_: return
	selector.select(selected)
	replay()

func _select_clip(index: int) -> void:
	selected = index
	selector.release_focus()
	replay()

func replay() -> void:
	var clip: String = clips[selected]
	var key: String = "dodge/" + clip
	animator.stop(true)
	if full_clip or not SETTINGS.has(clip):
		animator.play(key, 0.0)
		status.text = "%s — full clip\n1 Back   2 Left   3 Right   Space Replay   F Full / Tuned" % key
	else:
		var section: Dictionary = SETTINGS[clip].resolve(animator.get_animation(key).length)
		animator.play_section(key, section.start, section.end, section.blend, section.speed)
		status.text = "%s — %.2f–%.2fs at %.2fx\n1 Back   2 Left   3 Right   Space Replay   F Full / Tuned" % [key, section.start, section.end, section.speed]
	animator.advance(0.0)
