# Throws: first playable version

Both the player and `Scenes/Enemys/thug_mid.tscn` have a `ThrowController` and a
`throws` animation library containing all four W09/W12 clips. Original player
animations remain in the `dodge` library. The throw library contains bone tracks
only, so ordinary punch/kick hitbox events cannot accidentally damage the victim.

## Controls

| Input | Move |
| --- | --- |
| Y / Triangle, or keyboard H | W12 hip throw |
| Back + Y / Triangle, or Back + H | W09 knee strike / lift and drop |
| Fresh Y / Triangle / H after being grabbed | Throw break |

Back uses the existing target/camera-relative combo input mapping. Holding the
button before contact does not count as a break. The former, unused `Backstep`
binding no longer occupies Y / Triangle; movement double-tap dashes are unchanged.

## Initial rules and tuning

- Standing idle, walking, sidestepping, and guard can start or receive throws.
- Throws bypass guard, including its release grace period, and deal full damage.
- Range is 1.2 m with a 55-degree half-angle after startup begins; the selected
  combat target must remain in range when the grab reaches its contact timestamp.
- Airborne fighters, dodge invulnerability, hitstun/blockstun, attacks, KO, and
  fighters already in another throw cannot be grabbed.
- Startup is interruptible. A missed/invalid grab has 0.5 s recovery and no damage.
- A fresh press within 0.22 s of contact breaks either move, with no damage and
  0.4 s recovery. There is no pre-contact input buffer or held-button auto-break.
- A connected pair is protected from strikes and further grabs during the
  sequence and recovery. The normal hit and guard reaction states do not replace
  the paired animation. Regrab protection lasts 0.6 s after release.
- W12 deals 24 damage at source time 2.95 s; W09 deals 30 at 3.5 s. Damage occurs
  once at impact. Both clips use a single physics clock at 1.5 playback speed.
- Contact is blocked through walls. The victim's swept body path and floor
  support are checked before grabbing; a dynamically obstructed path releases
  the pair. Neither animation is allowed to teleport the body through a wall.
- A lethal throw finishes its paired animation before emitting the normal death
  signal. The KO state retains the grounded reaction pose.
- State interruption, dialogue/input locks, and either actor leaving the scene
  release the other actor and restore collision exceptions and combat locks.

Select the actor's **ThrowController** node to edit W12/W09 resources, AI break
chance/delay, or regrab protection. Resources are under `Resources/Throws/`.
Source timestamps, speed, damage, range, break/recovery times, and victim movement
points are editable. Movement points contain **source time, forward distance,
side distance** relative to the attacker's starting frame. Source animations are
in place, so these points provide the paired translation.

Thug **AI_brain > Throws** controls throw frequency, guard-specific probability,
cooldown, and consideration interval. AI throws respect encounter attack
permissions. The initial probabilities are 20% normally and 55% against guard,
with a 4 s cooldown. AI-profile defenders have a 25% chance to break, after
0.15 s. Dummy/training opponents do not randomly break.

Training sequences now offer **THROW_W12** and **THROW_W09** alongside Light and
Heavy. Put a thug in Training mode and select those entries to practise breaks.

## Animation polish still needed

There are no dedicated throw-break or floor get-up clips in the current shared
libraries. Breaks blend to guard/idle; successful nonlethal throws use
`animations_extra/Crouch_to_stand` as a temporary recovery animation (0.8 s).
Replace that resource field when a proper get-up clip is available. Grip
placement and the authored victim travel points are a first pass, with no hand
IK; tune them in-game for the final character rigs and desired throw feel.

## Verification

Run Godot headlessly with `--path . --script tools/combat/test_throws.gd` (and a
writable absolute `--log-file` if the environment restricts Godot's user folder).
It exercises both pairs in both directions, track binding, blocked opponents,
damage timing, fresh/held/late breaks, AI breaks and initiation, invalid targets,
walls and landing paths, startup interrupts, external cancellation, KO and
target deletion. `tools/animation/build_throw_library.gd` rebuilds only the four
shared throw clips from the existing player library.

`tools/combat/export_throw_preview.gd` plus the background Blender script
`tools/combat/render_throw_preview.py` produce contact/lift/landing pose strips
under `.godot/` using the current resource timing and offsets. This checks paired
poses on the player rig; in-game playtesting remains the check for controller
feel, the thug's skin, camera behavior, and final animation polish.
