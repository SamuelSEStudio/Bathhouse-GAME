"""Convert the two supplied Muaythai archives without modifying their source bytes.
Run with Blender --background --factory-startup --python tools/animation/convert_muay_thai.py.
"""
import hashlib
import json
from pathlib import Path
import struct
import argparse
import sys
import zipfile
import bpy

ROOT = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument('--archive', help='One additional source archive, relative to the project')
parser.add_argument('--output-subdir', default='', help='Optional new folder beneath Muaythai/GLB')
parser.add_argument('--report', default='docs/muay_thai_conversion.json')
args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
OUTPUT = ROOT / 'Assets/Anims/Muaythai/GLB' / args.output_subdir
INPUT = ROOT / '.godot/muay_thai_input'
OUTPUT.mkdir(parents=True, exist_ok=True)
INPUT.mkdir(parents=True, exist_ok=True)
reports = []
archives = []
archive_paths = [ROOT / args.archive] if args.archive else [ROOT / f'Assets/Anims/MuaythaiAnim ({batch}).zip' for batch in (1, 2)]
for archive_path in archive_paths:
    archives.append({'path': archive_path.relative_to(ROOT).as_posix(),
                     'sha256': hashlib.sha256(archive_path.read_bytes()).hexdigest()})
    with zipfile.ZipFile(archive_path) as archive:
        for entry in archive.infolist():
            if not entry.filename.lower().endswith('.fbx'):
                continue
            fbx = INPUT / archive_path.stem / entry.filename
            if not fbx.resolve().is_relative_to(INPUT.resolve()):
                raise ValueError(f'Unsafe archive entry: {entry.filename}')
            output = OUTPUT / (fbx.stem + '.glb')
            if output.exists():
                raise FileExistsError(f'Refusing to overwrite: {output}')
            fbx.parent.mkdir(parents=True, exist_ok=True)
            fbx.write_bytes(archive.read(entry))
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.fbx(filepath=str(fbx), use_anim=True,
                                     automatic_bone_orientation=False)
            rigs = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE']
            assert len(rigs) == 1, (fbx.name, len(rigs))
            rig = rigs[0]
            assert rig.animation_data and rig.animation_data.action
            action = rig.animation_data.action
            action.name = fbx.stem
            start, end = action.frame_range
            scene = bpy.context.scene
            scene.frame_start, scene.frame_end = int(start), int(end)
            scene.frame_set(int(start))
            bpy.ops.export_scene.gltf(
                filepath=str(output), export_format='GLB', export_animations=True,
                export_animation_mode='ACTIONS', export_force_sampling=True,
                export_frame_range=True, export_anim_slide_to_zero=True,
                export_skins=True, export_materials='NONE', export_cameras=False,
                export_lights=False)
            blob = output.read_bytes()
            assert blob[:4] == b'glTF' and struct.unpack_from('<I', blob, 8)[0] == len(blob)
            size = struct.unpack_from('<I', blob, 12)[0]
            gltf = json.loads(blob[20:20 + size])
            clips = gltf.get('animations', [])
            assert len(clips) == 1 and clips[0]['name'] == fbx.stem
            duration = max(gltf['accessors'][s['input']]['max'][0] for s in clips[0]['samplers'])
            expected = (end - start) / (scene.render.fps / scene.render.fps_base)
            assert abs(duration - expected) < 0.001, (duration, expected)
            reports.append({
                'archive': archives[-1]['path'], 'fbx': entry.filename,
                'fbx_sha256': hashlib.sha256(fbx.read_bytes()).hexdigest(),
                'glb': output.relative_to(ROOT).as_posix(),
                'glb_sha256': hashlib.sha256(blob).hexdigest(),
                'animation': fbx.stem, 'duration': duration,
                'frames': [start, end], 'fps': scene.render.fps / scene.render.fps_base,
                'bones': len(rig.data.bones), 'bone_names': [b.name for b in rig.data.bones],
                'channels': len(clips[0]['channels']),
            })
            print('MUAY_CONVERTED', fbx.stem, duration, 'seconds', flush=True)

assert len(reports) > 0
if not args.archive:
    assert len(reports) == 11, len(reports)
(ROOT / args.report).write_text(json.dumps({
    'archives': archives, 'blender_version': bpy.app.version_string,
    'source': 'User-supplied animation archives; existing source licensing applies.',
    'clips': reports,
}, indent=2) + '\n')
print('MUAY_CONVERSION_OK', len(reports), flush=True)
