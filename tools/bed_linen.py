"""Model the platform bed, sewn pillow and turned duvet in Blender 4.5.

Run in background mode with --python tools/bed_linen.py. The intermediate
cloth cache can be refreshed separately by running tools/bed_drape.py.
"""
from __future__ import annotations

from functools import partial
from math import cos, sin, pi
from pathlib import Path
import sys
import bpy
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parent))
import bed_drape

if not bed_drape.CACHE.exists() or bed_drape.CACHE.stat().st_mtime < Path(bed_drape.__file__).stat().st_mtime:
    bed_drape.settle()

import bedroom as model
from upholstery import cord, envelope, gathers, occlusion, outline, unit

model.tints.update({"Sheet":"efeae2","Pearl":"fff9ee","Flax":"d4bfa6",
                    "Sage":"82a69e","Lining":"b5cdc0","Welt":"f6edda"})
Array = np.ndarray


def frame() -> None:
    # Recessed support, four splayed tapered feet and a shadow line below the rim.
    box = partial(model.box,round_edge=True)
    box("Platform","Walnut",(0,.185,0),(1.388,.118,2.012),.012,"x")
    box("Platform","Dark",(0,.195,0),(1.405,.012,2.048),.004,"x")
    box("Platform","Oak",(0,.234,0),(1.46,.064,2.097),.012,"x")
    for s in (-1,1):
        box("Platform","Oak",(s*.689,.15,0),(.045,.082,2.044),.006,"z")
        for t in (-1,1):
            pts = [(s*(.624+.042*(1-k))+i*(.021+.02*k),.004+.131*k,
                    t*(.91+.043*(1-k))+j*(.021+.02*k))
                   for k in (0,1) for j in (-1,1) for i in (-1,1)]
            model.solid("Platform","Walnut",(0.,0.,0.),pts,
                        [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],.006,round_edge=True)
            box("Platform","Dark",(s*.666,.003,t*.953),(.042,.006,.042),.002)
        box("Platform","Oak",(0,.15,s*1.002),(1.332,.082,.04),.005,"x")
    box("Headboard","Oak",(0,.638,-1.09),(1.492,.836,.084),.039,"x")
    box("Headboard","Walnut",(0,.735,-1.051),(1.412,.567,.03),.014,"x")
    box("Mattress","Sheet",(0,.398,0),(1.395,.264,2.035),.069,"z",scale=1.)
    for obj in model.groups["Mattress"]+model.groups["Headboard"]:
        for face in obj.data.polygons:
            face.use_smooth = True
        obj.modifiers.new("Weighted edges","WEIGHTED_NORMAL")
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier="Weighted edges")
    for height in (.329,.467):
        path: list[tuple[float,float,float]] = []
        for k in range(4):
            for a in np.linspace(k*pi/2,(k+1)*pi/2,16):
                path.append(((.6285 if k in (0,3) else -.6285)+.069*cos(a),
                             height,(.9485 if k<2 else -.9485)+.069*sin(a)))
        cord("Mattress","Pearl",np.array(path),.0055)
    u,v = np.meshgrid(np.linspace(-1,1,97),np.linspace(-1,1,43))
    fill = np.maximum(0,(1-u**8)*(1-v**8))**.49
    y = .738-.266*v*(1-.042*u**26)
    x = .682*u*(1-.019*v**20)
    z = -1.027+fill*(.045+.0018*np.cos(17*x+3*v))
    # Inset upholstered headboard with a narrow rolled perimeter.
    seam = np.stack([x,y,z],-1)
    envelope("Upholstery","Flax",seam,seam-[0.,0.,.023],(1.36,.53))
    cord("Upholstery","Flax",outline(seam)+[0.,0.,.004],.004,(0.,0.,1.))


def pillow() -> None:
    u,v = np.meshgrid(np.sin(np.linspace(-pi/2,pi/2,139)),np.sin(np.linspace(-pi/2,pi/2,97)))
    x = .442*u*(1-.047*(1-v*v))+.003*np.sin(13*v+u)
    z = .238*v*(1-.053*(1-u*u))+.005*np.sin(8*u+v)+.032*u
    loft = np.maximum(0,(1-u*u)*(1-v*v))**.366
    dip = .043*np.exp(-((u+.11)/.43)**2-((v-.1)/.63)**2)
    # Hand-placed pinches pull toward the centre from each sewn edge.
    creases = gathers(x,z,60,.69,837)*(1.18-.91*loft)
    for axis,edge in [(u,v),(v,u)]:
        for i in range(11):
            t = -.88+i*.172+.044*sin(16*i)
            inward = 1.-(-1)**i*edge
            a = (axis-t*(1.-inward*.38)-.03*np.sin(i+inward*7))*(22.+9*cos(i*17))
            creases += .024*(.37*np.exp(-.65*(a-1.5)**2)-np.exp(-a*a))*np.exp(-5*inward)
    y = .604-.036*v+.018*u*u*v*v+.006*np.sin(7*u-3*v)+.004*np.sin(11*v+1)
    seam = np.stack([x-.04,y,z-.711],-1)
    top,base = seam.copy(),seam.copy()
    top[:,:,1] += .003+(.156-dip+creases*1.25)*loft
    base[:,:,1] = np.maximum(.5301,y-.003-.146*loft)
    envelope("Pillow","Pearl",top,base,(.884,.476))
    cord("Pillow","Welt",outline(seam),.007)

