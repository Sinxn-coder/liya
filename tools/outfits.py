"""Cut the rail designs for LIYA's standing bind pose. All lengths in metres.

No avatar mesh or texture is exported. Godot attaches each piece to the existing
skeleton. Vertex colors hold fold occlusion, sleeve membership and hem response.
"""
from __future__ import annotations

from dataclasses import dataclass
from math import atan2, cos, exp, pi, sin
from pathlib import Path
import sys
from typing import Callable

from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import garments as sewing
from garments import V, smooth
import bedroom as model

model.tints.update({"ArmInsert":"ffe4d6", "HoodShell":"a9b6ff", "HoodLining":"fff9ef",
                    "HoodPink":"f5acc9","HoodDown":"a9b6ff"})


class Bind(sewing.Frame):
    def world(self, p: V) -> V:
        return p


class Front(sewing.Frame):
    def world(self, p: V) -> V:
        return -p[2], p[1], p[0]


BIND = Bind(0., 1, 0.)
FRONT = Front(0., 1, 0.)
WAIST = 1.008
FITTED = ("Swimsuit","RoseSet")
BRA_BAND = 1.110
BRIEF_BAND = .909


@dataclass(frozen=True)
class Pattern:
    name: str
    fabric: str
    trim: str
    accent: str
    hem: float
    sweep: float
    sleeve: float
    puff: float = 0.


PATTERNS = (
    Pattern("Hoodie","HoodieFleece","HoodieRib","HoodieCord",.841,.186,.512,.009),
    Pattern("CatTee","TeePrint","TeeRib","TeeJersey",.865,.173,.241,.004),
    Pattern("SailorTop","SailorJersey","SailorNavy","SailorSatin",.876,.173,.237,.005),
    Pattern("Sundress","SundressFloral","SundressSatin","SundressSatin",.476,.272,0.),
    Pattern("LilacDress","LilacGingham","LilacLace","LilacSatin",.532,.273,.242,.013),
    Pattern("WeddingDress","WeddingSatin","WeddingLace","WeddingSatin",.068,.43,0.),
    Pattern("SwimDress","SwimMain","SwimTrim","SwimCoral",.64,.239,0.),
    Pattern("Swimsuit","SwimsuitRib","SwimsuitTrim","SwimsuitGold",.766,.160,0.),
    Pattern("StrawberryDress","StrawberryPrint","StrawberryLace","StrawberryRed",.516,.292,.226,.012),
    Pattern("StarryDress","StarryVelvet","StarryGold","StarryGold",.391,.304,0.),
    Pattern("KnitDress","KnitCable","KnitRib","KnitBelt",.552,.219,.515,.006),
    Pattern("RoseSet","RoseJersey","RoseBinding","RoseBand",.766,.160,0.),
)


def profile(y: float, points: list[tuple[float,float]]) -> float:
    # Cubic Hermite interpolation through measured cross sections.
    for i in range(len(points)-1):
        a,b = points[i],points[i+1]
        if y<=b[0]:
            prev,nxt = points[max(0,i-1)],points[min(i+2,len(points)-1)]
            t = sewing.clamp((y-a[0])/(b[0]-a[0]))
            left = (b[1]-prev[1])/(b[0]-prev[0])
            right = (nxt[1]-a[1])/(nxt[0]-a[0])
            return a[1]+(b[1]-a[1])*t*t*(3.-2.*t)+(b[0]-a[0])*t*(1.-t)*((1.-t)*left-t*right)
    return points[-1][1]


Point = tuple[V,V,float]
Surface = Callable[[float,float],Point]


def grid(pat: Pattern, material: str, cut: Surface, rows: int, cols: int,
         sleeve: bool = False, arc: float = .90) -> None:
    points: list[V] = []
    centres: list[V] = []
    shading: list[float] = []
    uvs: list[tuple[float,float]] = []
    for i in range(rows+1):
        for j in range(cols+1):
            u = j/cols-.5
            point,centre,shade = cut(2.*pi*u,i/rows)
            points.append(point)
            centres.append(centre)
            shading.append(shade)
            uvs.append((u*arc,abs(point[0]) if sleeve else 1.398-point[1]))
    sewing.emit(pat.name,material,BIND,points,sewing.grid_faces(rows,cols),uvs,shading,centres)
    if sleeve:
        model.groups[pat.name][-1]["sleeve"] = True


