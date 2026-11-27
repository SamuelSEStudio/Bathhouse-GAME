"""Design checks independent of Godot's runtime collision/plan checks."""
import json
from pathlib import Path
import numpy as np

root=Path(__file__).resolve().parents[2]
data=json.loads((root/'.godot/hill_layout.json').read_text())
controls=json.loads((root/'Resources/LevelLayouts/hill_grading.json').read_text())
failures=[]
stats={'max_cross_width_error':0.,'max_road_grade':0.,'max_stair_grade':0.,'stair_treads':len(data['stairs'])}
for r in data['routes']:
    rows=np.asarray(r['rows']);p=np.asarray(r['points'])
    cross=float(np.max(np.ptp(rows[:,:,1],axis=0)))
    stats['max_cross_width_error']=max(stats['max_cross_width_error'],cross)
    if cross>1e-7:failures.append(r['name']+' is not level across its width')
    distance=np.linalg.norm(np.diff(p[:,[0,2]],axis=0),axis=1)
    grade=float(np.max(np.abs(np.diff(p[:,1]))/distance))
    if r['kind'] in ('road','bridge'):
        stats['max_road_grade']=max(stats['max_road_grade'],grade)
        if grade>controls['grading']['road_max_grade']+.002:failures.append(r['name']+' exceeds road grade limit')
    elif r.get('stairs'):
        stats['max_stair_grade']=max(stats['max_stair_grade'],grade)
        if grade>.8:failures.append(r['name']+' exceeds player stair ramp slope')
    if r['kind']=='rail':
        if grade>.05:failures.append('Railway gradient exceeds 5%')
        if np.min(np.diff(p[:,1])) < -1e-7:failures.append('Railway dips along its uphill alignment')
        flat=p[p[:,2]<0,1]
        if np.ptp(flat)>1e-7:failures.append('Railway must stay level beside the raised road')
        tangent=np.diff(p[:,[0,2]],axis=0);tangent/=np.linalg.norm(tangent,axis=1)[:,None]
        angles=np.degrees(np.arccos(np.clip(np.sum(tangent[:-1]*tangent[1:],axis=1),-1,1)))
        stats['rail_max_turn_degrees']=float(max(angles))
        if max(angles)>2:failures.append('Railway bend has a sharp join')
        if min(p[:,2])>=controls['rail']['tunnel_z']-controls['rail']['tunnel_length']:
            failures.append('Railway must emerge beyond the far tunnel portal')
bridge=next(r for r in data['routes'] if r['kind']=='bridge')
clearance=min(p[1] for p in bridge['points'])-.5-controls['rail']['level']
stats['bridge_rail_clearance']=clearance
if clearance<5:failures.append('Insufficient rail clearance beneath bridge')
for entry in data['stairs']:
    if entry['size'][2]<.22:failures.append('Stair tread too short: '+entry['route'])
stats['failures']=failures
(root/'.godot/hill_grading_validation.json').write_text(json.dumps(stats,indent=2)+'\n')
print(json.dumps(stats,indent=2))
raise SystemExit(bool(failures))
