"""Local pedestrian clearance routing for the prototype bake (numpy only)."""
import heapq
import math
import numpy as np
from collections import deque

class Router:
    def __init__(self, buildings, height_fn):
        self.origin=np.array([-164.,-227.])
        self.step=1.
        self.xs=np.arange(-164.,182.,self.step)
        self.zs=np.arange(-227.,185.,self.step)
        x,z=np.meshgrid(self.xs,self.zs)
        self.points=np.stack((x,z),axis=-1)
        self.clearance=np.full(x.shape,1e6)
        self.h=height_fn(self.points)
        for b in buildings:
            axis=b['basis'][[0,2],0]; axis=axis/np.linalg.norm(axis)
            other=np.array([-axis[1],axis[0]])
            d=self.points-b['pos'][[0,2]]
            q=np.stack((abs(d@axis)-b['size'][0]/2-.5,abs(d@other)-b['size'][2]/2-.5),axis=-1)
            sdf=np.linalg.norm(np.maximum(q,0),axis=-1)+np.minimum(np.max(q,axis=-1),0)
            self.clearance=np.minimum(self.clearance,sdf)
        self.blocked=self.clearance<1.35
        # Ignore tiny enclosed pockets between overlapping source house shells.
        labels=np.full(x.shape,-1,dtype=np.int32)
        sizes=[]
        for sz,sx in zip(*np.where(~self.blocked)):
            if labels[sz,sx]>=0:continue
            label=len(sizes); count=0; queue=deque([(sz,sx)]); labels[sz,sx]=label
            while queue:
                cz,cx=queue.popleft();count+=1
                for dz,dx in [(0,1),(1,0),(0,-1),(-1,0)]:
                    nz,nx=cz+dz,cx+dx
                    if not (0<=nz<x.shape[0] and 0<=nx<x.shape[1]):continue
                    if labels[nz,nx]>=0 or self.blocked[nz,nx]:continue
                    if abs(self.h[nz,nx]-self.h[cz,cx])>.65:continue
                    labels[nz,nx]=label;queue.append((nz,nx))
            sizes.append(count)
        self.blocked|=labels!=int(np.argmax(sizes))

    def cell(self,p):
        x,z=np.rint((np.array(p)-self.origin)/self.step).astype(int)
        return (int(np.clip(z,0,len(self.zs)-1)),int(np.clip(x,0,len(self.xs)-1)))

    def point(self,c): return self.origin+np.array([c[1],c[0]])*self.step

    def snap(self,p):
        c=self.cell(p)
        if not self.blocked[c]: return c
        candidates=[]
        for z in range(max(0,c[0]-20),min(len(self.zs),c[0]+21)):
            for x in range(max(0,c[1]-20),min(len(self.xs),c[1]+21)):
                if not self.blocked[z,x]: candidates.append(((z-c[0])**2+(x-c[1])**2,(z,x)))
        return min(candidates)[1]

    def line_clear(self,a,b):
        ps=np.linspace(self.point(a),self.point(b),max(2,math.ceil(math.dist(a,b)*2)))
        cells=[self.cell(p) for p in ps]
        return all(not self.blocked[c] for c in cells)

    def connect(self,a,b):
        start=self.snap(a); end=self.snap(b)
        if self.line_clear(start,end):return [self.point(start),self.point(end)]
        queue=[(0.,start)]; cost={start:0.}; parents={}
        a=np.array(a); b=np.array(b); ab=b-a
        ab2=max(float(ab@ab),1e-8)
        delta=self.points-a
        t=np.clip(np.sum(delta*ab,axis=-1)/ab2,0,1)
        deviations=np.linalg.norm(delta-t[...,None]*ab,axis=-1)
        closed=set()
        while queue:
            _,cur=heapq.heappop(queue)
            if cur in closed:continue
            closed.add(cur)
            if cur==end: break
            for dz,dx in [(0,1),(1,0),(0,-1),(-1,0),(1,1),(1,-1),(-1,1),(-1,-1)]:
                nxt=(cur[0]+dz,cur[1]+dx)
                if not (0<=nxt[0]<len(self.zs) and 0<=nxt[1]<len(self.xs)):continue
                if self.blocked[nxt]:continue
                if dz and dx and (self.blocked[cur[0]+dz,cur[1]] or self.blocked[cur[0],cur[1]+dx]):continue
                length=math.hypot(dx,dz)
                grade=abs(self.h[nxt]-self.h[cur])/length
                if grade>.65:continue
                deviation=deviations[nxt]
                extra=length*(1+(deviation/8)**2+grade*2)
                newcost=cost[cur]+extra
                if newcost<cost.get(nxt,1e20):
                    cost[nxt]=newcost; parents[nxt]=cur
                    heapq.heappush(queue,(newcost+math.dist(nxt,end),nxt))
        if end not in parents: raise RuntimeError(f'No clearance route from {a} to {b}')
        cells=[end]
        while cells[-1]!=start:cells.append(parents[cells[-1]])
        cells.reverse()
        result=[cells[0]]; i=0
        while i<len(cells)-1:
            j=min(len(cells)-1,i+20)
            while j>i+1 and not self.line_clear(cells[i],cells[j]):j-=1
            result.append(cells[j]);i=j
        return [self.point(c) for c in result]

    def route(self,points):
        result=[]
        for a,b in zip(points[:-1],points[1:]):result.extend(self.connect(a,b)[:-1])
        result.append(self.point(self.snap(points[-1])))
        return result

    def widths(self,points,maximum):
        return np.array([min(maximum,max(2.5,2*(self.clearance[self.cell(p)]-.3))) for p in points])