def drape(pat: Pattern, y: float, angle: float, lift: float = 0.) -> Point:
    # One set of bind-space cross sections measured from the pink sweater.
    # Extra volume belongs to the skirt and sleeve cuts, never the torso.
    h = max(WAIST,y)
    x = profile(h,[(WAIST,.128),(1.06,.124),(1.11,.127),(1.16,.139),(1.207,.143),
                   (1.262,.133),(1.285,.12),(1.301,.082),(1.307,.051)])
    if pat.name=="RoseSet" and y>=BRA_BAND and y<1.146 and lift>=0.:
        # Bring the side edges of the jersey and its elastic in together.
        # The waist insert below them retains the original clearance.
        x -= .0015*(1.-smooth(BRA_BAND+.010,1.146,y))
    front = profile(h,[(WAIST,-.127),(1.046,-.125),(1.10,-.131),(1.153,-.136),
                       (1.18,-.131),(1.20,-.118),(1.24,-.081),(1.26,-.064),
                       (1.283,-.048),(1.307,-.027)])
    back = profile(h,[(WAIST,.097),(1.06,.088),(1.14,.081),(1.24,.082),(1.307,.077)])
    down = sewing.clamp((WAIST-y)/(WAIST-pat.hem))
    if y<WAIST:
        if pat.name in FITTED:
            # Allow for the flatter front of the pelvis and a wider
            # side seam at thigh level. The same section feeds both legs.
            x = profile(y,[(SWIM_JOIN,.164),(.85,.161),(.90,.149),(.955,.136),(WAIST,.128)])
            front = profile(y,[(SWIM_JOIN,-.085),(.85,-.092),(.90,-.106),(.955,-.119),(WAIST,-.127)])
            back = profile(y,[(SWIM_JOIN,.085),(.85,.095),(.88,.097),(.92,.093),(.97,.089),(WAIST,.097)])
        else:
            flare = down**(1.36 if pat.name=="WeddingDress" else 1.18)
            hip = smooth(0.,.195,WAIST-y)
            x += (.191-x)*hip+(pat.sweep-.191)*flare
            front -= .013*hip+max(0.,pat.sweep*.86-.135)*flare
            back += .023*hip+max(0.,pat.sweep*.83-.121)*flare
            if pat.hem>.8:
                x += (.181-x)*smooth(.0,.152,WAIST-y)
                front = -.127-.014*hip
                back = .097+.038*hip
    depth = (back-front)*.5
    center = (front+back)*.5
    pleats = 18 if pat.name=="WeddingDress" else 13
    phase = angle*pleats+.62*sin(5.*angle)+.38*sin(7.*y+angle)
    ripple = sin(phase)+.29*cos(phase*2.+.3)
    fold = (.001+.012*down**1.4)*ripple+.0011*cos(7.*angle+12.*y)
    if pat.hem>.8:
        fold *= .43
    elif pat.name in FITTED:
        fold = .0015*sin(118.*y+1.7*cos(angle))*exp(-((y-.992)/.064)**2)*sin(angle)**4
    else:
        # Pleats fan out of the seam. A dense knit keeps a rounder crown
        # than cotton or tulle. Leave the actual waist dimensions alone.
        softness = {"KnitDress":.37, "StarryDress":.70, "WeddingDress":1.15}.get(pat.name,.90)
        fan = sin(phase*2.+.68*sin(3.*angle+down*5.))
        fold += softness*.0038*fan*smooth(.01,.24,down)*(1.-.63*down)
        fold += softness*.0031*sin(phase-.8)*sin(pi*down)**2
    if pat.name not in FITTED:
        # Shallow diagonal compression where the side panels meet a
        # waistband. Match crease positions across trim and body panels.
        bias = sin(angle)**4*exp(-((y-.994)/.061)**2)
        fold += .0025*bias*sin(119.*y+6.*cos(angle)+.93*sin(3.*angle))
    extra = lift+fold
    hem = 0. if pat.name in FITTED else .006*down**3*sin(5.*angle+.42)
    along = sewing.signed_pow(sin(angle),.92)
    normal = sewing.signed_pow(cos(angle),.92)
    if pat.name in FITTED and y<WAIST:
        blend = 1.-smooth(.885,WAIST,y)
        power = 2./.92+blend*(1.65 if normal>0. else .55)
        normal = (1. if normal>0. else -1.)*max(0.,1.-abs(along)**power)**(1./power)
    if normal>0. and h>1.05:
        # The original front panel is flatter across the ribs than an
        # ellipse. Match that width without pushing out the centre seam.
        across = smooth(1.05,1.146,h)*(1.-smooth(1.17,1.253,h))
        normal += across*((max(0.,1.-abs(along)**4.9))**.5-normal)
    p = ((x+extra)*along,y+hem,center-(depth+extra)*normal)
    if pat.name in FITTED:
        return p,(0.,y,center),1.+min(0.,fold)*30.
    return p,(0.,y,center),1.-(.04+.18*down)*max(0.,-ripple)


def cloth(pat: Pattern, mat: str, top: float, low: float, lift: float = 0.,
          gather: float = 0., scallop: float = 0.) -> None:
    def cut(a: float, t: float) -> Point:
        y = top+(low-top)*t+scallop*cos(22.*a)*t
        return drape(pat,y,a,lift+gather*t*(1.+.46*sin(28.*a)))
    # Resolve the bridal pleats and the smaller scallops around the lace.
    grid(pat,mat,cut,max(4,round(abs(top-low)*87)),224 if pat.name=="WeddingDress" else 112)
    # A small turned edge catches light even when seen in profile. The
    # scallop, ruffle and underlying fold field follow the same cut.
    plain_tee = pat.name=="CatTee" and low==pat.hem
    if plain_tee or (low<=pat.hem and lift>0. and pat.name not in FITTED):
        def return_edge(a: float, t: float) -> Point:
            y = low+scallop*cos(22.*a)
            depth = lift+gather*(1.+.46*sin(28.*a))
            radius = .0012 if pat.name in ("Sundress","WeddingDress","SwimDress") else .0018
            point,hub,shade = drape(pat,y-radius*sin(pi*t),a,depth-radius*(1.-cos(pi*t)))
            return point,hub,shade*(1.-.18*t)
        grid(pat,mat,return_edge,5,224 if pat.name=="WeddingDress" else 112)


