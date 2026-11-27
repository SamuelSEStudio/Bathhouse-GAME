# Dodge animations and response timing

The right uppercut now has a narrower arm arc; see [Uppercut edit](UPPERCUT_EDIT.md) for the original backup, editable Blender action, and reproducible correction.

The player's AnimationPlayer now has a `dodge` library containing the full retargeted `lean_back`, `lean_left`, and `lean_right` animations. Back and the two side dodge slots use those clips. Neutral crouch and forward quick-step retain their existing animations and duration. The earlier `leanback` library remains available for compatibility.

## Adjust the response in Godot

1. Open `Scenes/Player/player.tscn` and select `controllers/state_machine/dodge`.
2. Expand **Dodge Playback**, then **Back Playback**, **Side In Playback**, or **Side Out Playback**.
3. Adjust **Start Time**, **End Time**, **Playback Speed**, and **Blend Time**. Start/end values are seconds in the full source clip, which you can scrub in the AnimationPlayer panel.
4. Leave **Duration Override** at `-1` to finish the dodge when the selected section finishes. A positive override controls when gameplay returns to the next state instead.
5. Set invulnerability start/end in gameplay seconds after the button press. They are separate from the source animation timestamps and are not shifted by Start Time.

The settings are saved as external resources in `Resources/DodgePlayback/`. Empty per-move settings preserve the state's previous shared duration and full-clip playback.

Initial tuning (editable starting points, not a combat-balance claim):

| Clip | Start | End | Speed | Blend | Effective duration |
|---|---:|---:|---:|---:|---:|
| lean_back | 0.50 s | 1.40 s | 1.25x | 0.04 s | 0.72 s |
| lean_left | 0.40 s | 1.20 s | 1.25x | 0.04 s | 0.64 s |
| lean_right | 0.90 s | 1.95 s | 1.25x | 0.04 s | 0.84 s |

All three initially retain the existing invulnerability window of 0.05–0.20 seconds. Tune this independently to the intended gameplay. Full animation keys are preserved; no destructive trimming is performed.

## Preview and controls

Open `Scenes/Player/dodge_preview.tscn` and run that scene (F6). Press **1** for backward, **2** for left, **3** for right, **Space** to replay, and **F** to compare full and tuned playback. The preview reads the same settings resources as the player.

The dropdown also selects any of the ten ActorCore clips added on 6 October 2026. Those play in full in this library preview. Their gameplay attack timing is configured on the attack state or combo step; see [Attack Playback](ATTACK_PLAYBACK.md).

## Additional ActorCore clips

The ten FBXs from `Assets/Anims/Actorcore-Blender-1006-313338.zip` were converted with Blender 4.3.2 to GLBs in `Assets/Anims/Actorcore-Blender-1006-313338/GLB/`, then retargeted to the player and appended to the existing library. Its thirteen clips include the original three dodges and these new keys:

`dodge/chest_stretch`, `dodge/forward_hook_l`, `dodge/forward_hook_r`, `dodge/forward_straight_punch_l`, `dodge/forward_straight_punch_r`, `dodge/heavy_attack2_460313`, `dodge/hook_l`, `dodge/jab_l`, `dodge/light_attack1_460297`, `dodge/push_punch_r`.

The original dodge animations were fingerprint-checked before and after appending and preserved unchanged. New clips are available for assignment; they do not yet have damage method tracks. Conversion provenance and hashes are recorded in `actorcore_1006_conversion.json`; retarget details are in `dodge_retarget_report.json`. The conversion script is `tools/animation/convert_actorcore_1006.py`; it retains the source archive, extracts into ignored `.godot/actorcore_1006_input`, and refuses to overwrite existing output GLBs.

In orbit-relative combat, Backward selects lean_back and Left/Right select lean_left/lean_right. In the existing side-view control layout, Left selects lean_back and Forward/Backward select the side dodges. Input routing has not been changed.

## Why old animations were still playing

`Scenes/Levels/world_park_practice.tscn` had overrides on its Player instance that forced the side dodge animations to `animations_extra/Running_scared` and `anims_again/Inside_leg_L`. Those overrides took precedence over edits in the player scene. They have been removed so the practice level inherits the player's dodge assignments. Stop and restart an already running game to load the updated scene. In Godot, the revert arrow next to an overridden instance property restores the base scene's value.

