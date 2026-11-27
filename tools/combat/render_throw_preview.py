"""Inspect current paired pose timing/offsets with Blender, without opening a window."""
import json
import math
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 12
scene.render.resolution_x = 1600
scene.render.resolution_y = 520
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.fps = 30
scene.world = bpy.data.worlds.new('World')
scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs[0].default_value = (0.22, 0.25, 0.3, 1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value = 0.6

sources = []
for index in range(2):
    before = set(scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(ROOT / '.godot/throw_preview.glb'))
    nodes = set(scene.objects) - before
    rig = next(obj for obj in nodes if obj.type == 'ARMATURE')
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    sources.append((rig, [obj for obj in nodes if obj.type == 'MESH' and obj.find_armature() == rig], nodes))

for move in json.loads((ROOT / '.godot/throw_preview.json').read_text()):
    posed = []
    for column, sample in enumerate(move['samples']):
        for index, (rig, meshes, nodes) in enumerate(sources):
            name = move['victim' if index else 'attacker'].replace('/', '_') + '_main'
            rig.animation_data.action = next(action for action in bpy.data.actions if action.name == name)
            scene.frame_set(round(sample['time'] * 30))
            bpy.context.view_layer.update()
            for mesh in meshes:
                evaluated = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
                copy = bpy.data.objects.new('Pose', bpy.data.meshes.new_from_object(evaluated))
                scene.collection.objects.link(copy)
                copy.matrix_world = mesh.matrix_world.copy()
                # The preview rig faces Godot +Z (Blender -Y), just like gameplay.
                if index:
                    from mathutils import Matrix
                    copy.matrix_world = Matrix.Rotation(math.pi, 4, 'Z') @ copy.matrix_world
                copy.location += Vector((column * 3.5 + (sample['side'] if index else 0), -sample['forward'] if index else 0, 0))
                material = bpy.data.materials.new('Attacker' if index == 0 else 'Victim')
                material.diffuse_color = (0.08, 0.35, 0.8, 1) if index == 0 else (0.85, 0.18, 0.07, 1)
                copy.data.materials.clear()
                copy.data.materials.append(material)
                posed.append(copy)
    for _, _, nodes in sources:
        for obj in nodes:
            obj.hide_render = True
    bpy.ops.mesh.primitive_plane_add(size=100)
    floor = bpy.context.object
    material = bpy.data.materials.new('Floor')
    material.diffuse_color = (0.1, 0.12, 0.15, 1)
    floor.data.materials.append(material)
    bpy.ops.object.light_add(type='AREA', location=(4, -3, 7))
    light = bpy.context.object
    light.data.energy = 1800
    light.data.size = 10
    bpy.ops.object.camera_add(location=(7.7, -10, 6))
    camera = bpy.context.object
    camera.rotation_euler = (Vector((5.25, 0, 0.9)) - camera.location).to_track_quat('-Z', 'Y').to_euler()
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = 14
    scene.camera = camera
    scene.render.filepath = str(ROOT / ('.godot/' + move['attacker'].split('/')[1] + '_pair.png'))
    bpy.ops.render.render(write_still=True)
    for obj in posed + [floor, light, camera]:
        bpy.data.objects.remove(obj, do_unlink=True)
print('THROW_PREVIEW_RENDER_OK')
