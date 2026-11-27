# Central uppercut arm edit

The existing `dodge/forward_uppercut_r` entry now uses a narrower right-hand arc. BackUppercut keeps the same animation name, playback section (0.62–1.53 seconds), movement, and hit event (activate at source time 1.09 for 0.2 seconds).

Only `mixamorig_RightArm`, `mixamorig_RightForeArm`, and `mixamorig_RightHand` rotation tracks changed. During contact the fist's sideways displacement from the root centreline is reduced by 75%. Its height, forward reach, world orientation, and arm lengths are preserved. Smooth ramps apply the correction over 0.78–1.08 seconds and remove it over 1.28–1.52 seconds. Both playback boundaries retain the original pose.

At 1.133 seconds the hand moves from x=-0.4975 m to x=-0.1244 m. The real hand hitbox moves inward by the same 0.3731 m. No hitbox size or offset was adjusted.

## Editable files

`tools/animation/uppercut_edit/uppercut_edit.blend` contains `uppercut_original` and `uppercut_central` actions on the player's retargeted rig. The corrected action is selected. This folder has `.gdignore` to avoid importing the editing project; the live animation remains embedded in `Assets/Anims/dodge_player.tres`.

- `original.tres`: original animation including method keys.
- `corrected.tres`: standalone corrected animation.
- `correction.json`: Blender world-space correction and hand samples.
- `baked_arm_rotations.json`: local arm rotations used by the retarget manifest.
- `validation.json`: Godot pose checks and animation fingerprints.

To tune the strength, edit `SIDEWAYS_REDUCTION = 0.75` in `tools/animation/edit_uppercut.py`. Ramp timings are in `weight()`. From the project directory:

1. Run Godot headless with `--script tools/animation/prepare_uppercut_edit.gd`. It preserves the existing original backup and exports it on the player rig.
2. Run Blender with `--background --factory-startup --python tools/animation/edit_uppercut.py`.
3. Run Godot headless with `--script tools/animation/apply_uppercut_edit.gd`. This validates/exports a candidate without installing it.
4. Run Blender with `--background --factory-startup --python tools/animation/render_uppercut_edit.py` to inspect the Godot-exported poses.
5. Run Godot headless with `--script tools/animation/apply_uppercut_edit.gd -- --apply --only-new` to install and refresh the preview.
6. Run Godot headless with `--script tools/animation/test_uppercut_edit.gd` to check the real state's playback and hitbox.

The installer rejects incompatible source edits. Manual Blender action edits require re-exporting/recomputing the correction data; saving the `.blend` alone does not update the game. The script is the reproducible parameterized editing route.

The manifest references `baked_arm_rotations.json`, so full source bakes retain this correction after checking the original arm pose. Continue using `--only-new` for routine additions: a full source rebuild still replaces authored gameplay method keys, as before this edit.

To undo only the correction while retaining later hit events, copy the three original arm rotation tracks from `original.tres` into the live clip and remove this clip's `arm_rotation_edit` manifest entry. Do not replace the whole library from a backup.

## Validation

Twelve before/after render poses were inspected. Blender/Godot corrected hand positions agree within 0.000007 m at baked samples. All other tracks/settings and all 39 other clips passed fingerprint preservation checks. The actual player-state test verifies trim, hand selection, activation time/duration, and matching hand/hitbox displacement. Existing dodge playback and all 40 preview entries pass. A fresh source bake plus manifest correction reproduces the edited pose tracks.

Enemy contact still depends on combat distance and the enemy's pose/hurtboxes.
