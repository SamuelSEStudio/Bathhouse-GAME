# Training control mode

Select an existing **ThugMid** enemy in your scene and set **Control → Control Mode → Training**. Assign **Combat Target** to the player, then expand **Training** on the same enemy. No extra scripts, profile resources, or scenes need attaching.

- **Training Sequence**: choose Light or Heavy for each entry. The enemy uses only these moves, in this order. Duplicate entries repeat a move.
- **Training Initial Delay**: wait before the first attack and after a restart.
- **Training Delay Between Moves**: default wait after an attack's native state and active hitboxes finish.
- **Training Step Delays**: optional overrides, one per sequence index. `-1` or a missing entry uses the default. The last override also controls the gap before looping.
- **Training Can Move / Can Turn**: independent movement and facing toggles. Movement approaches the target between attacks, stopping at 1.2 metres. Native damage knockback still applies.
- **Training Repeat**: loop the sequence.
- **Training Playing**: start/resume or pause. Pausing lets the current attack finish.
- **Training Restart**: restart from the beginning, after any current attack finishes. This checkbox resets itself.
- **Training One Attack**: perform the next attack with its remaining delay, then pause. Ignored during an attack. This checkbox resets itself.
- **Training Show Status**: show a small label above this enemy with its attack/status, next move, and countdown.

The defaults repeat Light → Light → Heavy, with a 2-second initial delay and gaps of 0.6, 1, and 2 seconds. Each enemy stores its own settings in the scene. Normal AI modes keep their existing behavior.

During a run, select **Remote** in Godot's scene tree and select the enemy to change these controls live. Set **Training Playing** off before editing the sequence, then tick **Training Restart** to begin the new sequence. Remote edits last only for that run; save permanent settings on the scene's local enemy instance. Other enemies continue their own AI, so use idle dummies for isolated defence drills.

Attacks use the existing animation, damage, hitbox, and state timings. The sequence waits through hit reactions and combat locks, and stops on KO. Training bypasses normal AI attack-slot selection so its timing stays predictable. A status of **Attack** is deliberately generic before any hitbox has activated; **Active** and **Recovery** reflect observed hitbox activity.

The enemy's Light move is currently Jab; Heavy is Flying Kick. Flying Kick currently has no authored hitbox activation, so it cannot yet validate blocks or dodges against a damaging strike. This mode does not change that move wiring or add new defence mechanics.