def sleeves(pat: Pattern, side: float) -> None:
    # The source avatar ends underneath its long cuffs. Continue each short
    # sleeve to the original forearm, overlapping both edges under the join.
    end = pat.sleeve
    if end<.42:
        def insert(a: float, t: float) -> Point:
            start = max(.060,end-.048)
            x = start+(.475-start)*t
            # The source forearm reappears below the masked cuff at 450 mm.
            # Match its oval cross section, then taper inside the wrist.
            r = profile(x,[(.06,.023),(.095,.045),(.128,.047),(.174,.041),(.237,.038),
                           (.322,.030),(.365,.032),(.397,.030),(.425,.0268),
                           (.445,.0235),(.455,.0208),(.475,.014)])
            oval = smooth(.36,.45,x)
            cy, cz = 1.2595+.0013*oval, .0255+.0016*oval
            return (side*x,cy+r*cos(a),cz+(r+.0052*oval)*sin(a)),(side*x,cy,cz),1.
        grid(pat,"ArmInsert",insert,54,40,True,.22)
    if end==0.:
        if pat.name=="WeddingDress":
            def lace(a: float, t: float) -> Point:
                x = .164+.053*t+.009*sin(a)
                r = .046+.006*sin(pi*t)+.002*sin(11.*a+2.*t)
                return (side*x,1.2595+r*cos(a),.0255+r*sin(a)),(side*x,1.2595,.0255),.97
            grid(pat,"WeddingLace",lace,12,48,True,.30)
        return

    def shell(a: float, t: float) -> Point:
        x = .067+(end-.067)*t
        w = smooth(.067,.139,x)
        gathering = smooth(.67,.94,t)
        r = (.025+.025*w+pat.puff*sin(pi*t)**.8)*(1.-.16*gathering)
        if end>.4:
            r += .002*w-.009*gathering
        wave = sin(8.*a+1.7*sin(t*6.))*.0028*w+sin(34.*t+2.*a)*.0021
        if end>.4:
            # Biased folds compress across the inner elbow, easing out
            # before the ribbed cuff and shoulder cap.
            crease = exp(-((x-.324)/.065)**2)*(.54-.46*sin(a))
            wave += .0037*crease*sin(149.*x+2.8*cos(a))
        elif pat.puff>.01:
            wave += .0027*sin(13.*a+.7*t)*smooth(.40,.87,t)
        r += wave
        return (side*x,1.2595+r*cos(a),.024+r*sin(a)),(side*x,1.2595,.024),.965+wave*8.
    def cuff(a: float, t: float) -> Point:
        s = 1.-(.099 if end>.4 else .13)*(1.-t)
        pt,hub,shade = shell(a,s)
        stitch = exp(-((t-.17)/.054)**2)+exp(-((t-.83)/.054)**2)
        return sewing.lerp(hub,pt,1.055+.013*stitch),hub,shade*(1.-.112*stitch)
    mat = {"CatTee":"TeeJersey","WeddingDress":"WeddingLace"}.get(pat.name,pat.fabric)
    grid(pat,mat,shell,62 if end>.4 else 36,48,True,.30)
    grid(pat,pat.trim,cuff,18,48,True,.30)


def shoulder_section(y: float) -> tuple[float,float,float]:
    rx = profile(y,[(1.168,.117),(1.212,.12),(1.264,.113),(1.291,.091),(1.313,.04)])
    front = profile(y,[(1.168,-.122),(1.213,-.098),(1.244,-.071),(1.264,-.053),(1.306,-.023),(1.313,-.013)])
    back = profile(y,[(1.168,.066),(1.256,.072),(1.313,.061)])
    return rx,front,back


def shoulder_insert(pat: Pattern) -> None:
    # The source sweater substitutes for the upper arms and parts of the
    # shoulders. Fill those gaps separately, keeping the rail's neckline.
    def shoulders(a: float, t: float) -> Point:
        y = 1.313-.145*t
        rx,front,back = shoulder_section(y)
        z = (front+back)*.5
        x = rx*sin(a)
        # Shallow sternum contour on the exposed skin. Fade out below the
        # collarbones, preserving each garment's existing neckline.
        fade = smooth(1.174,1.199,y)*(1.-smooth(1.214,1.243,y))
        centre = fade*max(0.,cos(a))
        recess = .0026*centre*exp(-(x/.010)**2)
        occlusion = .12*centre*exp(-(x/.0055)**2)
        return (x,y,z-(back-front)*.5*cos(a)+recess),(0.,y,z),1.-occlusion
    grid(pat,"ArmInsert",shoulders,40,160)


