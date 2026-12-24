"""Shared sewn surfaces, seam geometry and diffuse visibility for Blender assets."""
from __future__ import annotations

from math import cos, sin, pi, sqrt
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import bedroom as model

Array = np.ndarray


def outline(grid: Array) -> Array:
    return np.concatenate([grid[:-1,0], grid[-1,:-1], grid[:0:-1,-1], grid[0,:0:-1]])


def cord(group: str, fabric: str, points: Array, diameter: float,
         up: tuple[float,float,float] = (0.,1.,0.)) -> None:
    # Explicit tubular welt around a closed seam, with distance-based UVs.
    tang = unit(np.roll(points,-1,axis=0)-np.roll(points,1,axis=0))
    side = unit(np.cross(tang,up))
    out = np.cross(tang,side)
    theta = np.arange(6)*pi/3
    ring = points[:,None,:]+diameter*.5*(side[:,None,:]*np.cos(theta)[None,:,None]
                                      +out[:,None,:]*np.sin(theta)[None,:,None])
    count = len(points)
    faces = [(6*i+j,6*i+(j+1)%6,6*((i+1)%count)+(j+1)%6,6*((i+1)%count)+j)
             for i in range(count) for j in range(6)]
    length = np.cumsum(np.linalg.norm(points-np.roll(points,1,axis=0),axis=-1))
    uv = np.stack(np.meshgrid(np.arange(6)*diameter/2,length),-1)
    fabric_mesh(group,fabric,ring.reshape(-1,3),faces,uv.reshape(-1,2))


def unit(p: Array) -> Array:
    return p/np.maximum(1.e-9,np.linalg.norm(p,axis=-1,keepdims=True))


def fabric_mesh(group: str, fabric: str, points: Array, faces: list[tuple[int,...]], uv: Array) -> None:
    mesh = bpy.data.meshes.new(group)
    mesh.from_pydata((points[:,[0,2,1]]*[1,-1,1]).tolist(),[],faces)
    mesh.update()
    mesh.polygons.foreach_set("use_smooth",np.ones(len(faces),dtype=bool))
    layer = mesh.uv_layers.new(name="Cut")
    indices = np.empty(len(mesh.loops),dtype=np.int32)
    mesh.loops.foreach_get("vertex_index",indices)
    layer.data.foreach_set("uv",((uv[indices]*[1.,-1.])+[0.,1.]).astype(np.float32).ravel())
    obj = bpy.data.objects.new(group,mesh)
    mesh.materials.append(model.material(fabric))
    bpy.context.collection.objects.link(obj)
    model.groups[group].append(obj)


def envelope(group: str, fabric: str, top: Array, bottom: Array, cut: tuple[float,float]) -> None:
    nz,nx = top.shape[:2]
    n = nz*nx
    x,z = np.meshgrid(np.linspace(0,cut[0],nx),np.linspace(0,cut[1],nz))
    uv = np.stack([x,z],-1).reshape(-1,2)
    faces = [(i,i+nx,i+nx+1,i+1) for i in range(n-nx) if (i+1)%nx]
    faces += [(a+n,d+n,c+n,b+n) for a,b,c,d in faces]
    ring = outline(np.arange(n).reshape(nz,nx)).tolist()
    faces += [(a,a+n,b+n,b) for a,b in zip(ring,ring[1:]+ring[:1])]
    fabric_mesh(group,fabric,np.concatenate([top,bottom]).reshape(-1,3),faces,np.tile(uv,(2,1)))


def gathers(x: Array, z: Array, count: int, scale: float, seed: int) -> Array:
    """Local, tapered pairs of valleys and ridges along curved tension lines."""
    rng = np.random.default_rng(seed)
    result = np.zeros_like(x)
    for _ in range(count):
        theta = rng.uniform(0,pi)
        a,b = x-rng.uniform(x.min(),x.max()),z-rng.uniform(z.min(),z.max())
        length = rng.uniform(.085,.34)*scale
        width = rng.uniform(.012,.047)*scale
        u = (a*cos(theta)+b*sin(theta))/length
        v = (b*cos(theta)-a*sin(theta))/width+rng.uniform(-1.6,1.6)*u*u
        result += (width*.44)*np.exp(-u*u)*(np.exp(-v*v)-.75*np.exp(-1.9*(v-.97)**2))
    return result


def occlusion(groups: tuple[str,...]) -> None:
    """Bake short-range diffuse visibility into fabric vertices for the offline renderer."""
    points: list[Vector] = []
    faces: list[tuple[int,...]] = []
    for obj in bpy.context.scene.objects:
        start = len(points)
        points.extend(v.co.copy() for v in obj.data.vertices)
        faces.extend(tuple(start+i for i in face.vertices) for face in obj.data.polygons)
    tree = BVHTree.FromPolygons(points,faces)
    rays: list[Vector] = []
    for k in range(48):
        z = (2*k+1)/48.-1.
        r = sqrt(1.-z*z)
        rays.append(Vector((r*cos(2.39996*k),r*sin(2.39996*k),z)))
    for name in groups:
        for obj in model.groups[name]:
            mesh = obj.data
            colors = mesh.color_attributes.new(name="Ambient",type="FLOAT_COLOR",domain="POINT")
            for v in mesh.vertices:
                n = v.normal
                pos = v.co+n*.0014
                shade = 0.
                for ray in rays:
                    dot = n.dot(ray)
                    if dot>.01:
                        dist = tree.ray_cast(pos,ray,.39)[3]
                        if dist is not None:
                            shade += dot*.042/(.5+dist*6.)
                light = max(.23,1.-shade*.79)
                colors.data[v.index].color = (light,light,light,1.)
        print("Baked",name,flush=True)
