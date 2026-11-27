"""Grade the original street plan using the approved annotation controls.

Run with NumPy, then bake_hill_layout.gd in Godot. No automatic plan rerouting.
"""
import hashlib
import json
import math
import re
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'map hi;;.tscn'
TOPOGRAPHY = ROOT / 'Resources/LevelLayouts/hill_topography.json'
OUTPUT = ROOT / '.godot/hill_layout.json'
SPACING = .55

def read_boxes():
    nodes = []
    for match in re.finditer(r'\[node ([^\n]+)\]\n(.*?)(?=\n\[node |\Z)', SOURCE.read_text(), re.S):
        head, body = match.groups()
        props = dict(re.findall(r'(\w+)="([^"]+)"', head))
        if props.get('type') != 'CSGBox3D':
            continue
        vals = [float(v) for v in re.search(r'transform = Transform3D\(([^)]+)\)', body)[1].split(',')]
        size = [float(v) for v in re.search(r'size = Vector3\(([^)]+)\)', body)[1].split(',')]
        # Godot TEXT serializes basis ROW by ROW, unlike the Basis constructor.
        props.update(basis=np.array(vals[:9]).reshape(3,3), pos=np.array(vals[9:]), size=np.array(size))
        nodes.append(props)
    return nodes

topography = json.loads(TOPOGRAPHY.read_text())
xs = np.array(topography['xs'])
zs = np.array(topography['zs'])
heights = np.array(topography['heights'])
grid = topography['grid']

def height_at(p):
    p = np.asarray(p)
    u = np.clip((p[...,0]-xs[0])/grid,0,len(xs)-1.00001)
    v = np.clip((p[...,1]-zs[0])/grid,0,len(zs)-1.00001)
    ix = np.floor(u).astype(int); iz = np.floor(v).astype(int)
    fx = u-ix; fz = v-iz
    a = heights[iz,ix]; b = heights[iz,ix+1]
    c = heights[iz+1,ix]; d = heights[iz+1,ix+1]
    return np.where(fx+fz<=1,a+(b-a)*fx+(c-a)*fz,d+(c-d)*(1-fx)+(b-d)*(1-fz))

def original_plan(n, local_x, local_z):
    # Preserve even the small projected offsets of tilted source surfaces.
    return (n['pos'][[0,2]] + n['basis'][[0,2],1]*n['size'][1]/2
            +np.asarray(local_x)[...,None]*n['basis'][[0,2],0]
            +np.asarray(local_z)[...,None]*n['basis'][[0,2],2])

from hill_grading import grade

data = grade(read_boxes(), topography, original_plan, ROOT)
data['source_sha256'] = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
data['topography_sha256'] = hashlib.sha256(TOPOGRAPHY.read_bytes()).hexdigest()
data['grading_sha256'] = hashlib.sha256((ROOT/'Resources/LevelLayouts/hill_grading.json').read_bytes()).hexdigest()
OUTPUT.parent.mkdir(exist_ok=True)
OUTPUT.write_text(json.dumps(data,separators=(',',':')))
print(f"Graded {len(data['buildings'])} original building plots, {len(data['routes'])} routes and {len(data['stairs'])} stair treads")
