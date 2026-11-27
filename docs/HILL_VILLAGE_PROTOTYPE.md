# Hill Village walkable prototype

Open `Scenes/Levels/map_hill_walkable.tscn`, or choose **Village → Hill Village - Walkable Prototype** from the main menu. The original `map hi;;.tscn` remains unchanged.

## Iteration 3: annotated terrace and transport pass

This pass follows IMG_2775 and the confirmed interpretation: ground meets the light building shells at the top of the dark foundations; neighbourhoods have consistent platforms with modest height differences; roads climb in the marked direction; purple paths gain stairs; the railway climbs gently, levels out, curves under the bridge and continues through the mountain.

- All 95 building plan positions, orientations and dimensions still match the original. Building elevations are grouped into coherent neighbourhood terraces. Ground-coloured level lot caps meet every building base, including narrow lots where the coarse terrain grid cannot represent an adjacent stair cutting precisely.
- The 69 original non-rail road/path footprints and widths remain. Longitudinal profiles replace terrain draping, and every generated cross-section is level across its width. Shared junction levels and smooth vertical transitions avoid the old bumps. The steepest short road section is limited to a 32% grade; this remains a compact hillside prototype, not an engineered road design.
- Marked pedestrian connections have visible flat stair treads, level end landings and intermediate landings on long climbs. Their collision is a continuous ramp so the existing player can climb without changing the shared controller. Treads themselves are visual geometry.
- The old two railway rectangles are replaced by a single curved alignment. Its initial climb reaches height 2, then remains level beside the raised road. The bend has tangent joins. The bridge retains over 5 metres of clearance; the tunnel is open at both ends, with the track continuing to the northern edge of the prototype.
- The eastern mountain has broad terraces and sloping banks beside the low railway. The temple remains the highest occupied terrace at height 34. Tunnel walls and roof remain simple planning masses.
- River, houses, lighting and materials remain blockout assets. Houses have solid shells without interiors; steep banks are not intended walking routes.

## Controls

| Key | Action |
| --- | --- |
| F2 | Top-down plan camera |
| F3 | Oblique elevation camera |
| F4 | Return to walking |
| WASD / wheel in inspection | Pan / zoom |
| L | Area labels |
| Escape | Pause; Exit to Menu returns to Bathhouse |

The player starts in the temple forecourt. Inspection sizes, pan speed, zoom limits and label visibility are editable on the scene root.

## Repeatable editing

`Resources/LevelLayouts/hill_grading.json` is the editable design control file:

- `terraces`: neighbourhood names, heights and source building IDs.
- `road_end_heights` / `path_end_heights`: desired end elevations, ordered from each original box's local -Z to +Z. The grader reconciles these at shared junctions and limits gradients; final junction heights can differ slightly from these targets.
- `stair_paths`: original path IDs that receive stair flights.
- `rail`: level, initial height, climb length, bend trim, width, tunnel entrance/length/clearance and northern track endpoint.
- `grading`: sampling, shoulder bank length, building apron, stair riser and landing size, and gradient limits.

`Resources/LevelLayouts/hill_topography.json` is the preserved first-pass terrain baseline. Iteration 3 applies grading on top of it; that original baseline is not overwritten. `tools/level/hill_grading.py` contains the geometric rules and mountain footprint. `hill_routes.py` is legacy first-pass code and is not used.

The saved scene is standalone: it does not need Python or `.godot/hill_layout.json` to play. Buildings, level plots, foundations, stairs, tunnel, bridge, cameras and lights are ordinary editable nodes. Road and terrain meshes have saved static collision. `RouteCenterlines` are inspection guides; moving a guide does not rebuild its mesh.

Regeneration replaces the copied scene. Save manual scene changes before rebuilding; permanent systematic adjustments belong in the control file/source layout or baker.

```text
python tools/level/build_hill_layout.py
python tools/level/test_hill_grading.py
Godot --headless --path . --script tools/level/bake_hill_layout.gd
Godot --headless --path . --script tools/level/test_hill_layout.gd
```

Python requires NumPy. Intermediate layout and validation reports are written under `.godot`. The pre-edit scene and data were preserved there as `hill_iteration2_backup.tscn` and `hill_iteration2_layout.json` for this session.

## Validation

The numerical checks cover flat cross-sections, road/stair gradients, railway monotonicity and tangent continuity, tunnel continuation, tread depths and bridge clearance. Godot independently compares all building footprints and all non-rail street footprints with the source scene, checks that level plots meet shell bases, and verifies baked terrain against generated design data.

Runtime checks sample route support and capsule clearance, including the courtyard perimeter. A player-sized moving capsule traverses the upper road, central road, temple stairs both ways, west stairs, east temple stairs, bridge and complete railway/tunnel. Spawn grounding, camera switching and return to the main menu are also checked. These are checks of the sampled routes, not a claim that every bank or arbitrary shortcut can be walked.

Rendered previews: [overview](previews/hill_overview.png), [plan](previews/hill_plan.png), [elevation](previews/hill_elevation.png).
