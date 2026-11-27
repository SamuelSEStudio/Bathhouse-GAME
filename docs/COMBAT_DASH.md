# Combat dash and walking response

In `Scenes/Player/player.tscn`:

- Select **Player-combat > Combat Dash** to enable/disable dashing and set **Dash Tap Window** (0.25 seconds between two presses). Release the direction between taps. Forward/back are opponent-relative in orbit mode; side-view mode uses the existing left/right facing interpretation. Opposite taps break the dash sequence.
- Select **controllers/state_machine/combat-dash-forward** or **combat-dash-backward** to set **Distance** and **Duration**. Defaults are 1.2 m forward and 1.0 m backward over 0.18 seconds. Motion starts strongly and eases out; collisions can shorten it. These states reuse Step_forward/Step_backwards; their Animation Name can be replaced with dedicated dash clips later.
- Select **practice-forward** or **practice-backward > Movement Response** to set **Movement Start Delay** (0.06 s) and **Acceleration Time** (0.12 s). Short taps retain the idle animation and produce no horizontal motion. Holding ramps to the existing Speed; setting both response values to zero restores instant startup.

A dash only starts from grounded combat idle/forward/back movement, while not guarding. It grants no invulnerability. Holding the direction cannot repeatedly dash. After the burst, a still-held direction resumes walking. Punch/Kick can immediately interrupt the dash and use the original directional history, so FF/BB attack commands and FBB+Kick Low Sweep remain available. Dash detection does not clear attack history or alter attack cancel/follow-up windows. A second direction tap starts the dash immediately; an attack on a later frame can therefore follow a small amount of dash travel.

Direction presses are recorded from player input events before resolving state input, avoiding loss of a tap followed by an attack within the same render frame. Keyboard echo and held-axis events are not additional taps.

`tools/combat/test_combat_dash.gd` exercises both control modes, startup/ramp, tap timeout, repeat/held input, attack interruption and history, Low Sweep, airborne/attack restrictions, cleanup, distance and wall collision. `tools/animation/test_low_sweep_input.gd` checks the existing Low Sweep command path.