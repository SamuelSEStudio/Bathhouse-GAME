# Knockback

Player and enemy hit/block reactions capture a horizontal push or pull when the
reaction begins. Changing facing, camera rotation, or attacker position after
impact does not steer that motion. Collision can still obstruct or slide the
character. Pulls additionally check the live gap each tick to limit inward travel.

Edit the move's AttackData resource under `Resources/Attack_gameplay_data`:

- `knockback`: the length of its X/Z components determines horizontal strength.
  Existing vectors retain their horizontal magnitude; their old axis/sign no
  longer determines direction. Y remains reserved and does not launch actors.
- `knockback_mode`: Push Away (default) or Pull Toward. Existing moves keep
  pushing until you explicitly select Pull Toward on their AttackData.
- `pull_min_distance`: minimum horizontal centre-to-centre gap, default 0.8 world
  units. Only affects Pull Toward. If already within the gap, the pull does
  nothing; it does not teleport or push the defender back out.
- `knockback_sideways_angle_degrees`: 0 (default) pushes/pulls straight; positive
  angles push right looking from the attacker toward the defender, negative left.
  30 gives a diagonal push; +90/-90 give entirely sideways pushes. This redirects
  the same strength rather than adding extra force. The left/right convention
  stays the same in both modes.
- `block_knockback_scale`: multiplies the resolved push on block.
- `apply_knockback`, `apply_block_knockback`, and the reaction's `use_knockback`
  continue to enable or disable their respective pushes.

Reaction motion replaces horizontal locomotion each physics tick. The former
`freeze_motion_xz` option and accumulating-velocity branch have been removed.
Enemy displacement may therefore be much smaller than with the old accumulating
branch; tune attack strength after trying it in-game. Strength is divided by the
stun duration to get initial speed. Hit reactions and player block reactions
decelerate using their existing damping; enemy block reactions retain constant
speed. Consequently strength is not an exact travel-distance guarantee.

Missing attackers or coincident horizontal positions produce no push because an
away direction cannot be determined. Damage and reactions still proceed.

## Trying a pull

Open the move's AttackData (for example Jab.tres), set Knockback Mode to Pull
Toward, keep Knockback Sideways Angle Degrees at 0, and set Knockback to
(0.2, 0, 0) for an initial experiment. Pull Min Distance = 0.8 leaves a horizontal
gap between the actor origins. Adjust this for your character sizes and reach.
Strength, stun and damping still determine how far the pull actually travels;
the minimum distance is a stopping limit, not a guaranteed destination.

Pulls use the same apply flags and block scaling as pushes. Disable Apply Block
Knockback if that move should not move a blocking defender. At each physics tick
the pull step is limited to the remaining gap, including sideways travel.
It stops if the attacker disappears or crosses behind the locked pull direction.
It does not home around a moving attacker. Other movement and collision
resolution can still change separation independently of this pull.

Regression checks (using your installed Godot executable):

```text
Godot --headless --path . --audio-driver Dummy --script tools/combat/test_knockback.gd --quit-after 600
```

The harness checks all saved player attack vectors at 16 orbit positions, left
and right overrides, rotation/scale independence, degenerate inputs, all four
real player/enemy reaction states, block scaling, direction locking, replacement
of existing velocity, no accumulation, payload compatibility, and enable flags.
Pull tests also cover sideways signs, stopping radius, large steps, an attacker
crossing behind the direction, removed attackers, and all four real reaction
states stopping at the radius during physics ticks.
Success prints `KNOCKBACK_TESTS` with `failures=0`; a timeout alone is not success.
The player block state's existing missing `block_hit` animation is substituted
in memory for the movement test only; this harness does not validate animation
selection or alter the scene's animation settings.
