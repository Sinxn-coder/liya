"""Small bind-space proportional edits in Blender, shared across skin and clothing."""
from math import exp, sin, atan2
import bmesh


def smooth(a: float, b: float, value: float) -> float:
    t = max(0.,min(1.,(value-a)/(b-a)))
    return t*t*(3-2*t)


def bell(value: float) -> float:
    return exp(-value*value)


def silhouette(bm: bmesh.types.BMesh, top: int, shorts: int) -> None:
    # Blender coordinates: Z vertical, +Y faces forward. Preserve the neck,
    # head, hands and soles, as well as every bone length and contact landmark.
    for v in bm.verts:
        if any(face.material_index==shorts for face in v.link_faces):
            continue
        x, y, h = v.co
        if h<=.133 or h>=1.326 or abs(x)>.534:
            continue
        side = -1 if x<0 else 1
        r = abs(x)
        shirt = any(f.material_index==top for f in v.link_faces)
        if h<.775:
            # Broader upper calf, smoother ankle taper, patella and quadriceps.
            calf = bell((h-.344)/.089)
            quad = bell((h-.660)/.106)
            knee = bell((h-.502)/.035)
            fade = smooth(.133,.195,h)*(1-smooth(.70,.774,h))
            dx = r-.078
            v.co.x += side*fade*(dx*(.092*calf+.068*quad+.044*knee)+.0019*calf)
            front = smooth(-.028,.025,y)
            v.co.y += fade*((y+.034)*.056*calf+(y+.005)*.051*quad+.0029*front*knee-.0025*calf)
        if .70<h<1.04:
            # Blend the hip into the torso through all garment layers together.
            v.co.x += x*.032*bell((h-.852)/.102)*smooth(.7,.775,h)
        if h>1.085:
            shoulder = bell((r-.151)/.079)*bell((h-1.244)/.096)*smooth(.053,.117,r)
            v.co.x += side*.011*shoulder
            v.co.z -= .005*shoulder
            if r>.17:
                sleeve = smooth(.17,.26,r)*(1-smooth(.44,.534,r))
                elbow = bell((r-.329)/.043)
                forearm = bell((r-.395)/.063)
                narrowing = sleeve*(.072+.043*elbow-.035*forearm) if shirt else -.045*forearm
                v.co.z -= (h-1.258)*narrowing
                v.co.y -= (y+.024)*narrowing
        if shirt and r<.206:
            waist = bell((h-1.003)/.107)*(1-smooth(.135,.206,r))
            v.co.x -= x*.059*waist
            v.co.y -= y*.048*waist
            drape = bell((h-.894)/.082)*sin(10*atan2(y,x)+4*h)*.011
            v.co.x += x*drape
            v.co.y += y*drape
    # Integrate the ribbed sock welt into the weighted ankle surface. The
    # soles, heel and toe contact locations stay at their original heights.
    sock_edges = [e for e in bm.edges if all(.092<v.co.z<.185 for v in e.verts)]
    bmesh.ops.subdivide_edges(bm,edges=sock_edges,cuts=2,use_grid_fill=True)
    for v in bm.verts:
        x,y,h = v.co
        if not .087<h<.182:
            continue
        dx,dy = x-(.078 if x>0 else -.078),y+.032
        angle = atan2(dy,dx)
        rib = .00057*sin(angle*32)*bell((h-.126)/.014)
        welt = .0028*bell((h-.136)/.004)+.0015*bell((h-.113)/.002)
        ease = .0016*bell((h-.12)/.029)+welt+rib
        radius = max(.012,(dx*dx+dy*dy)**.5)
        v.co.x += dx/radius*ease
        v.co.y += dy/radius*ease
    # Smooth the shoulder and sleeve silhouette without changing the painted UVs.
    cloth = [e for e in bm.edges if all(f.material_index==top for f in e.link_faces)
             and all(abs(v.co.x)<.527 for v in e.verts)]
    bmesh.ops.remove_doubles(bm,verts=list({v for e in cloth for v in e.verts}),dist=.00001)
    cloth = [e for e in bm.edges if all(f.material_index==top for f in e.link_faces)
             and all(abs(v.co.x)<.52 for v in e.verts)]
    bmesh.ops.subdivide_edges(bm,edges=cloth,cuts=1,use_grid_fill=True)
    active = [v for v in bm.verts if v.is_manifold and abs(v.co.x)<.515 and
              all(f.material_index==top for f in v.link_faces)]
    bmesh.ops.smooth_vert(bm,verts=active,factor=.25,use_axis_x=True,use_axis_y=True,use_axis_z=True)
    print("Garment detail",len(active))