def sailor_bodice(pat: Pattern) -> None:
    # End the jersey at the V itself, above the existing satin bow.
    shoulder_insert(pat)
    def panel(a: float, t: float) -> Point:
        drop = .089 if cos(a)>0. else .012
        edge = 1.296-drop*max(0.,1.-abs(sin(a))/.74)
        return drape(pat,edge+(WAIST-edge)*t,a)
    grid(pat,pat.fabric,panel,34,112)


SWIM_JOIN = .819
SWIM_COLS = 112


def fitted_bottom(pat: Pattern, bodice: Surface) -> None:
    """One continuous shell with two curved, independently bound leg openings."""
    pts: list[V] = []
    hubs: list[V] = []
    shades: list[float] = []
    uvs: list[tuple[float, float]] = []
    faces: list[tuple[int, ...]] = []
    rows = 58 if pat.name=="Swimsuit" else 18
    for j in range(rows+1):
        for i in range(SWIM_COLS+1):
            u = i/SWIM_COLS-.5
            point, hub, ao = bodice(2.*pi*u, j/rows)
            pts.append(point)
            hubs.append(hub)
            shades.append(ao)
            uvs.append((.9*u, 1.398-point[1]))
    faces.extend(sewing.grid_faces(rows, SWIM_COLS))

    half, inside, bands = SWIM_COLS//2, 16, 12
    steps = half+inside
    # The rail pattern narrows to 34 mm on each side. Wrap that cut
    # around the measured thigh rather than extruding a shorts leg.
    # Match the front arc around the back, allowing a little extra fabric
    # over the hip. Keep the side seam and the inner return fixed (mm).
    guides = [
        (33,775,-50), (46,799,-61), (69,825,-80), (96,848,-81),
        (121,862,-70), (140,872,-52), (151,876,-30), (155,876,0),
        (151,874,25), (141,867,42), (124,852,65), (102,836,80),
        (75,816,82), (50,794,75), (33,775,67), (14,768,38),
        (9,766,8), (16,767,-24),
    ]
    if pat.name=="RoseSet":
        # Real string/strap-side bikini cut: thin elastic strap across the outer hips
        # with crisp triangular front and fuller modest back bikini coverage panels.
        guides = [
            (31,776,-50), (52,808,-66), (78,844,-82), (104,876,-78),
            (126,890,-62), (141,894,-42), (149,895,-22), (152,895,0),
            (149,895,22), (141,893,42), (124,884,64), (104,864,78),
            (78,832,83), (52,800,76), (32,775,67), (14,768,38),
            (9,766,8), (16,767,-24),
        ]
    # Overlap the end controls so both the tangent and position close.
    guides = [guides[-1],*guides,*guides[:2]]
    axes = [[(float(k-1),v[d]*.001) for k,v in enumerate(guides)] for d in range(3)]
    cut: list[V] = []
    for i in range(steps+1):
        u = (len(guides)-3)*i/steps
        cut.append((profile(u,axes[0]), profile(u,axes[1]), profile(u,axes[2])))
    for sign in (-1, 1):
        start = len(pts)
        rim: list[V] = []
        # Both halves share the same rounded bridge. Each side of the
        # join uses the actual last row of the torso, including its UVs.
        idx = rows*(SWIM_COLS+1)+half
        for j in range(bands+1):
            t = j/bands
            for i in range(steps+1):
                if i<=half:
                    root = pts[idx+sign*i]
                    u = .9*i/SWIM_COLS
                else:
                    k = (i-half)/inside
                    _, y, z = sewing.lerp(pts[idx+sign*half],pts[idx],k)
                    root = (0., y-.035*sin(pi*k), z)
                    u = .45*(1.-k)
                rx, ry, rz = cut[i]
                x, y, z = sewing.lerp(root, (sign*rx,ry,rz), t)
                # Ease at the curved seam and the small rolled edge of
                # the elastic. No offset at the shared torso boundary.
                normal = sewing.norm((x-sign*.084,0.,z))
                roll = .0018*sin(pi*t)+.001*exp(-((t-.84)/.11)**2)*t
                point = sewing.add((x,y,z),sewing.mul(normal,roll))
                pts.append(point)
                hubs.append((sign*.084*t, y, 0.))
                shades.append(1.-.075*exp(-((t-.89)/.065)**2))
                uvs.append((sign*u, 1.398-y))
                if j==bands and i<steps:
                    rim.append(point)
        for face in sewing.grid_faces(bands, steps):
            order = face if sign==1 else tuple(reversed(face))
            faces.append(tuple(start+i for i in order))
        sewing.sweep(pat.name,pat.trim,BIND,rim,[(.0029,.0033)]*steps,
                     segments=10,closed=True,side=(0.,1.,0.))
    sewing.emit(pat.name,pat.fabric,BIND,pts,faces,uvs,shades,hubs)