def subdivide(data: Array, axis: int, steps: int = 3) -> Array:
    # Interpolate along the warp and weft without moving the contact samples.
    pts = np.moveaxis(data,axis,0)
    t = np.arange(steps*(len(pts)-1)+1)/steps
    i = t.astype(int)
    w = (t-i)[:,None,None]
    padded = np.pad(pts,((1,2),(0,0),(0,0)),mode="edge")
    a,b,c,d = (padded[i+k] for k in range(4))
    result = b+.5*w*((c-a)+w*((2*a-5*b+4*c-d)+w*(3*(b-c)+d-a)))
    return np.moveaxis(result,0,axis)


def gather_lines(x: Array,z: Array) -> Array:
    result = np.zeros_like(x)
    for side in (-1.,1.):
        dist = x if side<0 else 2.09-x
        for j in range(6):
            u = (dist-.34)/.305
            w = (z-.23*j-.139-.18*sin(5*j+side)*u-.031*np.cos(4*u+j))/.031
            result += np.exp(-u*u)*(np.exp(-w*w)-.74*np.exp(-(w-1.34)**2))
    return result


def duvet() -> None:
    raw = np.load(bed_drape.CACHE)
    if not np.isfinite(raw).all() or raw[:,:,1].min()<.035:
        raise ValueError("Drape is outside bed bounds")
    # A duvet shell bridges small collision ripples in the simulation. Fair
    # the coarse grid first so amplifying its normals cannot form sharp peaks.
    for _ in range(6):
        for axis in (0,1):
            a = np.moveaxis(raw,axis,0)
            a[1:-1] = .25*(a[2:]+a[:-2])+.5*a[1:-1]
            a[0] = .55*a[0]+.45*(2*a[1]-a[2])
            a[-1] = .55*a[-1]+.45*(2*a[-2]-a[-3])
    base = subdivide(subdivide(raw,0),1)
    nz,nx = base.shape[:2]
    x,z = np.meshgrid(np.linspace(0,2.09,nx),np.linspace(0,1.735,nz))
    # Smooth normals before adding loft, especially over the mattress edge.
    soft = base.copy()
    for _ in range(16):
        soft[1:-1,1:-1] = (.4*soft[1:-1,1:-1]+.15*(soft[:-2,1:-1]+soft[2:,1:-1]
                              +soft[1:-1,:-2]+soft[1:-1,2:]))
    n = unit(np.cross(np.gradient(soft,axis=0),np.gradient(soft,axis=1)))
    edge = np.minimum(np.minimum(x,2.09-x),np.minimum(z,1.735-z))
    fill = (1.-np.exp(-edge/.037))**.60
    pinch = np.abs(np.sin(pi*(x+.009*np.sin(8*z))/ .418)*np.sin(pi*(z+.012*np.sin(7*x))/ .43375))
    quilting = .034*pinch**.55-.005*np.exp(-(pinch/.074)**2)
    wrinkle = .54*gathers(x,z,124,1.,112)
    # Radiating tension lines in the hanging skirt, strongest at its hem.
    sides = np.exp(-np.minimum(x,2.09-x)/.19)
    foot = np.exp(-(1.735-z)/.18)
    wrinkle += .024*sides*np.sin(22*z+1.9*np.sin(8*z)+x*4)
    wrinkle += .026*foot*np.cos(27*x+1.4*np.cos(7*x)-z*4)
    wrinkle += .011*np.exp(-((z-.52-.14*np.sin(4*x))/.056)**2)*np.sin(5*x)
    swell = .005*np.cos(9*x+7*z)+.004*np.cos(21*x-10*z)+wrinkle
    # Compress filling under the turned top, while leaving both edges soft.
    # Keep a positive thickness even at the corners. Taper the loose filling
    # in the skirt while keeping the line of the seam irregular.
    swelling = .014*gather_lines(x,z)
    base += n*(swell*.77+swelling)[:,:,None]
    depth = .005+fill*(.022+quilting+.23*swell)
    upper = base+n*depth[:,:,None]
    lower = base-n*(.004+.032*fill)[:,:,None]
    envelope("Duvet","Sage",upper,lower,(2.09,1.735))
    cord("Duvet","Welt",outline(base),.009)

    rows = 32
    v = np.linspace(0.,1.,rows)[:,None]
    t = (28.+2.7*np.sin(x[0]*6.5)+2.*np.cos(x[0]*3.4))*v
    i = t.astype(int)
    f = (t-i)[:,:,None]
    def sample(data: Array) -> Array:
        j = np.arange(nx)
        return (1.-f)*data[i,j]+f*data[i+1,j]
    axis = unit(sample(n))
    inner = sample(upper)
    # Rounded fold leading into a double-thickness return with a bound edge.
    inner -= unit(np.gradient(inner,axis=0))*(.009*np.exp(-12*v))[:,:,None]
    inner += axis*(.0018+.0015*np.cos(2*v*pi))[:,:,None]
    turn = np.sin(pi*v)**.44
    loft = .006+turn*(.044+.007*np.sin(17*x[:rows]+9*v)+.65*gathers(x[:rows],z[:rows],30,.9,5))
    outer = inner+axis*loft[:,:,None]
    for _ in range(5):
        outer[1:-1,1:-1] = .25*(outer[:-2,1:-1]+outer[2:,1:-1]+outer[1:-1,:-2]+outer[1:-1,2:])
    envelope("Duvet","Lining",outer,inner,(2.09,.25))
    cord("Duvet","Welt",outline((outer+inner)*.5),.0065)


if __name__ == "__main__":
    frame()
    pillow()
    duvet()
    occlusion(("Pillow","Duvet","Upholstery"))
    model.finish("Bed")
