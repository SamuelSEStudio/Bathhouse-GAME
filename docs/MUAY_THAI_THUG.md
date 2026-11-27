# Muay Thai animation library for the thug

The 11 FBXs from `Assets/Anims/MuaythaiAnim (1).zip` and `MuaythaiAnim (2).zip` were converted using Blender 4.3.2. The original archives are preserved.

- Converted source GLBs: `Assets/Anims/Muaythai/GLB/`
- Retargeted AnimationLibrary: `Assets/Anims/muay_thai_thug.tres`
- Attached scene: `Scenes/Enemys/thug_mid.tscn`
- AnimationPlayer: `Visuals/mixamo_base/AnimationPlayer`
- Library name: `muay_thai`
- Standalone preview scene: `Scenes/Enemys/muay_thai_preview.tscn`
- Rendered pose overview: `docs/muay_thai_preview.png`

Open the thug scene, select its AnimationPlayer, and choose a `muay_thai/…` animation in the animation dropdown. To use a clip in gameplay, assign its full name to the appropriate enemy state's Animation Name and author the required hitbox method keys. This import adds animation poses; it does not choose new AI actions, attack data, or hit timings.

| Animation name | Duration (seconds) | Playback |
| --- | ---: | --- |
| `muay_thai/attack_back` | 2.833 | One shot |
| `muay_thai/defense` | 3.850 | One shot |
| `muay_thai/heavy_attack1` | 1.650 | One shot |
| `muay_thai/heavy_attack2` | 1.917 | One shot |
| `muay_thai/hit_heavy` | 1.200 | One shot |
| `muay_thai/idle` | 2.517 | Loop |
| `muay_thai/idle_sway` | 2.517 | Loop; current thug idle |
| `muay_thai/light_attack1` | 1.583 | One shot |
| `muay_thai/light_attack2` | 1.717 | One shot |
| `muay_thai/move_backward` | 1.000 | Loop |
| `muay_thai/move_forward` | 1.017 | Loop |
| `muay_thai/skill` | 2.833 | One shot |

The source misspelling `move-foreward` is corrected to `move_forward` in the library. Source filenames remain intact. Original clip durations are preserved; retargeting samples at 30 Hz using the established project workflow. The library targets the thug's own skeleton rest pose and proportions. A -90 degree yaw correction aligns this pack's sideways source poses with the thug's existing forward direction. The converted source GLBs retain the original orientation.

Validation loaded the saved thug scene and sampled all 12 animations through its actual AnimationPlayer (755 poses), including the additional idle sway. Every bone track resolves and drives the expected pose, durations match the source conversions, and source hashes match. The three existing animation libraries and existing scene settings were preserved apart from assigning the new idle sway to E-Combat_Idle during the later idle update. Start, peak-motion, and recovery renders were generated from the Godot-exported retargeted rig; the overview was visually inspected for facing and deformation.

## Reproduction and reports

### Additional idle sway

`Assets/Anims/Muaythai/Actorcore-Blender-1104-330882.zip` supplies a second version of `idle-472672.fbx`. Its converted GLB is kept separately at `Assets/Anims/Muaythai/GLB/idle_sway/idle-472672.glb`. It was appended as `muay_thai/idle_sway`, and the thug's `E-Combat_Idle` state now selects it. The standalone preview also starts with this clip. All 11 existing clips, including the user's shorter names and the original `idle`, were fingerprinted before and after appending and preserved.

The original idle held the hips almost stationary (less than 1 mm horizontal displacement) while the feet moved roughly 16–17 cm. The new version retains roughly 18 cm of hip sway with much smaller foot movement (about 0.8–2.3 cm). This restores the weight-shifting motion; the start and end poses match within 0.04 mm on the sampled head, hips and feet. See `docs/muay_thai_idle_comparison.png` for rendered start/peak/end comparisons.

The additional conversion and retarget reports are `docs/muay_thai_idle_conversion.json` and `docs/muay_thai_idle_retarget_report.json`. `tools/animation/append_muay_thai_idle.gd` appends this clip and refuses to overwrite an existing `idle_sway`. The initial full-library retarget script is for reconstruction from the first two archives; it does not preserve later edits or this separately appended idle. Use the append workflow for additional clips.

The current `idle_sway` also includes a subsequent flatter-feet edit. Only the Left/Right Foot and ToeBase rotation tracks were adjusted to level the soles relative to the rig's bind pose, retaining the anatomical foot-bone inclination. All body/leg motion, position tracks, timing, loop settings, events, and other animations are preserved. The original and corrected clips plus the correction recipe are saved under `tools/animation/muay_idle_feet_edit/` (excluded from Godot's import scan). `tools/animation/flatten_muay_idle_feet.gd` produces the candidate; `-- --apply` installs it. The original source GLB remains intact. Rebuilding the retargeted idle would require reapplying this correction. Close-up start/peak/recovery poses were rendered and checked, and the saved thug library passed all 755 sampled-pose checks after the edit.

- `tools/animation/convert_muay_thai.py`: Blender background FBX conversion; refuses to overwrite existing GLBs.
- `tools/animation/retarget_muay_thai.gd`: Godot headless retargeting; refuses to replace an existing library unless passed `-- --rebuild-muay-thai`. A rebuild replaces the library, so preserve any subsequently authored animation edits and method tracks first.
- `tools/animation/validate_muay_thai.gd`: Godot headless validation of the saved thug scene.
- `tools/animation/render_muay_thai.py`: Blender background preview rendering from the Godot-exported rig.
- `docs/muay_thai_conversion.json`: source/archive hashes, output hashes, frame rates and source bone lists.
- `docs/muay_thai_retarget_report.json`: target, mapping, yaw correction and sampled motion.
- `docs/muay_thai_validation.json`: validation summary.