def contact_surface(pat: Pattern, material: str) -> BVHTree:
    """Collect matching panels in Godot bind space before the Blender join."""
    vertices: list[V] = []
    faces: list[tuple[int,...]] = []
    for obj in model.groups[pat.name]:
        if obj.active_material.name != material:
            continue
        base = len(vertices)
        vertices.extend((v.co.x,v.co.z,-v.co.y) for v in obj.data.vertices)
        faces.extend(tuple(base+i for i in face.vertices) for face in obj.data.polygons)
    return BVHTree.FromPolygons(vertices,faces)


@dataclass(frozen=True)
class BowFrame(Front):
    """Lay the knot and tails on the garment, keeping the volume of the loops."""
    surface: BVHTree

    def world(self, p: V) -> V:
        x,y,depth = super().world(p)
        hit,_,_,_ = self.surface.ray_cast((x,y,-.25),(0.,0.,1.),.24)
        if hit is None:
            raise ValueError(f"Bow extends beyond front panel at {p}")
        return x,y,hit.z+depth


def strap(pat: Pattern, material: str, surface: BVHTree, start: V, end: V, width: float) -> None:
    """Wrap a ribbon around the actual shoulder, fitting both edges independently."""
    cy,cz = 1.253,.019
    a = atan2(start[1]-cy,cz-start[2])
    b = atan2(end[1]-cy,cz-end[2]) % (2.*pi)
    side = -1. if start[0]<0. else 1.
    def ribbon(angle: float, t: float) -> Point:
        # Tuck both ends under the binding and bring the face flush with
        # the piping where it leaves the seam.
        phi = a-.106+(b-a+.212)*t
        x = sewing.lerp(start,end,t)[0]
        x += (side*.085-x)*sin(pi*t)**2 + width*sewing.signed_pow(sin(angle),.68)
        ray = (0.,sin(phi),-cos(phi))
        origin = sewing.add((x,cy,cz),sewing.mul(ray,.20))
        hit,_,_,_ = surface.ray_cast(origin,sewing.mul(ray,-1.),.20)
        if hit is None:
            raise ValueError(f"Missing shoulder contact on {pat.name} at {origin}")
        # A rounded cross-section with the inside face just under the skin.
        face = sewing.signed_pow(cos(angle),.64)
        lip = .0018*(1.-smooth(.02,.074,min(t,1.-t)))
        hub = sewing.add((x,hit.y,hit.z),sewing.mul(ray,.00135+.5*lip))
        return sewing.add(hub,sewing.mul(ray,(.00165+.5*lip)*face)),(x,cy,cz),.86+.11*face
    grid(pat,material,ribbon,80,16,arc=2.*pi*width)


def open_bodice(pat: Pattern) -> None:
    shoulder_insert(pat)
    key = pat.name
    low = {"Sundress":.020,"StarryDress":.034,"SwimDress":.016,"WeddingDress":.028,"Swimsuit":.026,"RoseSet":.018}[key]
    def edge(a: float) -> float:
        x = .145*abs(sin(a))
        back_scoop = .048*max(0.,-cos(a))**1.4 if key=="Swimsuit" else 0.
        if key=="RoseSet":
            # A shorter wing blends into the strap anchors. Keep the front
            # lined and the back high enough to overlap the shoulder insert.
            back_scoop = .024*sin(a)**4+.017*max(0.,-cos(a))**2
        return 1.215+.013*cos(a)-back_scoop+(.015*sin(pi*x/.145)-low*exp(-(x/.028)**2))*max(0.,cos(a))
    def fitted(a: float, y: float, lift: float = 0.) -> Point:
        point,hub,shade = drape(pat,y,a,lift)
        # Ease the upper binding onto the same section as the shoulder insert.
        # Fade into the existing cut below it, including the matching flounce.
        seam = edge(a)
        blend = smooth(seam-.063,seam,y)*smooth(1.168,1.185,y)
        if blend:
            rx,front,back = shoulder_section(y)
            ease = .0026+lift
            contact = ((rx+ease)*sin(a),y,(front+back)*.5-((back-front)*.5+ease)*cos(a))
            point = sewing.lerp(point,contact,blend)
        return point,hub,shade
    def bodice(a: float, t: float) -> Point:
        bottom = SWIM_JOIN+.084*abs(sin(a))**1.4 if key=="Swimsuit" else WAIST
        if key=="RoseSet":
            bottom = BRA_BAND+.004
        return fitted(a,edge(a)*(1.-t)+bottom*t)
    if key=="Swimsuit":
        fitted_bottom(pat,bodice)
    else:
        grid(pat,"WeddingLace" if key=="WeddingDress" else pat.fabric,bodice,32,112)
    rim = {"StarryDress":"StarryGold","SwimDress":"SwimTrim","WeddingDress":"WeddingLace",
           "Swimsuit":"SwimsuitTrim","RoseSet":pat.trim}.get(key,pat.fabric)
    line = [bodice((i/112-.5)*2.*pi,0.)[0] for i in range(112)]
    binding = (.0036,.0042) if key=="Swimsuit" else (.0024,.0023)
    sewing.sweep(key,rim,BIND,line,[binding]*len(line),segments=10,closed=True,side=(0.,1.,0.))
    if key in FITTED:
        # Tuck a narrow strip of lining inside the scooped neckline.
        def lining(a: float, t: float) -> Point:
            return fitted(a,edge(a)-.004-.020*t,-.0022)
        grid(pat,"SwimsuitLining" if key=="Swimsuit" else pat.trim,lining,6,96)
    if key=="WeddingDress":
        # Only the hanger has support loops. The lace sits off the shoulders.
        for i in range(-6,7):
            a = i*.139
            pt = fitted(a,edge(a)-.005,.004)[0]
            sewing.ellipsoid(key,"WeddingPearl",BIND,sewing.add(pt,(0.,-.003,0.)),sewing.add(pt,(0.,.003,0.)),(.003,.003))
        return
    # Narrow matching straps from the front binding, over the shoulder,
    # down to the back binding. No collar or sleeve on these designs.
    width = {"Sundress":.0032,"StarryDress":.0042,"SwimDress":.0052,"Swimsuit":.0064,"RoseSet":.0036}[key]
    strap_mat = pat.trim if key=="Swimsuit" else pat.fabric
    surface = contact_surface(pat,"ArmInsert")
    for side in (-1.,1.):
        start = bodice(side*pi/4.,0.)[0]
        end = bodice(side*3.*pi/4.,0.)[0]
        strap(pat,strap_mat,surface,start,end,width)
        if key=="Swimsuit":
            ring_c = (start[0],start[1]+.004,start[2]-.002)
            oring = [(ring_c[0]+.0052*sin(2.*pi*k/18),ring_c[1]+.0052*cos(2.*pi*k/18),ring_c[2]) for k in range(18)]
            sewing.sweep(key,"SwimsuitGold",BIND,oring,[(.0014,.0014)]*18,segments=8,closed=True)
    if key=="SwimDress":
        def flounce(a: float, t: float) -> Point:
            y = edge(a)-t*(.091+.006*sin(24.*a))
            return fitted(a,y,.002+t*(.006+.003*sin(21.*a)))
        grid(pat,pat.fabric,flounce,16,112)
        line = [flounce((i/112-.5)*2.*pi,1.)[0] for i in range(112)]
        sewing.sweep(key,rim,BIND,line,[(.0025,.0025)]*len(line),segments=10,closed=True,side=(0.,1.,0.))


