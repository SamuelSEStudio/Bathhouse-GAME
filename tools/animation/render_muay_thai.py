"""Render start, most changed pose, and recovery from the Godot-exported thug rig."""
import json
import sys
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
IDLE_COMPARISON = '--idle-comparison' in sys.argv
FEET_COMPARISON = '--feet-comparison' in sys.argv
OUTPUT = ROOT / ('.godot/muay_thai_feet_previews' if FEET_COMPARISON else '.godot/muay_thai_idle_previews' if IDLE_COMPARISON else '.godot/muay_thai_previews')
OUTPUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=str(ROOT / ('.godot/muay_feet_comparison.glb' if FEET_COMPARISON else '.godot/muay_idle_comparison.glb' if IDLE_COMPARISON else '.godot/muay_thai_thug_preview.glb')))
rig = next(o for o in scene.objects if o.type == 'ARMATURE')
for track in rig.animation_data.nla_tracks:
    track.mute = True
scene.render.engine = 'CYCLES'
scene.cycles.samples = 12
scene.render.resolution_x = 360
scene.render.resolution_y = 400
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.world = bpy.data.worlds.new('PreviewWorld')
scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs[0].default_value = (0.18, 0.20, 0.25, 1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value = 0.6
bpy.ops.mesh.primitive_plane_add(size=100)
floor = bpy.context.object
material = bpy.data.materials.new('Floor')
material.diffuse_color = (0.10, 0.12, 0.16, 1)
floor.data.materials.append(material)
bpy.ops.object.light_add(type='AREA', location=(2, -3, 5))
bpy.context.object.data.energy = 650
bpy.context.object.data.size = 4
bpy.ops.object.camera_add(location=(3.2, -4.5, 2.3))
camera = bpy.context.object
camera.rotation_euler = (Vector((0, 0, 0.95)) - camera.location).to_track_quat('-Z', 'Y').to_euler()
camera.data.type = 'ORTHO'
camera.data.ortho_scale = 2.8
if FEET_COMPARISON:
    camera.location = (2.7, -4.5, 1.1)
    camera.rotation_euler = (Vector((0, 0, 0.25)) - camera.location).to_track_quat('-Z', 'Y').to_euler()
    camera.data.ortho_scale = 0.95
scene.camera = camera
report = {'clips': [
    {'clip': action.name.removeprefix('muay_thai_').removesuffix('_main'),
     'duration': float(action.frame_range[1] - action.frame_range[0]) / 30}
    for action in bpy.data.actions
    if action.name.startswith('muay_thai_') and action.name.endswith('_main')
]}
poses = []
for clip in report['clips']:
    name = clip['clip']
    action = next(a for a in bpy.data.actions if a.name == f'muay_thai_{name}_main')
    rig.animation_data.action = action
    scene.frame_set(0)
    bones = [rig.pose.bones['mixamorig_' + b] for b in ['LeftHand', 'RightHand', 'LeftFoot', 'RightFoot', 'Head']]
    initial = [(rig.matrix_world @ b.head).copy() for b in bones]
    peak, biggest_change = 0, -1
    for frame in range(round(clip['duration'] * 30) + 1):
        scene.frame_set(frame)
        change = sum(((rig.matrix_world @ b.head) - start).length_squared for b, start in zip(bones, initial))
        if change > biggest_change:
            peak, biggest_change = frame, change
    for label, frame in [('start', 0), ('peak', peak), ('end', round(clip['duration'] * 30))]:
        scene.frame_set(frame)
        scene.render.filepath = str(OUTPUT / f'{name}_{label}.png')
        bpy.ops.render.render(write_still=True)
    poses.append({'clip': name, 'peak_seconds': peak / 30, 'duration': clip['duration']})
    print('MUAY_RENDERED', name, flush=True)
(OUTPUT / 'poses.json').write_text(json.dumps(poses, indent=2))
print('MUAY_RENDER_OK', len(poses), flush=True)
