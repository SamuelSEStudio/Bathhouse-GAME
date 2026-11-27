"""Render the exported validation model with Blender in background mode."""
import bpy
import math
import sys
import json
from pathlib import Path
from mathutils import Vector

project = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
is_dodge_library = '--dodges' in sys.argv
bpy.ops.import_scene.gltf(filepath=str(project / ('.godot/dodge_preview.glb' if is_dodge_library else '.godot/leanback_preview.glb')))
scene = bpy.context.scene
scene.render.fps = 30
scene.render.engine = 'CYCLES'
scene.cycles.samples = 24
scene.render.resolution_x = 700
scene.render.resolution_y = 700
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.world = bpy.data.worlds.new('World')
scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs[0].default_value = (0.18, 0.20, 0.25, 1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value = 0.6
bpy.ops.mesh.primitive_plane_add(size=200)
plane = bpy.context.object
mat = bpy.data.materials.new('Floor')
mat.diffuse_color = (0.10, 0.12, 0.16, 1)
plane.data.materials.append(mat)
bpy.ops.object.light_add(type='AREA', location=(2, -3, 5))
bpy.context.object.data.energy = 600
bpy.context.object.data.shape = 'DISK'
bpy.context.object.data.size = 4
bpy.ops.object.camera_add(location=(3.2, -4.5, 2.3))
camera = bpy.context.object
camera.rotation_euler = (Vector((0, 0, 0.95)) - camera.location).to_track_quat('-Z', 'Y').to_euler()
camera.data.type = 'ORTHO'
camera.data.ortho_scale = 2.5
scene.camera = camera
for obj in scene.objects:
    if obj.type == 'ARMATURE':
        print('ARMATURE', obj.name, len(obj.data.bones), 'ACTION', obj.animation_data.action.name if obj.animation_data and obj.animation_data.action else None)
if is_dodge_library:
    armature = next(obj for obj in scene.objects if obj.type == 'ARMATURE')
    for track in armature.animation_data.nla_tracks:
        track.mute = True
    report = json.loads((project / 'docs/dodge_retarget_report.json').read_text())
    for clip in report['clips']:
        if '--batch-1022' in sys.argv and 'Actorcore-Blender-1022-193270' not in clip['source']:
            continue
        if '--heavy2-in-place-only' in sys.argv and clip['clip'] != 'heavy_attack2_460313_in_place':
            continue
        if '--batch-1021' in sys.argv and 'Actorcore-Blender-1021-114241' not in clip['source']:
            continue
        if '--batch-1017' in sys.argv and 'Actorcore-Blender-1017-055470' not in clip['source']:
            continue
        if '--heavy1-only' in sys.argv and clip['clip'] != 'heavy_attack1_460312':
            continue
        if '--batch-1016' in sys.argv and 'Actorcore-Blender-1016-082145' not in clip['source']:
            continue
        if '--in-place-only' in sys.argv and not clip['clip'].endswith('_in_place'):
            continue
        if '--actorcore-only' in sys.argv and 'Actorcore-Blender-1006-313338' not in clip['source']:
            continue
        action = next(a for a in bpy.data.actions if a.name == f"dodge_{clip['clip']}_main")
        armature.animation_data.action = action
        # Inspect anticipation, maximum head displacement, and recovery.
        start = Vector(clip['samples'][0]['head'])
        peak = max(clip['samples'], key=lambda s: (Vector(s['head']) - start).length)
        if '--in-place-only' in sys.argv or '--batch-1016' in sys.argv:
            # Sample the action rather than just the largest root/head translation.
            best_time, best_extension = 0.0, -1.0
            for frame in range(0, round(clip['duration'] * 30) + 1):
                scene.frame_set(frame)
                extension = max((armature.pose.bones[f'mixamorig_{side}Hand'].head - armature.pose.bones[f'mixamorig_{side}Shoulder'].head).length for side in ['Left', 'Right'])
                if extension > best_extension:
                    best_time, best_extension = frame / 30, extension
            peak = {'time': best_time}
        render_times = [('start', 0), ('peak', peak['time']), ('end', clip['duration'])]
        if '--batch-1017' in sys.argv or '--batch-1021' in sys.argv or '--batch-1022' in sys.argv:
            render_times = [(label, clip['duration'] * fraction) for label, fraction in [('start', 0), ('quarter', 0.25), ('mid', 0.5), ('threequarter', 0.75), ('end', 1)]]
        if '--batch-1021' in sys.argv and 'kick' in clip['clip']:
            best_frame, best_extension = 0, -1.0
            for frame in range(round(clip['duration'] * 30) + 1):
                scene.frame_set(frame)
                hip = armature.matrix_world @ armature.pose.bones['mixamorig_Hips'].head
                for side in ['Left', 'Right']:
                    foot = armature.matrix_world @ armature.pose.bones[f'mixamorig_{side}Foot'].head
                    extension = (foot.xy - hip.xy).length
                    if extension > best_extension:
                        best_frame, best_extension = frame, extension
            render_times.append(('strike', best_frame / 30))
        for label, time in render_times:
            scene.frame_set(round(time * 30))
            scene.render.filepath = str(project / f".godot/{clip['clip']}_{label}.png")
            bpy.ops.render.render(write_still=True)
        print('RENDERED_CLIP', clip['clip'], 'peak_time', peak['time'])
else:
    for frame in [1, 18, 35, 52, 68]:
        scene.frame_set(frame)
        scene.render.filepath = str(project / f'.godot/leanback_preview_{frame:02d}.png')
        bpy.ops.render.render(write_still=True)
        if frame == 18:
            bpy.data.images['Render Result'].save_render(str(project / 'docs/leanback_preview.png'))
print('RENDER_OK')