def rose_set(pat: Pattern) -> None:
    """Compact lined bralette and thin-strap bikini bottom. RoseSet remains the saved outfit ID."""
    open_bodice(pat)
    def briefs(a: float, t: float) -> Point:
        side = abs(sin(a))
        # Pull the side jersey smoothly up into the thin bikini hip strap so only
        # the narrow elastic strap wraps the outer hips while front & back panels cover cleanly.
        join = SWIM_JOIN+.077*smooth(.08,.78,side)+.003*smooth(.78,.98,side)
        top = BRIEF_BAND-.007
        return drape(pat,top+(join-top)*t,a)
    fitted_bottom(pat,briefs)
    # The original model omits the section covered by its sweater.
    # Overlap the waist insert with both elastic bands.
    def waist(a: float, t: float) -> Point:
        high = BRA_BAND+.011
        # Concentrate a few existing rows and columns around the navel.
        # The boundaries keep their original spacing at both elastic bands.
        centre = .625
        focus = 1.-smooth(.08,.23,abs(t-centre))
        a *= 1.-.81*focus*(1.-smooth(.09,.58,abs(a)))
        t = centre+(t-centre)*(.30+.70*smooth(.035,.19,abs(t-centre)))
        p,hub,_ = drape(pat,high+(BRIEF_BAND-.011-high)*t,a,-.003-.004*sin(pi*t)**2)
        if p[2]>=0.:
            return p,hub,1.
        x = p[0]
        y = p[1]-(high+(BRIEF_BAND-.011-high)*centre)
        # A shallow vertical oval with a softly lit lower rim. The depth
        # and warm shadow use the same skin weights through every pose.
        hollow = exp(-((x/.0038)**2+(y/.0080)**2))
        lip = exp(-((x/.0050)**2+((y+.007)/.0035)**2))
        depth = .0021*hollow-.00035*lip
        shade = .116*exp(-((x/.0029)**2+((y-.001)/.0065)**2))
        return (x,p[1],p[2]+depth),hub,1.-shade
    grid(pat,"ArmInsert",waist,48,144)
    # Bralette underband + sleek thin 6.5 mm bikini hip strap.
    cloth(pat,pat.accent,BRA_BAND+.010,BRA_BAND,.002)
    cloth(pat,pat.trim,BRA_BAND+.007,BRA_BAND+.005,.0028)
    cloth(pat,pat.accent,BRIEF_BAND-.004,BRIEF_BAND-.0105,.0022)
    cloth(pat,pat.trim,BRIEF_BAND-.006,BRIEF_BAND-.0078,.0030)


