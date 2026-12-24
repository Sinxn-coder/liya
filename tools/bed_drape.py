"""Settle an oversized duvet shell on a mattress with Blender 4.5 Cloth."""
from __future__ import annotations

from math import sin, cos
from pathlib import Path
import bpy
import numpy as np

CACHE = Path(__file__).resolve().parents[1]/".local"/"world"/"bed-drape.npy"


def settle() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 24
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.,0.,.275))
    bed = bpy.context.object
    bed.scale = (1.437,2.075,.55)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    bevel = bed.modifiers.new("Soft perimeter","BEVEL")
    bevel.width = .067
    bevel.segments = 6
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    bed.modifiers.new("Fitted sheet","COLLISION")
    bed.collision.thickness_outer = .008
    bed.collision.cloth_friction = 7.

    # The cloth starts slightly rumpled, with extra ease over the foot and sides.
    nx, nz = 75, 67
    verts: list[tuple[float,float,float]] = []
    quads: list[tuple[int,...]] = []
    for j in range(nz):
        for i in range(nx):
            u, v = i/(nx-1), j/(nz-1)
            x = 2.09*(u-.5)+.019*sin(v*9.+1.)+.008*cos(v*19.)
            z = -.438+1.735*v+(.04*sin(4*x+.6)+.026*x)*(1.-v)+.02*sin(7*x)*v
            # A softly rounded pattern avoids pooling at the two foot corners.
            cut = .065*max(0.,(abs(x)-.78)/.27)**2*v**9
            z -= cut
            x *= 1.-cut
            y = (.685+.042*sin(8*x+8*z)+.036*cos(11*z-5*x)
                 +.018*sin(24*x+8*z)+.013*cos(26*z-18*x)+.007*sin(37*z+22*x))
            if j==0 and abs(x)<.60:
                y = .575+.01*cos(x*12.)
            verts.append((x,-z,y))
            k = j*nx+i
            if i*j:
                quads.append((k-nx-1,k-1,k,k-nx))
    mesh = bpy.data.meshes.new("Unfolded linen")
    mesh.from_pydata(verts,[],quads)
    mesh.update()
    cloth = bpy.data.objects.new("Quilt drape",mesh)
    bpy.context.collection.objects.link(cloth)
    sim = cloth.modifiers.new("Duvet","CLOTH")
    anchors = cloth.vertex_groups.new(name="Turnback")
    anchors.add([i for i in range(nx) if abs(verts[i][0])<.58],1.,"REPLACE")
    sim.settings.vertex_group_mass = anchors.name
    sim.settings.quality = 8
    sim.settings.mass = .28
    sim.settings.air_damping = 2.6
    sim.settings.tension_stiffness = 95.
    sim.settings.compression_stiffness = 13.
    sim.settings.shear_stiffness = 9.
    sim.settings.bending_stiffness = .46
    sim.collision_settings.collision_quality = 3
    sim.collision_settings.distance_min = .012
    sim.collision_settings.use_self_collision = True
    sim.collision_settings.self_distance_min = .008
    sim.point_cache.frame_end = 48
    data = np.empty((nz,nx,3),dtype=np.float32)
    for f in range(1,49):
        scene.frame_set(f)
        obj = cloth.evaluated_get(bpy.context.evaluated_depsgraph_get())
        obj.data.vertices.foreach_get("co",data.ravel())
        if f%8==0:
            print("Cloth frame",f,"lowest hem",data[:,:,2].min(),flush=True)
    CACHE.parent.mkdir(exist_ok=True,parents=True)
    np.save(CACHE,data[:,:,[0,2,1]]*[1.,1.,-1.])


if __name__ == "__main__":
    settle()
