"""Build a separate strand groom in Blender without changing Free3's original mesh."""
from pathlib import Path
from math import sin, cos, pi, sqrt
import bmesh
import heapq
from random import Random
import bpy
import numpy as np
from mathutils import Vector

out = Path(__file__).resolve().parents[1]/".local/world"
rng = Random(7119)
original = bpy.data.objects["Hair"]
original.hide_render = True
original.hide_set(True)
rig = next(o for o in bpy.context.scene.objects if o.type=="ARMATURE")
curve = bpy.data.curves.new("Chestnut strands","CURVE")
curve.dimensions = "3D"
curve.bevel_depth = .00051
curve.bevel_resolution = 0
groom = bpy.data.objects.new("Liya • individual strands",curve)
bpy.context.collection.objects.link(groom)
curve.materials.append(original.data.materials[0])
# Trace each source lock without editing its mesh. Geodesic distance works even
# where the parting folds over the top of the head.
bm=bmesh.new()
bm.from_mesh(original.data)
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001)
bm.verts.index_update()
seen:set = set()
guides:list = []
for seed in bm.verts:
    if seed in seen:
        continue
    todo=[seed]
    island=[]
    while todo:
        v=todo.pop()
        if v in seen:
            continue
        seen.add(v)
        island.append(v)
        todo.extend(e.other_vert(v) for e in v.link_edges)
    low=min(v.co.z for v in island)
    if low>1.46:
        continue
    root=max(island,key=lambda v:v.co.z-.33*abs(v.co.x))
    distances={root:0.}
    queue=[(0.,root.index,root)]
    while queue:
        dist,_,v=heapq.heappop(queue)
        if dist>distances[v]:
            continue
        for edge in v.link_edges:
            child=edge.other_vert(v)
            candidate=dist+edge.calc_length()
            if candidate<distances.get(child,10.):
                distances[child]=candidate
                heapq.heappush(queue,(candidate,child.index,child))
    points=np.array([(v.co.x,v.co.z,-v.co.y) for v in island])
    u=np.array([distances[v] for v in island])
    u/=u.max()
    line=[]
    radii=[]
    for t in np.linspace(0,1,25):
        w=np.exp(-((u-t)/.056)**2)
        c=np.average(points,axis=0,weights=w)
        line.append(Vector(c))
        radii.append(sqrt(np.average(np.sum((points-c)**2,axis=1),weights=w)))
    guides.append((low,line,radii))
bm.free()
guides.sort(key=lambda row:row[0])
groups=[[g for g in guides if g[0]<1.18],[g for g in guides if 1.18<=g[0]<1.36],[g for g in guides if g[0]>=1.36]]
print("Groom guides",list(map(len,groups)))
count, samples = 4096, 25
positions=np.zeros((count,samples,2,3),dtype="<f4")
tangents=np.zeros_like(positions)
uv=np.zeros((count,samples,2,2),dtype="<f4")
colors=np.zeros((count,samples,2,4),dtype=np.uint8)
indices=[]
tips=[]
for i in range(count):
    back = i<2814
    side = 2814<=i<3250
    group=groups[0 if back else 1 if side else 2]
    low,line,radii=group[i%len(group)]
    depth=rng.uniform(-.92,.92)
    phase=rng.uniform(0,2*pi)
    width=rng.uniform(.00055,.00088)
    spread=rng.uniform(-1.12,1.12)
    tip=rng.uniform(-.029,.037) if back else rng.uniform(-.004,.004)
    tone=rng.uniform(.22,.97)
    strand=curve.splines.new("POLY")
    strand.points.add(samples-1)
    path=[]
    for j in range(samples):
        t=j/(samples-1)
        center=line[j]
        axis=(line[min(j+1,samples-1)]-line[max(0,j-1)]).normalized()
        radial=Vector((center.x,center.y-1.465,center.z-.019)) if center.y>1.46 else Vector((center.x,0,center.z-.019))
        along=axis.cross(radial).normalized()
        if j and along.dot(last_axis)<0:
            along.negate()
        last_axis=along
        span=min(.037 if back else .016,radii[j]*1.1)*(1-.53*t**6)
        pt=center+along*spread*span+radial.normalized()*(depth*.005+.0014*sin(t*10+phase))
        pt.y+=tip*t**3
        if not back and not side:
            pt.y+=.01*t**3
        if side:
            pt.x+=.006*t**2*(1 if pt.x>0 else -1)
        x,y,z=pt
        path.append(pt)
    if side:
        # Cut through the path at the jaw instead of flattening its remaining arc.
        cut=1.369+.009*sin(phase)+.006*depth
        for j in range(1,samples):
            if path[j].y<cut:
                f=(path[j-1].y-cut)/(path[j-1].y-path[j].y)
                stop=j-1+f
                path=[path[int(q)].lerp(path[min(24,int(q)+1)],q-int(q)) for q in np.linspace(0,stop,samples)]
                break
    if back:
        for j,p in enumerate(path):
            t=j/(samples-1)
            f=max(0,(t-.43)/.57)
            p.x+=.012*f*sin(6*f+phase)+.011*f*spread
            p.z+=.014*f*cos(5*f+phase)
    for j,(x,y,z) in enumerate(path):
        t=j/(samples-1)
        strand.points[j].co=(x,-z,y,1)
        strand.points[j].radius=width/.00051*(1-.97*t**5)
    for k in (12,18,24):
        tips.append((*path[k],rng.uniform(.76,1.29)))
    for j,p in enumerate(path):
        t=j/(samples-1)
        tangent=(path[min(samples-1,j+1)]-path[max(0,j-1)]).normalized()
        positions[i,j,:,:]=p
        tangents[i,j,:,:]=tangent
        uv[i,j,0,:]=(i+.5,-width*(1-.94*t**7))
        uv[i,j,1,:]=(i+.5,width*(1-.94*t**7))
        colors[i,j,:,:]=(round(255*t),round(255*tone),255 if back else 130 if side else 0,255)
        if j:
            k=2*(i*samples+j)
            indices.extend((k-2,k,k-1,k-1,k,k+1))
groom.parent=rig
groom.parent_type="BONE"
groom.parent_bone="J_Bip_C_Head"
groom.matrix_parent_inverse=(rig.matrix_world @ rig.pose.bones["J_Bip_C_Head"].matrix).inverted()
bpy.context.view_layer.update()
from mathutils import Matrix
groom.matrix_world=Matrix.Identity(4)
with (out/"Chestnut.bin").open("wb") as file:
    for data in (positions,tangents,uv,colors,np.array(indices,dtype="<i4"),np.array(tips,dtype="<f4")):
        file.write(data.tobytes())
print("GROOM",len(curve.splines),"strands",count*samples,"points")
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Free3-Strands.blend"))
