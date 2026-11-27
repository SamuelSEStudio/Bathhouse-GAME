# Lean-back animation

For the combined three-clip dodge library and Inspector timing controls, see [DODGE_ANIMATIONS.md](DODGE_ANIMATIONS.md). The instructions below describe the original standalone lean-back bake, which remains available.

The player AnimationPlayer now contains `leanback/lean_back`. This is a 2.233-second, non-looping clip baked from `Assets/Anims/leanbacktest.glb` into `Assets/Anims/leanback_player.tres`.

## Preview

Open `Scenes/Player/player.tscn`, select `Visuals/bluebot-root/AnimationPlayer`, and select `leanback/lean_back` in the animation panel. Scrub or play it there.

Alternatively open `Scenes/Player/leanback_preview.tscn` and run that scene (F6). It has the player's mesh and skeleton, a camera, lighting, and animation autoplay, without the gameplay controllers. The clip plays once; run the scene again to replay it.

No gameplay state has been changed to use the clip. When assigning it to a state, use the full name `leanback/lean_back`. Any dodge duration, invulnerability, or movement timing needs to be set separately.

## What was retargeted

- Source: Character Creator `CC_Base_...` hierarchy, 102 glTF nodes, exported without a mesh/skin. Godot consequently imports ordinary animated Node3Ds rather than a Skeleton3D.
- Target: the actual 65-bone `mixamorig_...` skeleton stored in the player scene, including its existing rest transforms and scene scale.
- 52 mapped body and finger bones. Pelvis maps to Hips; Waist/Spine01/Spine02 map to Spine/Spine1/Spine2. Global transforms account for intermediate source bones, including the extra neck joint.
- Bone direction frames compensate for the differing rest silhouettes and bone axes. Target limb lengths, skin, bone names, and node paths are preserved. Unmapped target bones use their local rest pose.
- Hip movement is scaled by the rigs' hip-to-foot height ratio; a vertical correction matches the source's lowest foot height relative to rest. This is not a foot-lock IK pass.
- Every target bone has explicit position, rotation, and scale tracks to avoid inheriting poses from a preceding animation. Only the hips receive animated translation; all other bone lengths stay fixed.
- The source GLB, its import settings, and the user's extracted `.res` remain unchanged. The separate baked library will not be overwritten when Godot reimports the source.

## Rebuild and validation

Run from the project root using your Godot executable:

```text
Godot --headless --path . --log-file .godot/retarget_leanback.log --audio-driver Dummy --script tools/animation/retarget_leanback.gd
```

This overwrites only the generated library, preview scene, report, and temporary preview GLB. It does not register the library in other players. The script is specific to this supplied Character Creator rig and this player, not a general retargeter.

The bake checks mapped bones, finite transforms, resource save/reload, track targets, and playback of the saved animation on the player skeleton. `leanback_retarget_report.json` records the source hash, mapping, scale ratio, and sampled head/hip positions. Blender background renders at several times were visually inspected for the lean, recovery, and obvious deformation; `leanback_preview.png` shows one sample. In-game combat blending and dodge timing remain to be tested when the clip is assigned to gameplay.

Optional render reproduction with an installed Blender:

```text
blender --background --factory-startup --python tools/animation/render_leanback.py
```
