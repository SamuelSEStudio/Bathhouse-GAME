"""Bake a narrower right-hand arc on the already-retargeted player rig.

Input: .godot/uppercut_original.glb (exported by prepare_uppercut_edit.gd).
Output: tools/animation/uppercut_edit/ (original, editable Blender file, pose deltas).
The Godot apply script merges ONLY arm rotation tracks, preserving gameplay events.
Run with Blender 4.3 --background --python tools/animation/edit_uppercut.py.
"""
import json
import math
from pathlib import Path
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'tools/animation/uppercut_edit'
SIDEWAYS_REDUCTION = 0.75
OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=str(ROOT / '.godot/uppercut_original.glb'))
scene = bpy.context.scene
scene.render.fps = 30
rig = next(obj for obj in scene.objects if obj.type == 'ARMATURE')
for track in rig.animation_data.nla_tracks:
    track.mute = True
original = next(a for a in bpy.data.actions if 'forward_uppercut_r' in a.name)
original.name = 'uppercut_original'
original.use_fake_user = True
rig.animation_data.action = original
names = ['mixamorig_RightArm', 'mixamorig_RightForeArm', 'mixamorig_RightHand']
times = json.loads((OUT / 'input.json').read_text())['key_times']
# Blender world (X right, Z up) -> Godot world (X right, Y up).
to_godot = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))

def set_time(time):
    frame = time * 30
    scene.frame_set(math.floor(frame), subframe=frame - math.floor(frame))

def smooth(a, b, value):
    x = min(1, max(0, (value-a)/(b-a)))
    return x*x*(3-2*x)

def weight(time):
    # Full correction during contact; unchanged at the current playback boundaries.
    return smooth(0.78, 1.08, time) * (1-smooth(1.28, 1.52, time))

cache = []
for time in times:
    set_time(time)
    cache.append({
        'matrices': [(rig.matrix_world @ rig.pose.bones[name].matrix).copy() for name in names],
        'hip': (rig.matrix_world @ rig.pose.bones['mixamorig_Hips'].matrix).translation.copy(),
    })

corrected = original.copy()
corrected.name = 'uppercut_central'
corrected.use_fake_user = True
rig.animation_data.action = corrected
rows = []
max_error = 0
for time, source in zip(times, cache):
    set_time(time)
    matrices = source['matrices']
    shoulder, elbow, hand = [m.translation.copy() for m in matrices]
    target = hand.copy()
    target.x -= (hand.x - source['hip'].x) * SIDEWAYS_REDUCTION * weight(time)
    delta = target - hand
    if weight(time) > 1e-8:
        upper_length = (elbow-shoulder).length
        lower_length = (hand-elbow).length
        reach = (target-shoulder).length
        assert abs(upper_length-lower_length)+1e-5 < reach < upper_length+lower_length-1e-5, (time, 'Unreachable target', reach)
        axis = (target-shoulder).normalized()
        along = (upper_length**2-lower_length**2+reach**2)/(2*reach)
        # Keep the original bend side, with the elbow following the inward shift.
        guide = elbow + delta*0.55 - shoulder
        pole = guide - axis*guide.dot(axis)
        assert pole.length > 1e-5, (time, 'Ambiguous elbow plane')
        new_elbow = shoulder + axis*along + pole.normalized()*math.sqrt(max(0, upper_length**2-along**2))
        rotations = [
            (elbow-shoulder).rotation_difference(new_elbow-shoulder) @ matrices[0].to_quaternion(),
            (hand-elbow).rotation_difference(target-new_elbow) @ matrices[1].to_quaternion(),
            matrices[2].to_quaternion(),  # Preserve fist orientation.
        ]
        for name, matrix, pos, rotation in zip(names, matrices, [shoulder, new_elbow, target], rotations):
            bone = rig.pose.bones[name]
            bone.rotation_mode = 'QUATERNION'
            bone.matrix = rig.matrix_world.inverted() @ Matrix.LocRotScale(pos, rotation, matrix.to_scale())
            bpy.context.view_layer.update()
            bone.keyframe_insert('rotation_quaternion', frame=time*30, group=name)
    bpy.context.view_layer.update()
    actual = (rig.matrix_world @ rig.pose.bones[names[2]].matrix).translation
    error = (actual-target).length
    max_error = max(max_error, error)
    assert error < 0.0001, (time, 'IK target error', error)
    row = {'time': time, 'weight': weight(time), 'rotations': {}}
    for name, before in zip(names, matrices):
        after = rig.matrix_world @ rig.pose.bones[name].matrix
        rotation_delta = after.to_quaternion().to_matrix() @ before.to_quaternion().to_matrix().transposed()
        q = (to_godot @ rotation_delta @ to_godot.transposed()).to_quaternion()
        row['rotations'][name] = [q.x, q.y, q.z, q.w]
    row['before_hand'] = list(to_godot @ hand)
    row['after_hand'] = list(to_godot @ actual)
    rows.append(row)

for curve in corrected.fcurves:
    if any(name in curve.data_path for name in names):
        for key in curve.keyframe_points:
            key.interpolation = 'LINEAR'
scene.frame_start = 0
scene.frame_end = math.ceil(times[-1]*30)
set_time(1.1333333333)
(OUT / 'correction.json').write_text(json.dumps({
    'clip': 'forward_uppercut_r', 'sideways_reduction': SIDEWAYS_REDUCTION,
    'envelope_seconds': [0.78, 1.08, 1.28, 1.52],
    'blender_version': bpy.app.version_string, 'max_ik_error_m': max_error,
    'samples': rows,
}, indent=2)+'\n')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / 'uppercut_edit.blend'))
print('UPPERCUT_BLENDER_EDIT_OK', len(rows), 'samples, max error', max_error, flush=True)