def neck(pat: Pattern) -> None:
    high = pat.name=="KnitDress"
    def collar(a: float, t: float) -> Point:
        y = 1.305-(.016 if not high else .024)*t
        if high:
            y += .019*(1.-t)
            return (.062*sin(a),y,.024-.061*cos(a)),(0.,y,.024),.96
        if pat.name in ("LilacDress","StrawberryDress"):
            y -= .037*t*max(0.,cos(a))*sin(3.*a)**2
        return drape(pat,y,a,.005)
    grid(pat,pat.trim,collar,10,100,arc=.51)


def bunny_hood(pat: Pattern) -> None:
    # Horseshoe sections around the existing hair, closing over the crown.
    # Taper to the nape and shoulder line, with all long locks tucked inside.
    key = pat.name
    def shell(a: float, t: float) -> Point:
        y = 1.257+.378*t
        rx = profile(y,[(1.257,.124),(1.301,.141),(1.38,.147),(1.486,.146),
                        (1.54,.135),(1.584,.111),(1.612,.08),(1.63,.046),(1.635,.025)])
        depth = profile(y,[(1.257,.106),(1.317,.138),(1.44,.163),(1.521,.158),
                           (1.579,.136),(1.611,.095),(1.63,.052),(1.635,.028)])
        z = .021
        if y>1.63:
            cap = max(0.,(1.635-y)/.005)**.5
            rx,depth = .046*cap,.052*cap
        aperture = .99*max(0.,1.-((y-1.422)/.165)**2)**.5
        theta = a*(1.-aperture/pi)
        folds = (1.-smooth(1.27,1.414,y))*(.006*sin(117.*y+2.*theta)+.003*sin(9.*theta-74.*y))
        folds += .0016*sin(theta*9.+t*3.)*sin(pi*t)
        y -= .06*max(0.,cos(theta))**2*(1.-smooth(1.257,1.33,y))
        hub = (0.,y,z)
        p = ((rx+folds)*sin(theta),y,z+(depth+folds)*cos(theta))
        return p,hub,.99+min(0.,folds)*17.-.085*exp(-((y-1.27)/.021)**2)
    grid(pat,"HoodShell",shell,96,112,arc=.94)
    # Rounded face binding and inset fleece piping turn the edge under.
    opening = .330/.378
    rim: list[V] = []
    for s in (-1.,1.):
        for k in range(80 if s<0 else 79):
            t = 1.-((79-k)/79 if s<0 else (k+1)/79)**2
            rim.append(shell(s*pi,opening*t)[0])
    sewing.sweep(key,"HoodLining",BIND,rim[:-1],[(.011,.008)]*(len(rim)-1),segments=24,closed=True,side=(0.,0.,1.))
    edge = [shell(a*pi,0.)[0] for a in (j/56.-1. for j in range(113))]
    sewing.sweep(key,"HoodShell",BIND,edge[:-1],[(.008,.009)]*(len(edge)-1),segments=18,closed=True,side=(0.,1.,0.))
    seam = [shell(0.,i/92.)[0] for i in range(93)]+[shell(pi,1.-i*(1.-opening)/22.)[0] for i in range(1,23)]
    sewing.sweep(key,"HoodShell",BIND,seam,[(.0024,.0024)]*len(seam),segments=10)
    # Short stuffed ears with curved tips and a smaller pink inner panel.
    for s in (-1.,1.):
        def ear(a: float, t: float) -> Point:
            k = (1.-cos(t*pi))*.5
            hub = (s*(.059+.042*k+.012*k*k),1.586+(.111 if s<0 else .102)*k,.012-.039*k*k)
            radius = .033*sin(pi*t)**.84
            p = sewing.add(hub,(radius*cos(a),-s*.49*radius*cos(a),.63*radius*sin(a)))
            return p,hub,.94+.06*sin(pi*t)
        grid(pat,"HoodShell",ear,40,36,arc=.148)
        def inner(a: float, t: float) -> Point:
            p,hub,_ = ear(-pi*.5+a*.21*sin(pi*t)**.54,.356+.485*t)
            return sewing.add(p,(0.,0.,-.0013)),hub,.99
        grid(pat,"HoodPink",inner,32,24,arc=.067)
    # When lowered, the hood gathers into folds around the shoulders.
    def cowl(a: float, t: float) -> Point:
        b = a*.75
        tuck = smooth(1.65,2.35,abs(b))
        width = .089+.044*sin(pi*t)+.018*t
        y = 1.292+.031*cos(pi*t)-.091*max(0.,cos(b))*t+.004*sin(4.*a+3.*t)-.044*tuck
        z = .024+(.081+.042*sin(pi*t)+.025*t)*cos(b)+.026*tuck
        return (width*sin(b),y,z),(0.,y,.024),.90+.10*sin(pi*t)
    grid(pat,"HoodDown",cowl,22,88)
    roll = [cowl((k/48.-1.)*pi,0.)[0] for k in range(97)]
    sewing.sweep(key,"HoodDown",BIND,roll,[(.012,.009)]*len(roll),segments=16,side=(0.,1.,0.))


