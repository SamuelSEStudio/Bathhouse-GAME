"""Explicit terrace/road/stair grading for the annotated hillside prototype.

No search-based rerouting: source road and building footprints are authoritative.
Editable design values live in Resources/LevelLayouts/hill_grading.json.
"""
import json
import math
from pathlib import Path
import numpy as np


def smooth(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def polygon_distance(p, poly):
    """Signed distance, negative inside a polygon (vectorized)."""
    inside = np.zeros(p.shape[:-1], dtype=bool)
    distance = np.full(p.shape[:-1], np.inf)
    for a, b in zip(poly, np.roll(poly, -1, axis=0)):
        d = b-a
        t = np.clip(np.sum((p-a)*d, axis=-1)/max(np.dot(d,d), 1e-10), 0, 1)
        distance = np.minimum(distance, np.linalg.norm(p-a-t[...,None]*d, axis=-1))
        inside ^= ((a[1]>p[...,1]) != (b[1]>p[...,1])) & (p[...,0] < (b[0]-a[0])*(p[...,1]-a[1])/(b[1]-a[1]+1e-20)+a[0])
    return np.where(inside, -distance, distance)


def hull(points):
    points = sorted(set(map(tuple, points)))
    def cross(o,a,b): return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
    lo=[]; hi=[]
    for p in points:
        while len(lo)>=2 and cross(lo[-2],lo[-1],p)<=0: lo.pop()
        lo.append(p)
    for p in reversed(points):
        while len(hi)>=2 and cross(hi[-2],hi[-1],p)<=0: hi.pop()
        hi.append(p)
    return np.array(lo[:-1]+hi[:-1])


def grade(nodes, topo, original_plan, root):
    config = json.loads((root/'Resources/LevelLayouts/hill_grading.json').read_text())
    settings = config['grading']; rail = config['rail']; spacing = settings['sample_spacing']
    xs=np.array(topo['xs']); zs=np.array(topo['zs']); grid=topo['grid']
    heights=np.array(topo['heights'],dtype=float)
    xx,zz=np.meshgrid(xs,zs); terrain=np.stack((xx,zz),axis=-1)
    def sample(p):
        p=np.asarray(p);u=np.clip((p[...,0]-xs[0])/grid,0,len(xs)-1.00001);v=np.clip((p[...,1]-zs[0])/grid,0,len(zs)-1.00001)
        ix=u.astype(int);iz=v.astype(int);fx=u-ix;fz=v-iz
        a=heights[iz,ix];b=heights[iz,ix+1];c=heights[iz+1,ix];d=heights[iz+1,ix+1]
        return np.where(fx+fz<=1,a+(b-a)*fx+(c-a)*fz,d+(c-d)*(1-fx)+(b-d)*(1-fz))
    # Preserve broad silhouette, but replace noisy hillsides with wide benches.
    step=6.0; band=np.floor(heights/step); remainder=heights/step-band
    heights[:]=step*(band+smooth((remainder-.25)/.5))
    houses=[n for n in nodes if n['parent']=='Buildings']
    by_name={n['name']:n for n in houses}
    def corners(n):
        return np.array([n['pos'][[0,2]]+n['basis'][[0,2],0]*x*n['size'][0]/2+n['basis'][[0,2],2]*z*n['size'][2]/2 for x,z in [(-1,-1),(1,-1),(1,1),(-1,1)]])
    bases={n['name']:float(np.max(sample(corners(n)))) for n in houses}
    terrace_data=[]
    # The rail cutting sits within the terraced eastern mountain, not on top.
    mountain=np.array([[110,-216],[174,-216],[181,-150],[177,-65],[165,-20],[120,-25],[114,-104]])
    md=polygon_distance(terrain,mountain)
    mountain_h=22+6*smooth((-zz-105)/15)+6*smooth((-zz-174)/15)
    weight=1-smooth(np.maximum(md,0)/10)
    heights[:]=heights*(1-weight)+mountain_h*weight
    for region in config['terraces']:
        poly=hull(np.concatenate([corners(by_name[name]) for name in region['buildings']]))
        distance=polygon_distance(terrain,poly)
        weight=1-smooth((distance-settings['building_apron'])/settings['bank_run'])
        heights[:]=heights*(1-weight)+region['height']*weight
        for name in region['buildings']:bases[name]=region['height']
        terrace_data.append(dict(name=region['name'],height=region['height'],polygon=poly.tolist()))
    # Prepare unchanged source footprints and explicit longitudinal design levels.
    routes=[]
    for n in nodes:
        if n['parent'] not in ('Roads','Paths'):continue
        number=n['name'].replace('CSGBox3D','')
        if n['parent']=='Roads' and number in ('77','104'):continue
        kind='road' if n['parent']=='Roads' else 'path'
        if n['parent']=='Roads' and number=='102':kind='bridge'
        length=float(n['size'][2]);width=float(n['size'][0])
        a,b=original_plan(n,0,np.array([-length/2,length/2])); delta=b-a;length=float(np.linalg.norm(delta)); direction=delta/length
        levels=config['road_end_heights' if n['parent']=='Roads' else 'path_end_heights'][number]
        routes.append(dict(name=n['parent']+'_'+n['name'],source_path=n['parent']+'/'+n['name'],kind=kind,width=width,a=a,b=b,length=length,direction=direction,n=n,levels=levels,knots=[],stair=kind=='path' and int(number or 0) in config['stair_paths'],plaza=kind=='path' and number in ('90','66','24')))
    def project(r,p):return float(np.dot(p-r['a'],r['direction']))
    def level(r,s):return float(np.interp(s,[0,r['length']],r['levels']))
    # Junctions are shared level pads, not independently draped overlapping roads.
    junctions=[]
    def add_join(p, members):
        for j in junctions:
            if np.linalg.norm(j['p']-p)<5.0 and any(i in j['ids'] for i in members):
                j['ids'].update(members);return
        junctions.append(dict(p=np.array(p),ids=set(members)))
    for i,r in enumerate(routes):
        for k in range(i):
            q=routes[k]
            if r['plaza'] or q['plaza']:
                plaza,other=(r,q) if r['plaza'] else (q,r)
                pn=plaza['n'];poly=np.array([original_plan(pn,x,z) for x,z in [(-pn['size'][0]/2,-pn['size'][2]/2),(pn['size'][0]/2,-pn['size'][2]/2),(pn['size'][0]/2,pn['size'][2]/2),(-pn['size'][0]/2,pn['size'][2]/2)]])
                for p in [other['a'],other['b']]:
                    if polygon_distance(p,poly)<other['width']/2+.8:add_join(p,[i,k])
                continue
            matrix=np.stack((r['direction'],-q['direction']),axis=1)
            if abs(np.linalg.det(matrix))>.08:
                s,t=np.linalg.solve(matrix,q['a']-r['a'])
                if -2<=s<=r['length']+2 and -2<=t<=q['length']+2:
                    add_join(r['a']+r['direction']*s,[i,k]);continue
            for other,host in [(r,q),(q,r)]:
                for p in [other['a'],other['b']]:
                    t=np.clip(project(host,p),0,host['length']);near=host['a']+host['direction']*t
                    if np.linalg.norm(p-near)<min(4.5,(other['width']+host['width'])/2):add_join((p+near)/2,[i,k])
    for jid,j in enumerate(junctions):
        priority=[routes[i] for i in j['ids'] if routes[i]['kind'] in ('road','bridge') or routes[i]['plaza']]
        if not priority:priority=[routes[i] for i in j['ids']]
        j['height']=float(np.mean([level(r,project(r,j['p'])) for r in priority]))
        if any(r['plaza'] for r in priority):j['height']=next(r['levels'][0] for r in priority if r['plaza'])
        for i in j['ids']:
            r=routes[i];s=np.clip(project(r,j['p']),0,r['length'])
            radius=1.0
            scan=np.linspace(0,r['length'],math.ceil(r['length']/.25)+1)
            centers=r['a']+scan[:,None]*r['direction']
            for k in j['ids']:
                if k==i:continue
                q=routes[k];qn=q['n']
                poly=np.array([original_plan(qn,x,z) for x,z in [(-qn['size'][0]/2,-qn['size'][2]/2),(qn['size'][0]/2,-qn['size'][2]/2),(qn['size'][0]/2,qn['size'][2]/2),(-qn['size'][0]/2,qn['size'][2]/2)]])
                overlap=scan[polygon_distance(centers,poly)<.5]
                if len(overlap):radius=max(radius,float(np.max(np.abs(overlap-s)))+.3)
            r['knots'].append([float(s),jid,radius])
    # Railway replaces only the two old rail guides: tangent quadratic bend.
    source_rail=[n for n in nodes if n['parent']=='Roads' and n['name'] in ('CSGBox3D77','CSGBox3D104')]
    diagonal=next(n for n in source_rail if n['name']=='CSGBox3D77');straight=next(n for n in source_rail if n['name']=='CSGBox3D104')
    start,end_diag=original_plan(diagonal,0,np.array([-diagonal['size'][2]/2,diagonal['size'][2]/2]));north,south=original_plan(straight,0,np.array([-straight['size'][2]/2,straight['size'][2]/2]))
    d=(end_diag-start)/np.linalg.norm(end_diag-start);up=np.array([0.,-1.]);join=np.array([south[0],start[1]+(south[0]-start[0])*d[1]/d[0]])
    before=join-d*rail['curve_trim'];after=join+up*rail['curve_trim'];north[1]=rail.get('end_z',rail['tunnel_z']-rail['tunnel_length'])
    line1=np.linspace(start,before,math.ceil(np.linalg.norm(before-start)/spacing)+1)
    t=np.linspace(0,1,math.ceil(rail['curve_trim']*2/spacing)+1)[:,None]
    curve=(1-t)**2*before+2*t*(1-t)*join+t*t*after
    line2=np.linspace(after,north,math.ceil(np.linalg.norm(north-after)/spacing)+1)
    rail_plan=np.concatenate((line1[:-1],curve[:-1],line2));rail_s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(rail_plan,axis=0),axis=1))]
    rail_y=rail['start_height']+(rail['level']-rail['start_height'])*smooth(rail_s/rail['climb_length'])
    # Pin road level crossings to the railway. The raised bridge is excluded.
    for r in routes:
        if r['kind']!='road' or min(r['a'][1],r['b'][1])<30:continue
        for p,y in zip(rail_plan[::2],rail_y[::2]):
            s=project(r,p);near=r['a']+r['direction']*s
            if 0<=s<=r['length'] and np.linalg.norm(p-near)<.8:
                r['knots'].append([s,len(junctions),rail['width']/2+1])
                junctions.append(dict(p=p,ids=set(),height=float(y),fixed=True));break
    # Solve shared junction elevations together. A road must not gain a sudden
    # steep kink just because two adjoining street rectangles are short.
    parents=list(range(len(junctions)))
    def find(i):
        while parents[i]!=i:
            parents[i]=parents[parents[i]];i=parents[i]
        return i
    for r in routes:
        knots=sorted(r['knots'])
        for a,b in zip(knots,knots[1:]):
            if b[0]-b[2] <= a[0]+a[2]+.75:
                parents[find(b[1])]=find(a[1])
    groups={}
    for i,j in enumerate(junctions):groups.setdefault(find(i),[]).append(i)
    levels={};fixed=set()
    for key,ids in groups.items():
        pinned=[junctions[i]['height'] for i in ids if junctions[i].get('fixed') or any(routes[k]['plaza'] for k in junctions[i]['ids'])]
        levels[key]=float(np.mean(pinned or [junctions[i]['height'] for i in ids]))
        if pinned:fixed.add(key)
    spans=[]
    for r in routes:
        sections=[]
        for s,jid,rad in sorted(r['knots']):
            key=find(jid);lo=max(0,s-rad);hi=min(r['length'],s+rad)
            if sections and sections[-1][2]==key:sections[-1][1]=hi
            else:sections.append([lo,hi,key])
        if not sections:
            for s,h in zip([0,r['length']],r['levels']):
                key=len(junctions)+len(levels);levels[key]=h;sections.append([s,s,key])
        else:
            if sections[0][0]>6:
                key=len(junctions)+len(levels);levels[key]=r['levels'][0];sections.insert(0,[0,0,key])
            else:sections[0][0]=0
            if r['length']-sections[-1][1]>6:
                key=len(junctions)+len(levels);levels[key]=r['levels'][1];sections.append([r['length'],r['length'],key])
            else:sections[-1][1]=r['length']
        r['sections']=sections
        for a,b in zip(sections,sections[1:]):
            max_grade=settings.get('stair_max_grade',.60) if r['stair'] else (settings['road_max_grade'] if r['kind'] in ('road','bridge') else settings.get('path_max_grade',.36))
            spans.append((a[2],b[2],max(0,b[0]-a[1])*max_grade*.88))
    for iteration in range(250):
        maximum=0
        for a,b,limit in spans:
            diff=levels[b]-levels[a];excess=abs(diff)-limit
            if excess<=1e-7:continue
            maximum=max(maximum,excess);sign=1 if diff>0 else -1
            if a in fixed and b in fixed:continue
            if a in fixed:levels[b]-=sign*excess
            elif b in fixed:levels[a]+=sign*excess
            else:levels[a]+=sign*excess/2;levels[b]-=sign*excess/2
        if maximum<1e-6:break
    for i,j in enumerate(junctions):j['height']=levels[find(i)]
    def make_profile(r):
        xp=[];yp=[]
        for lo,hi,key in r['sections']:
            for s in [lo,hi]:
                if xp and s<=xp[-1]+.0001:continue
                xp.append(s);yp.append(levels[key])
        if r['stair']:
            stair_x=[xp[0]];stair_y=[yp[0]]
            for a,b,ya,yb in zip(xp[:-1],xp[1:],yp[:-1],yp[1:]):
                flights=max(1,math.ceil(abs(yb-ya)/2.5))
                landing=settings['stair_landing_length']
                if b-a<flights*3:flights=1
                run=(b-a-(flights-1)*landing)/flights
                for flight in range(flights):
                    end=a+flight*(run+landing)+run
                    h=ya+(yb-ya)*(flight+1)/flights
                    stair_x.append(end);stair_y.append(h)
                    if flight<flights-1:stair_x.append(end+landing);stair_y.append(h)
            xp,yp=stair_x,stair_y
        r['profile_x']=np.array(xp);r['profile_y']=np.array(yp)
    def evaluate(r,s):
        xp=r['profile_x'];yp=r['profile_y'];indices=np.clip(np.searchsorted(xp,s,side='right')-1,0,len(xp)-2)
        t=np.clip((s-xp[indices])/np.maximum(.001,xp[indices+1]-xp[indices]),0,1)
        # Near-linear roads with short vertical easements, instead of hummocks.
        ease=.12
        factor=np.where(t<ease,t*t/(2*ease),np.where(t>1-ease,(1-ease)-(1-t)**2/(2*ease),t-ease/2))/(1-ease)
        return yp[indices]+(yp[indices+1]-yp[indices])*factor
    for r in routes:make_profile(r)
    # Level building plots keep their original plan orientation and are filled
    # right up to the light shell base, not capped with floating foundations.
    for n in houses:
        dist=polygon_distance(terrain,corners(n));w=1-smooth((dist-.8)/3)
        heights[:]=heights*(1-w)+bases[n['name']]*w
    # Grade terrain shoulders to the complete width of each route. Raised
    # bridge decks don't fill the underpass. Railway is cut last into the bank.
    ordered=sorted(routes,key=lambda r:0 if r['kind']=='path' else 1)
    for r in ordered:
        if r['plaza']:
            n=r['n'];poly=np.array([original_plan(n,x,z) for x,z in [(-n['size'][0]/2,-n['size'][2]/2),(n['size'][0]/2,-n['size'][2]/2),(n['size'][0]/2,n['size'][2]/2),(-n['size'][0]/2,n['size'][2]/2)]])
            distance=polygon_distance(terrain,poly);target=r['levels'][0]
        else:
            s=np.sum((terrain-r['a'])*r['direction'],axis=-1);t=np.clip(s,0,r['length']);nearest=r['a']+t[...,None]*r['direction'];distance=np.linalg.norm(terrain-nearest,axis=-1)-r['width']/2;target=evaluate(r,t)
        w=1-smooth((distance-.9)/settings['bank_run'])
        if r['kind']=='bridge':w*=((xx<96)|(xx>114))
        heights[:]=heights*(1-w)+(target-.12)*w
    rail_dist=np.full(xx.shape,np.inf);rail_target=np.zeros(xx.shape)
    for p,y in zip(rail_plan[::2],rail_y[::2]):
        dist=np.linalg.norm(terrain-p,axis=-1);mask=dist<rail_dist;rail_target[mask]=y;rail_dist=np.minimum(rail_dist,dist)
    # Bank is deliberately battered, with ~6m horizontal run beside the cutting.
    w=1-smooth((rail_dist-rail['width']/2-1)/6)
    heights[:]=heights*(1-w)+(rail_target-.14)*w
    # Keep terrain below walk meshes even at junction triangulation boundaries.
    # Detailed walkway collision supplies the designed profile above this mesh.
    for r in ordered:
        if r['kind']=='bridge' or r['plaza']:continue
        s=np.sum((terrain-r['a'])*r['direction'],axis=-1);t=np.clip(s,0,r['length']);near=r['a']+t[...,None]*r['direction'];dist=np.linalg.norm(terrain-near,axis=-1)
        mask=dist<r['width']/2+1.1
        heights[mask]=np.minimum(heights[mask],evaluate(r,t[mask])-.18)
    # Re-establish level lots after grading road shoulders. Shoulder grading
    # must not cut through a building plot or bury a downhill shell corner.
    for n in houses:
        distance=polygon_distance(terrain,corners(n))
        w=1-smooth((distance-1.6)/2.4)
        heights[:]=heights*(1-w)+bases[n['name']]*w
    for r in ordered:
        if r['kind']=='bridge':continue
        s=np.sum((terrain-r['a'])*r['direction'],axis=-1);t=np.clip(s,0,r['length']);near=r['a']+t[...,None]*r['direction'];dist=np.linalg.norm(terrain-near,axis=-1)
        if r['plaza']:
            n=r['n'];poly=np.array([original_plan(n,x,z) for x,z in [(-n['size'][0]/2,-n['size'][2]/2),(n['size'][0]/2,-n['size'][2]/2),(n['size'][0]/2,n['size'][2]/2),(-n['size'][0]/2,n['size'][2]/2)]])
            mask=polygon_distance(terrain,poly)<1.1
            heights[mask]=np.minimum(heights[mask],r['levels'][0]-.18)
        else:
            mask=dist<r['width']/2+1.1
            heights[mask]=np.minimum(heights[mask],evaluate(r,t[mask])-.18)
    output=[];stairs=[]
    for r in routes:
        along=np.linspace(0,r['length'],math.ceil(r['length']/spacing)+1)
        y=evaluate(r,along)+.04
        p=r['a']+along[:,None]*r['direction']
        cross=r['n']['basis'][[0,2],0]
        rows=[]
        for offset in np.linspace(-r['width']/2,r['width']/2,max(2,math.ceil(r['width']/spacing))+1):
            q=p+offset*cross;rows.append(np.column_stack((q[:,0],y,q[:,1])).tolist())
        entry=dict(name=r['name'],source_path=r['source_path'],kind=r['kind'],width=r['width'],points=np.column_stack((p[:,0],y,p[:,1])).tolist(),rows=rows,stairs=r['stair'],profile=list(zip(r['profile_x'].tolist(),r['profile_y'].tolist())))
        if r['plaza']:
            # These wide surfaces are level forecourts, not long road segments.
            for row in entry['rows']:
                for point in row:point[1]=r['levels'][0]+.04
            for point in entry['points']:point[1]=r['levels'][0]+.04
        if r['name']=='Paths_CSGBox3D90':
            n=r['n'];perimeter=[]
            corners_local=[(-n['size'][0]/2+1.5,-n['size'][2]/2+1.5),(n['size'][0]/2-1.5,-n['size'][2]/2+1.5),(n['size'][0]/2-1.5,n['size'][2]/2-1.5),(-n['size'][0]/2+1.5,n['size'][2]/2-1.5)]
            for a,b in zip(corners_local,corners_local[1:]+corners_local[:1]):
                local=np.linspace(a,b,math.ceil(math.dist(a,b)/spacing)+1);q=original_plan(n,local[:,0],local[:,1]);perimeter.extend(np.column_stack((q[:,0],np.full(len(q),34.04),q[:,1])).tolist())
            entry['walk_samples']=perimeter
        if r['stair']:
            for a,b,ya,yb in zip(r['profile_x'][:-1],r['profile_x'][1:],r['profile_y'][:-1],r['profile_y'][1:]):
                rise=abs(yb-ya)
                if rise<.25 or b-a<1:continue
                # Landing each <=2.5m rise, level treads; hidden smooth collision
                # keeps the existing controller usable without global changes.
                count=max(2,math.ceil(rise/settings['stair_riser']))
                for i in range(count):
                    sa=a+(b-a)*i/count;sb=a+(b-a)*(i+1)/count;mid=(sa+sb)/2
                    py=float(evaluate(r,np.array([mid]))[0])+.045
                    pos=r['a']+mid*r['direction']
                    stairs.append(dict(route=r['name'],pos=[float(pos[0]),py-.075,float(pos[1])],size=[r['width'],.15,(b-a)/count+.012],yaw=math.atan2(r['direction'][0],r['direction'][1])))
        output.append(entry)
    tangent=np.gradient(rail_plan,axis=0);tangent/=np.linalg.norm(tangent,axis=1)[:,None];normal=np.stack((-tangent[:,1],tangent[:,0]),axis=-1)
    rail_rows=[]
    for offset in np.linspace(-rail['width']/2,rail['width']/2,23):
        p=rail_plan+normal*offset;rail_rows.append(np.column_stack((p[:,0],rail_y+.04,p[:,1])).tolist())
    output.append(dict(name='Railway_CurvedAlignment',kind='rail',width=rail['width'],points=np.column_stack((rail_plan[:,0],rail_y+.04,rail_plan[:,1])).tolist(),rows=rail_rows,source_paths=['Roads/CSGBox3D77','Roads/CSGBox3D104'],stairs=False))
    buildings=[]
    for n in houses:
        base=bases[n['name']]
        buildings.append(dict(name=n['name'],source_path='Buildings/'+n['name'],pos=[float(n['pos'][0]),base+float(n['size'][1])/2,float(n['pos'][2])],size=n['size'].tolist(),basis=n['basis'].tolist(),yaw=math.atan2(-n['basis'][2,0],n['basis'][0,0]),base=base))
    return dict(grid=grid,xs=xs.tolist(),zs=zs.tolist(),heights=heights.tolist(),routes=output,buildings=buildings,relocated_buildings=[],terrace_regions=terrace_data,stairs=stairs,rail_design=rail,tunnel_x=float(north[0]),junctions=[dict(pos=j['p'].tolist(),height=j['height'],routes=[routes[i]['name'] for i in sorted(j['ids'])]) for j in junctions],layout_version=3)
