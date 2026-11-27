"""Convert the user-supplied ActorCore FBXs with Blender 4.3, one GLB per clip.
Run: blender --background --factory-startup --python tools/animation/convert_actorcore_1022.py
The original archive is retained. Extracted inputs stay in the ignored .godot folder.
"""
import hashlib
import json
from pathlib import Path
import struct
import zipfile
import bpy

ROOT = Path(__file__).resolve().parents[2]
ARCHIVE = ROOT / 'Assets/Anims/Actorcore-Blender-1022-193270.zip'
INPUT = ROOT / '.godot/actorcore_1022_input'
OUTPUT = ROOT / 'Assets/Anims/Actorcore-Blender-1022-193270/GLB'
OUTPUT.mkdir(parents=True, exist_ok=True)
INPUT.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(ARCHIVE) as archive:
    for entry in archive.infolist():
        destination = (INPUT / entry.filename).resolve()
        if not destination.is_relative_to(INPUT.resolve()):
            raise ValueError(f'Archive path escapes extraction folder: {entry.filename}')
    # Only motion inputs are needed. The separate dummy actor has deeply nested textures.
    for entry in archive.infolist():
        if entry.filename.startswith('Motion/'):
            archive.extract(entry, INPUT)

reports = []
for fbx in sorted((INPUT / 'Motion').rglob('*.fbx')):
    output = OUTPUT / (fbx.stem + '.glb')
    if output.exists():
        raise FileExistsError(f'Refusing to overwrite an existing conversion: {output}')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(fbx), use_anim=True, automatic_bone_orientation=False)
    rigs = [obj for obj in bpy.context.scene.objects if obj.type == 'ARMATURE']
    assert len(rigs) == 1, (fbx.name, 'Expected one source armature', len(rigs))
    rig = rigs[0]
    assert rig.animation_data and rig.animation_data.action, (fbx.name, 'Missing action')
    action = rig.animation_data.action
    action.name = fbx.stem
    start, end = action.frame_range
    print("SOURCE_RANGE", fbx.name, start, end, "scene", bpy.context.scene.frame_start, bpy.context.scene.frame_end, "fps", bpy.context.scene.render.fps, flush=True)
    bpy.context.scene.frame_start = int(start)
    bpy.context.scene.frame_end = int(end)
    bpy.context.scene.frame_set(int(start))
    bpy.ops.export_scene.gltf(
        filepath=str(output), export_format='GLB', export_animations=True,
        export_animation_mode='ACTIONS', export_force_sampling=True,
        export_frame_range=True, export_anim_slide_to_zero=True,
        export_skins=True, export_materials='NONE', export_cameras=False,
        export_lights=False,
    )
    blob = output.read_bytes()
    assert blob[:4] == b'glTF' and struct.unpack_from('<I', blob, 8)[0] == len(blob)
    json_size = struct.unpack_from('<I', blob, 12)[0]
    gltf = json.loads(blob[20:20 + json_size])
    clips = gltf.get('animations', [])
    assert len(clips) == 1, (fbx.name, 'Expected one exported clip', [a['name'] for a in clips])
    assert clips[0]['name'] == fbx.stem
    report = {
        'fbx': fbx.relative_to(INPUT).as_posix(),
        'fbx_sha256': hashlib.sha256(fbx.read_bytes()).hexdigest(),
        'glb': output.relative_to(ROOT).as_posix(),
        'glb_sha256': hashlib.sha256(blob).hexdigest(),
        'animation': clips[0]['name'], 'bones': len(rig.data.bones),
        'channels': len(clips[0]['channels']), 'frames': [start, end],
        'fps': bpy.context.scene.render.fps / bpy.context.scene.render.fps_base,
        'bone_names': [bone.name for bone in rig.data.bones],
    }
    reports.append(report)
    print('CONVERTED', fbx.name, report['bones'], 'bones', report['channels'], 'channels', flush=True)

(ROOT / 'docs/actorcore_1022_conversion.json').write_text(json.dumps({
    'archive': ARCHIVE.relative_to(ROOT).as_posix(),
    'archive_sha256': hashlib.sha256(ARCHIVE.read_bytes()).hexdigest(),
    'blender_version': bpy.app.version_string, 'clips': reports,
}, indent=2) + '\n')
print('ACTORCORE_CONVERSION_OK', len(reports), flush=True)
