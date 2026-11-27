"""Render the Godot-exported before/after poses, so validation includes round-trip."""
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=str(ROOT / '.godot/uppercut_comparison.glb'))
rig = next(o for o in scene.objects if o.type == 'ARMATURE')
for track in rig.animation_data.nla_tracks:
    track.mute = True
scene.render.engine = 'CYCLES'
scene.cycles.samples = 16
scene.render.resolution_x = 440
scene.render.resolution_y = 540
scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new('World')
scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs[0].default_value = (0.15,0.18,0.22,1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value = 0.7
bpy.ops.mesh.primitive_plane_add(size=200)
floor = bpy.context.object
material = bpy.data.materials.new('Floor')
material.diffuse_color = (0.08,0.10,0.14,1)
floor.data.materials.append(material)
bpy.ops.object.light_add(type='AREA',location=(2,-3,5))
bpy.context.object.data.energy = 650
bpy.context.object.data.size = 4
bpy.ops.object.camera_add(location=(0,-4.5,1.2))
camera = bpy.context.object
camera.rotation_euler = (Vector((0,0,1.05))-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.type = 'ORTHO'
camera.data.ortho_scale = 2.1
scene.camera = camera
for variant in ['original','central']:
    rig.animation_data.action = next(a for a in bpy.data.actions if a.name == f'uppercut_{variant}_main')
    for frame in [32,33,34,35,36,44]:
        scene.frame_set(frame)
        scene.render.filepath = str(ROOT / f'.godot/uppercut_{variant}_{frame}.png')
        bpy.ops.render.render(write_still=True)
print('UPPERCUT_RENDER_OK',flush=True)