## Rebuild after adding or replacing source clips

### 11 October 2026: in-place variants

Five motion FBXs from `Assets/Anims/Actorcore-Blender-1011-401389.zip` were converted with `tools/animation/convert_actorcore_1011.py` using Blender 4.3.2. The source archive also includes a separate dummy actor; that is not an additional animation and was not converted. GLBs are in `Assets/Anims/Actorcore-Blender-1011-401389/GLB/`; source/export hashes and rig details are in `actorcore_1011_conversion.json`.

The motions were appended as `forward_hook_l_in_place`, `forward_hook_r_in_place`, `forward_straight_punch_l_in_place`, `forward_straight_punch_r_in_place`, and `heavy_attack2_460313_in_place`. The library now has 18 clips. All 13 existing animations, including user-authored hit events, passed the before/after fingerprint check. The new variants have no damage events or automatic gameplay assignment.

Use [Forward Motion in playback settings](ATTACK_PLAYBACK.md#forward-movement-for-in-place-clips) for collision-body travel that persists when the pose animation ends. Optional presets approximate travel removed from the older versions. Rendered action poses for all five variants were inspected, and Godot validated skeleton tracks, saved library reload, preview selection, attack/dodge playback, and physics movement. The standalone dropdown preview shows skeletal animation; test forward body travel in the actual player scene/game.

### 16 October 2026: seven additional animations

The seven motion FBXs in `Assets/Anims/Actorcore-Blender-1016-082145.zip` were converted with Blender 4.3.2 using `tools/animation/convert_actorcore_1016.py`. Source files remain in the archive; GLBs are in `Assets/Anims/Actorcore-Blender-1016-082145/GLB/`. Each export contains one animation with 101 source bones and 303 channels. Source/export hashes are recorded in `actorcore_1016_conversion.json`.

Appended player animation keys:

- `dodge/backhand_slap_r`
- `dodge/forward_uppercut_r`
- `dodge/full_body_stretch`
- `dodge/heavy_attack1_460312`
- `dodge/lowcut_l`
- `dodge/lowcut_r`
- `dodge/slap_punch_l`

The library contains 25 clips. All 18 existing animations passed the before/after fingerprint check, including their authored method events. The new animations are retargeted to the player's 65-bone skeleton. They have no damage method tracks or automatic button assignments; select them through an attack state's Animation Name or a combo step when ready.

Validation: GLB structure and single-animation exports checked; all retargeted tracks checked against the player skeleton and saved/reloaded library; start/action/end renders inspected for all seven clips. Render script option `--dodges --batch-1016` limits visual checks to this batch. `test_dodge_playback.gd` passed, including practice-level inheritance, all library entries, and preview dropdown playback. Rendered poses are a spot check; final attack feel should be tuned in gameplay.

### 17 October 2026: kicks, shoulder warm-up, and throws

Seven FBXs from `Assets/Anims/Actorcore-Blender-1017-055470.zip` were converted with Blender 4.3.2 using `tools/animation/convert_actorcore_1017.py`. GLBs are in `Assets/Anims/Actorcore-Blender-1017-055470/GLB/`; source/export hashes and the 101-bone source rig details are recorded in `actorcore_1017_conversion.json`. The original archive is retained.

New keys:

- `dodge/kick_combo02_585052`
- `dodge/kick_combo03_585051`
- `dodge/rotate_shoulder`
- `dodge/w09_knee_strike`
- `dodge/w09_strike_and_lift_drop`
- `dodge/w12_hip_throw`
- `dodge/w12_slammed_face_down`

The library now contains 32 clips. Append mode preserved all 25 existing animations, including user-authored hit events and the heavy-attack facing correction. Godot validated retargeted skeleton tracks and saved-library reload; `test_dodge_playback.gd` passed for the player's library, preview dropdown and existing dodge behaviour. Initial foot-facing vectors agree with the existing attacks; no additional yaw corrections were applied. Blender's `render_leanback.py -- --dodges --batch-1017` renders five evenly spaced poses per new clip for visual review. All 35 rendered poses were inspected; these are pose spot checks rather than a full gameplay review.

These are animation assets only. New attacks still need gameplay assignment and hitbox method tracks. Throwing or synchronizing an opponent requires separate gameplay setup; importing the motion alone does not add that behaviour.

### Rebuild commands (all batches)

Facing correction: `heavy_attack1_460312` has `yaw_degrees: -90.0` in the manifest to align it with the other punches in model space. The baker rotates the root rotation and position about world up, converted into the imported skeleton's local coordinates. Child tracks, hit events and key timing are preserved. `tools/animation/fix_heavy_attack1_facing.gd -- --only-new` applied this to the existing library and refreshed the preview; it records metadata to prevent repeated application. All other 24 clips passed fingerprint preservation checks. Start/action renders and the forward direction relative to the jab were checked. The original source GLB is unchanged; rebuilding applies the manifest correction.

`tools/animation/dodge_clips.json` lists each source GLB, source animation name suffix, and output clip name. The new `dodges.glb` contains two independent skinned Character Creator rigs; selection uses the glTF animation's node indices so duplicate bone names cannot select the wrong armature. The original backward GLB uses animated nodes; the same baker supports both representations.

Run from the project root with your Godot executable:

```text
Godot --headless --path . --log-file .godot/retarget_dodges.log --audio-driver Dummy --script tools/animation/retarget_dodges.gd --quit-after 120
```

The complete manifest is rebuilt into `Assets/Anims/dodge_player.tres`, with a preview scene and `docs/dodge_retarget_report.json`. Include all desired clips in the manifest: this replaces the generated library. Gameplay timing resources are not overwritten by the baker. Source GLBs and import settings are preserved.

To append only missing clips and retain existing library edits, add `-- --only-new` to the command. This mode backs up the existing library in `.godot/dodge_before_append.tres` and verifies its existing animations remain unchanged. A full rebuild without that flag replaces them.

The 52-bone mapping and rest-direction corrections are specific to this Character Creator rig and the existing player. Unmapped target bones retain their local rests. Non-root translations preserve the target's limb lengths. Hip motion is scaled to the target's height with a vertical grounding correction, not foot-lock IK.

## Validation

The baker checks source selection, mapped bones, finite rotations, resource save/reload, and sampled animation playback on the actual player skeleton. Blender background renders were inspected at anticipation, peak displacement, and recovery for each clip.

```text
Godot --headless --path . --log-file .godot/dodge_tests.log --audio-driver Dummy --script tools/animation/test_dodge_playback.gd --quit-after 120
```

Integration checks cover inherited practice-level assignments, both control layouts, section start/end, speed-adjusted duration, repeat presses restarting the clip, invulnerability cleanup, expiration, legacy neutral fallback, and out-of-range settings. Headless startup also reports the environment's certificate-store and missing save-file warnings; these are unrelated to animation playback. Final responsiveness and invulnerability balance should be judged in play.

## ActorCore 1021-114241 batch

Six FBXs from `Assets/Anims/Actorcore-Blender-1021-114241.zip` were converted using Blender 4.3.2 into `Assets/Anims/Actorcore-Blender-1021-114241/GLB`. The original ZIP remains intact. `docs/actorcore_1021_conversion.json` records source/output hashes, source frame ranges, 60 fps, armature bones and GLB channels.

| AnimationPlayer name | Duration |
| --- | ---: |
| `dodge/downward_front_kick_l` | 3.35 s |
| `dodge/downward_front_kick_r` | 3.50 s |
| `dodge/heavy_attack1` | 1.60 s |
| `dodge/step_backward_460323` | 1.017 s |
| `dodge/step_forward_460324` | 1.05 s |
| `dodge/upward_front_kick_r` | 3.00 s |

The source's `step-foreward-460324` spelling is retained in the FBX/GLB/source action; the library key is spelled `step_forward_460324`. `heavy_attack1` is a separate clip from the existing `heavy_attack1_460312`.

The library now has 38 clips. All 32 pre-existing clips passed full animation fingerprint comparison against the pre-batch backup, including method events and existing facing corrections. The six clips map 52 source bones to the player's 65-bone rig, with 195 pose tracks per clip. Godot validated resource reload and sampled target poses. The heavy attack and both steps have a -90-degree yaw correction in `dodge_clips.json` to align their source facing with existing attacks; the kicks use the original facing. `fix_actorcore_1021_facing.gd` applies the correction idempotently and preserves other clips.

These additions are available from the player's existing `dodge` library and the dropdown in `Scenes/Player/dodge_preview.tscn`. They do not add attack commands or hit events, and do not change the current dash state's assignments. To use the steps for dashing, set each dash state's Animation Name to the corresponding `dodge/step_*` name. Their full clips last roughly one second; the dash state's Duration controls when it exits, so the default 0.18-second dash will play only the opening portion until playback/timing is tuned.

Commands: run Blender with `--background --factory-startup --python tools/animation/convert_actorcore_1021.py`, then use the retarget command above with `-- --only-new`. Conversion refuses to overwrite existing GLBs. Pose review uses `render_leanback.py -- --dodges --batch-1021` (five evenly spaced poses per clip plus maximum horizontal foot-extension poses for the kicks).
Final validation: all 33 rendered poses were inspected after the facing corrections. The original 32 clips passed fingerprint preservation again, and Godot reported DODGE_PLAYBACK_TESTS_OK for the saved player, both input layouts, existing dodge behaviour and all 38 preview dropdown entries. These checks do not replace tuning the new moves in gameplay.

### In-place heavy attack 2 facing

`dodge/heavy_attack2_460313_in_place` now has a -90-degree yaw correction in `dodge_clips.json`. `tools/animation/fix_heavy_attack2_in_place_facing.gd -- --only-new` applies it idempotently and refreshes the preview. Only root position/rotation tracks changed; clip timing, method events and non-root tracks were preserved, and all other 37 animations passed fingerprint checks. Start/action/end renders were inspected. The separate non-in-place `heavy_attack2_460313` clip was not changed.
## ActorCore 1022-193270 batch

The supplied archive is `Assets/Anims/Actorcore-Blender-1022-193270.zip` (without the extra trailing `1` in the request). All five motion FBXs were converted with Blender 4.3.2 into `Assets/Anims/Actorcore-Blender-1022-193270/GLB`; originals remain intact. `docs/actorcore_1022_conversion.json` records source/output SHA-256 hashes, 60 fps source frame ranges, 101 bones and 303 GLB channels per motion.

| AnimationPlayer name | Result | Duration |
| --- | --- | ---: |
| `dodge/downward_front_kick_l` | Reused existing entry; FBX and GLB hashes exactly match batch 1021 | 3.35 s |
| `dodge/downward_front_kick_r` | Reused existing entry; FBX and GLB hashes exactly match batch 1021 | 3.50 s |
| `dodge/heavy_attack1` | Reused existing entry, including its -90 degree facing correction; FBX and GLB hashes exactly match batch 1021 | 1.60 s |
| `dodge/skill_460316` | New, with -90 degree facing correction | 3.583 s |
| `dodge/skill_460351` | New, with -90 degree facing correction | 3.917 s |

The two new clips map 52 source bones to the player's 65-bone rig (195 pose tracks each). Their facing was compared with the existing corrected attacks, and correction is recorded in `tools/animation/dodge_clips.json` so full rebuilds preserve it. `fix_actorcore_1022_facing.gd -- --only-new` applies the correction idempotently and refreshes the preview. Original source GLBs retain the imported source coordinate system; the player-library clips contain the facing adjustment.

The library now contains 40 distinct clips. All 38 pre-batch clips passed animation fingerprint preservation checks, including method tracks and key timing. Godot's skeleton pose/save-reload validation and `test_dodge_playback.gd` passed, including all 40 preview dropdown entries. No attack states, commands, playback tuning or hitbox events were added for the two new motions.

Conversion: `blender --background --factory-startup --python tools/animation/convert_actorcore_1022.py` (refuses to overwrite existing conversions). Retarget with the standard `--only-new` append workflow. Render new clips using `render_leanback.py -- --dodges --batch-1022`.
Visual review: ten rendered poses (start, quarter, midpoint, three-quarter and end for each new clip) were inspected after correction. Both start and recover facing consistently with the corrected attacks; the turns and airborne poses within the motions were retained.