def ornament(pat: Pattern) -> None:
    key = pat.name
    if key=="Hoodie":
        cloth(pat,pat.trim,.888,pat.hem,.003)
        def pocket(a: float, t: float) -> Point:
            return drape(pat,1.04-.128*t,(.155+.096*smooth(.08,.7,t))*a,.008)
        grid(pat,pat.fabric,pocket,16,44)
        for s in (-1,1):
            path = [drape(pat,1.276-.117*i/19,s*(.47+.14*i/19),.011)[0] for i in range(20)]
            sewing.sweep(key,"HoodieCord",BIND,path,[(.003,.003)]*20,segments=10)
            sewing.ellipsoid(key,"HoodieChrome",BIND,path[-3],path[-1],(.004,.004))
            ring = [sewing.add(path[0],(.006*cos(a),.006*sin(a),0.)) for a in (i*pi/12 for i in range(24))]
            sewing.sweep(key,"HoodieChrome",BIND,ring,[(.0018,.0018)]*24,segments=10,closed=True,side=(0.,0.,1.))
        bunny_hood(pat)
    if key=="SailorTop":
        sewing.bow(key,pat.accent,BowFrame(0.,1,0.,contact_surface(pat,pat.fabric)),(-.004,1.168,0.),.046)
        cloth(pat,pat.trim,.891,pat.hem,.002)
        cloth(pat,"SailorTape",.885,.881,.0035)
    if pat.hem>.8:
        return
    if key=="LilacDress":
        for i in range(4):
            pt = drape(pat,1.241-.06*i,0.,-.0008)[0]
            sewing.ellipsoid(key,"LilacPearl",BIND,pt,sewing.add(pt,(0.,0.,-.008)),(.0058,.0058),side=(0.,1.,0.))
    if key=="WeddingDress":
        cloth(pat,"WeddingTulle",WAIST,.693,.007,.022,.013)
        for i in range(-14,15):
            pt = drape(pat,1.027,i*.081,.009)[0]
            sewing.ellipsoid(key,"WeddingPearl",BIND,sewing.add(pt,(0.,-.004,0.)),sewing.add(pt,(0.,.004,0.)),(.004,.004))
    if key=="StrawberryDress":
        def apron(a: float, t: float) -> Point:
            return drape(pat,WAIST-t*(.378+.008*cos(7.*a)-.078*(a/pi)**4),a*.315,.006)
        grid(pat,pat.trim,apron,27,64)
    if key=="SwimDress":
        sewing.bow(key,pat.accent,BowFrame(0.,1,0.,contact_surface(pat,pat.fabric)),(-.004,1.194,0.),.044,.78)
    if key=="Swimsuit":
        return
    belt = pat.trim if key=="SwimDress" else pat.accent
    cloth(pat,belt,1.026,.99,.007)
    if key=="KnitDress":
        model.box(key,"KnitBuckle",(0.,WAIST,-.147),(.039,.029,.008),.003)
    elif key!="SwimDress":
        sewing.bow(key,pat.accent,FRONT,(-.148,WAIST,0.),.045 if key!="WeddingDress" else .062)
    width = {"KnitDress":.068,"StarryDress":.005,"WeddingDress":.075,"Sundress":.006}.get(key,.03)
    gather = .0 if key in ("KnitDress","StarryDress","Sundress") else .013
    cloth(pat,pat.fabric if key=="Sundress" else pat.trim,pat.hem+width,pat.hem-.008,.003,gather,.004 if gather else 0.)


def build(pat: Pattern) -> None:
    # Generate both arm inserts before projecting the shoulder straps.
    for side in (-1.,1.):
        sleeves(pat,side)
    if pat.name=="RoseSet":
        rose_set(pat)
    elif pat.name=="SailorTop":
        sailor_bodice(pat)
    elif pat.sleeve:
        cloth(pat,"HoodiePrint" if pat.name=="Hoodie" else pat.fabric,1.307,WAIST)
        neck(pat)
    else:
        open_bodice(pat)
    if pat.name not in FITTED:
        cloth(pat,pat.fabric,WAIST,pat.hem)
    if pat.name!="RoseSet":
        ornament(pat)
    for obj in model.groups[pat.name]:
        mesh = obj.data
        layer = mesh.color_attributes.get("AO")
        if not layer:
            layer = mesh.color_attributes.new("AO","FLOAT_COLOR","POINT")
            for point in layer.data:
                point.color = (1.,0.,0.,1.)
            mesh.color_attributes.active_color = layer
        sleeve = bool(obj.get("sleeve",False))
        # The pocket, binding and hem share one falloff in bind space.
        # Sleeves and the close-fitting pieces never pick up the hem motion.
        loose = not sleeve and pat.name not in FITTED and obj.active_material.name!="ArmInsert"
        for vert,point in zip(mesh.vertices,layer.data,strict=True):
            wave = smooth(0.,WAIST-pat.hem,WAIST-vert.co.z) if loose else 0.
            point.color = (point.color[0],float(sleeve),wave,1.)


if __name__=="__main__":
    for item in PATTERNS:
        build(item)
    model.finish("Outfits")
