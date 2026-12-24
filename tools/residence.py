"""Blender 4.5, centimetre-scale joinery in a metre scene. Y is up in plans."""
import bpy
from pathlib import Path
from math import sin, cos, pi
from random import Random

root = Path(__file__).resolve().parents[1]
out = root/".local/world"
out.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(75)
palette = dict(Hinoki="ce9765", Chestnut="784830", Charcoal="39292a", Paper="f3e6d3",
               Clay="c7a983", Gold="d9ac65", Leaf="436459", Rust="a54329", Ink="294056",
               Pages="e8d7b6", Rice="ffe2ae", Straw="cbaf7f", Glass="adc9cc", Glaze="4b8c86", Cup="eead60", Iron="353835", Marble="e2dacc", Slate="42474a", Sprig="688345", Granite="837f76", Moss="698046", Deck="ffffff", Pond="236361", Bark="573b31")
batches: dict = {}

def board(x:float,y:float,z:float,w:float,h:float,d:float,m:str)->None:
    v,f=batches.setdefault(m,([],[]))
    n=len(v)
    v.extend((x+i*w/2,-z+j*d/2,y+k*h/2) for k in (-1,1) for j in (-1,1) for i in (-1,1))
    f.extend(tuple(n+i for i in face) for face in ((0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)))

def turn(x:float,y:float,z:float,profile:list,m:str)->None:
    v,f=batches.setdefault(m,([],[]))
    n=len(v)
    for k,(r,t) in enumerate(profile):
        for i in range(48):
            a=i*pi/24
            v.append((x+r*cos(a),-z+r*sin(a),y+t))
            if k:
                u=n+(k-1)*48
                l,b=u+i,u+(i+1)%48
                f.append((l,b,b+48,l+48))

def partition(x:float,z:float,w:float,d:float)->None:
    board(x,1.6,z,w,3.2,d,"Paper")
    for y,h,s,m in ((.067,.134,.04,"Chestnut"),(.154,.018,.052,"Hinoki"),(2.58,.062,.054,"Chestnut"),(3.055,.24,.085,"Charcoal")):
        board(x,y,z,w+s,h,d+s,m)
    for i in range(round(max(w,d)/1.6)+1):
        t=i/round(max(w,d)/1.6)-.5
        board(x+t*(w if w>d else 0),1.55,z+t*(d if d>w else 0),.205,3.1,.205,"Chestnut")

for spec in [(-6,3.5,.16,15),(11,.45,.16,8.9),(11,8.65,.16,4.7),(2.5,11,17,.16),(8.5,-4,5,.16)]:
    partition(*spec)
for side in (-1,1):
    partition(side*3.6,5,4.8,.15)
    partition(6,side*2.6,.15,3)
    partition(6,side*2+7,.15,2.3)
    for j in range(3):
        x=side*(2+j*1.6)
        board(x,.135,-4,1.6,.27,.17,"Chestnut")
        board(x,.279,-4,1.6,.034,.27,"Hinoki")
        board(x,1.44,-4,1.59,2.3,.008,"Glass")
        board(x,2.86,-4,1.6,.61,.13,"Clay")
        for i in range(13):
            board(x-.75+i*.125,2.86,-3.91,.027,.52,.052,"Chestnut")
        for i in range(1,4):
            board(x-.8+i*.4,1.42,-3.98,.024,2.3,.048,"Chestnut")
        for y in (.47,.53,1.89,2.32,2.53):
            board(x,y,-3.98,1.6,.025,.048,"Chestnut")
    for i in range(4):
        board(side*(1.2+i*1.6),1.6,-4,.133,3.2,.23,"Charcoal")
    for i in range(17):
        board(side*(1.42+i*.191),1.34,5,.034,2.4,.222,"Hinoki")
board(0,2.959,-4,12,.42,.235,"Charcoal")
board(0,2.713,-4,12,.064,.28,"Chestnut")
for x,w,z,d in ((0,12,3.5,15),(8.5,5,1,10)):
    board(x,3.26,z,w,.14,d,"Paper")
    for i in range(w*4):
        board(x-w/2+i*.25,3.17,z,.038,.058,d,"Hinoki")
    for i in range(d//2+1):
        board(x,3.04,z-d/2+i*2,w,.208,.146,"Chestnut")
for i in range(12):
    board(0,0,-4.12-i*.16,12,.05,.154,"Chestnut")
for i in range(3):
    board(-2,.02,-1.4+i*1.4,4.1,.04,1.392,"Straw")
    for sign in (-1,1):
        board(-2,.04,-1.4+i*1.4+sign*.661,4.1,.005,.062,"Leaf")
for j in range(41):
    board(-5.87,1.52,-3.71+j*.207,.089,2.91,.04,"Hinoki")
board(-5.815,1.86,.3,.055,1.814,3.073,"Charcoal")
# Library with recessed plinth, sliding fronts, gilt spines and tea niche.
board(4.9,1.2,-3.04,1.86,2.4,.06,"Charcoal")
for x in (4,5.8):
    board(x,1.2,-2.799,.054,2.4,.51,"Chestnut")
for y in (.1,.91,1.454,1.908,2.38):
    board(4.9,y,-2.8,1.85,.048,.521,"Chestnut")
for x in (4.46,5.34):
    board(x,.51,-2.575,.869,.744,.049,"Hinoki")
    for j in range(21):
        board(x-.4+j*.04,.51,-2.544,.022,.71,.019,"Chestnut")
    board(x,.724,-2.517,.18,.018,.034,"Gold")
for y in (1.478,1.932):
    x=4.04
    while x<5.68:
        w=rng.uniform(.032,.085)
        h=rng.uniform(.22,.366)
        m=rng.choice(["Leaf","Pages","Ink","Rust","Charcoal"])
        z=rng.uniform(-2.728,-2.774)
        board(x+w/2,y+h/2,z,w,h,.267,m)
        for t in (.034,h-.033,h-.049):
            board(x+w/2,y+t,z+.135,w*.89,.005,.004,"Gold")
        x+=w+.004
for x,h in ((4.32,.29),(4.53,.21),(5.5,.36)):
    turn(x,.934,-2.769,[(.05,0),(.069,.02),(.092,h*.45),(.084,h*.61),(.033,h*.85),(.031,h),(.024,h),(.023,h*.83)],"Glaze")
for x,z in ((-1.42,0),(3,2)):
    turn(x,2.44,z,[(.01,.25),(.01,.75)],"Charcoal")
    turn(x,2.44,z,[(.36*cos(i*.065),.233*sin(i*.065)) for i in range(-21,22)],"Rice")
    for i in range(-10,11):
        a=i*.132
        turn(x,2.44,z,[(.363*cos(a),.233*sin(a)+j) for j in (-.003,.003)],"Chestnut")
# Hollow footed yunomi. Independent origin for a wrist attachment.
turn(0,0,0,[(.001,.007),(.031,.007),(.032,0),(.037,0),(.037,.009),(.044,.018),(.048,.044),(.05,.094),(.051,.1),(.049,.103),(.046,.102),(.044,.098),(.042,.042),(.035,.018),(.001,.016)],"Cup")
for x,z in ((8.58,2.9),(0,8)):
    turn(x,2.44,z,[(.009,.22),(.009,.75)],"Charcoal")
    turn(x,2.44,z,[(.36*cos(i*.065),.233*sin(i*.065)) for i in range(-21,22)],"Rice")
board(8.5,.37,-3.27,4.6,.73,1,"Charcoal")
for x,w in ((6.87,1.34),(9.62,2.36)):
    board(x,.822,-3.27,w,.18,1,"Charcoal")
for i in range(6):
    x=6.6+i*.76
    for j in range(3):
        y=.24+j*.27
        board(x,y,-2.739,.748,.261,.061,"Leaf")
        board(x,y+.082,-2.687,.218,.015,.045,"Gold")
    board(x,2.22,-3.59,.748,.86,.55,"Chestnut")
    for k in range(2):
        board(x-.186+k*.372,2.22,-3.302,.363,.85,.038,"Hinoki")
        board(x-.186+k*.372,1.864,-3.27,.105,.014,.036,"Gold")
board(8.5,1.389,-3.819,4.61,.784,.05,"Clay")
board(8.5,1.79,-3.47,4.574,.018,.044,"Rice")
for x,w in ((6.84,1.38),(9.65,2.4)):
    board(x,.96,-3.23,w,.08,1.16,"Marble")
for z,d in ((-3.638,.344),(-2.816,.332)):
    board(7.99,.96,z,.92,.08,d,"Marble")
# Sink and appliances are editable parts of Kitchen.blend.
# Folded leaf sprays, instanced by the garden renderer.
for i in range(13):
    a=i*2.4
    r=rng.uniform(.025,.179)
    x,z=r*cos(a),r*sin(a)
    y=rng.uniform(-.094,.092)
    v,f=batches.setdefault("Sprig",([],[]))
    n=len(v)
    v.extend((x+t*cos(a)-b*sin(a),-z+t*sin(a)+b*cos(a),y+h) for t,b,h in
             [(0,0,0),(.075,-.04,.014),(.068,0,.031),(.15,0,.012),(.075,.04,.014)])
    f.extend(tuple(n+j for j in face) for face in [(0,1,2),(1,3,2),(2,3,4),(0,2,4)])
# Standing-seam roof over the long gallery. Keep the stairwell clear.
for x,w,z,d in ((0,13.36,3.48,16.9),(9,5.36,.37,10.68)):
    board(x,3.33,z,w,.16,d,"Charcoal")
    board(x,3.44,z,w+.12,.074,d+.15,"Slate")
    for i in range(round(w/.36)):
        board(x-w/2+.18+i*.36,3.488,z,.023,.035,d+.15,"Slate")
    board(x,3.324,z-d/2,w,.038,.04,"Hinoki")
for j in range(4):
    board(0,3.22+j*.03,-4.2-j*.21,12.7,.087,.206,"Chestnut")
# Weathered irregular shoreline and stepping stones.
def rock(x:float,z:float,w:float,d:float,h:float)->None:
    v,f=batches.setdefault("Granite",([],[]))
    n=len(v)
    shape=[rng.uniform(.82,1.15) for _ in range(12)]
    for k,(r,t) in enumerate([(1,-.073),(.97,.4*h),(.8,.91*h),(.49,h),(.001,h)]):
        for j,q in enumerate(shape):
            a=j*pi/6
            v.append((x+r*w*cos(a)*q,-z+r*d*sin(a)*q,t+rng.uniform(-.006,.006)))
            if k:
                b=n+(k-1)*12
                l,p=b+j,b+(j+1)%12
                f.append((l,p,p+12,l+12))
for i in range(11):
    rock(sin(i)*.28,-6.3-i*.7,.523,.342,.014)
for i in range(45):
    a=i*2*pi/45
    rock(4+2.5*cos(a),-8+1.81*sin(a),rng.uniform(.21,.42),.28,rng.uniform(.09,.4))
for j in range(38):
    rock(rng.uniform(-12,12),rng.uniform(-13,-11.7),.87,.68,rng.uniform(.34,1.18))
# Boundary earth and grass, pond and tree silhouettes.
board(0,-.13,0,38,.2,38,"Moss")
board(2.5,-.075,3.5,17,.152,15,"Deck")
v,f=batches.setdefault("Pond",([],[]))
v.append((4,8,-.005))
for j in range(128):
    a=j*pi/64
    v.append((4+2.53*cos(a),8+1.84*sin(a),-.005))
    f.append((0,j+1,(j+1)%128+1))
for x in range(-18,19):
    board(x,1,-14,.995,2,.13,"Clay")
    board(x,2.044,-14,1,.088,.28,"Slate")
    board(x-.5,1,-13.92,.083,2,.11,"Chestnut")
def branch(points:list)->None:
    v,f=batches.setdefault("Bark",([],[]))
    n=len(v)
    for k,(x,y,z,r) in enumerate(points):
        for j in range(10):
            a=j*pi/5
            v.append((x+r*cos(a),-z+r*sin(a),y))
            if k:
                b=n+(k-1)*10
                u,t=b+j,b+(j+1)%10
                f.append((u,t,t+10,u+10))
for i in range(-4,5):
    x=i*3.35-.7
    z=-10+sin(i*23.79)*1.16
    branch([(x,-.06,z,.295),(x+.08,.23,z,.195),(x-.046,1.448,z+.091,.158),(x,2.18,z,.12),(x+.33,2.98,z,.059),(x+.267,3.91,z,.024)])
    for j in range(11):
        a=2.4*j
        h=1.62+j*.11
        c,s=cos(a),sin(a)
        branch([(x,h,z,.081),(x+c*.48,h+.583,z+s*.48,.066),(x+c*1.006,h+.767,z+s*1.006,.048),(x+c*1.335,h+1.31,z+s*1.335,.03),(x+c*1.926,h+1.63,z+s*1.926,.009)])
        for sign in (-1,1):
            branch([(x+c*1.006,h+.767,z+s*1.006,.038),(x+c*1.36-sign*s*.34,h+1.04,z+s*1.36+sign*c*.34,.026),(x+c*1.468-sign*s*.746,h+1.364,z+s*1.468+sign*c*.746,.008)])
for i in range(2):
    x,z=-2.7-i*1.68,-7-i*1.38
    turn(x,0,z,[(.351,0),(.324,.067),(.242,.12),(.195,.12),(.119,.204),(.101,.632),(.174,.731),(.298,.789),(.279,.851)],"Slate")
    board(x,1.04,z,.311,.391,.311,"Rice")
    for a in (-1,1):
        for b in (-1,1):
            board(x+a*.17,1.04,z+b*.17,.047,.424,.047,"Slate")
    turn(x,1.227,z,[(.46,0),(.467,.032),(.314,.072),(.208,.112),(.104,.19),(.064,.194),(.083,.273),(.001,.349)],"Slate")
def cup_handle() -> None:
    # D-shaped ceramic loop with rounded shoulders and flared roots.
    v, f = batches["Cup"]
    start = len(v)
    path = [(.046+i*.003,.094,.009-.002*sin(pi*i/20)) for i in range(11)]
    for i in range(1,17):
        a = pi*i/32
        path.append((.076+.018*sin(a),.076+.018*cos(a),.007))
    for i in range(1,13):
        path.append((.094,.076-i*.003,.007))
    for i in range(1,17):
        a = pi*i/32
        path.append((.076+.018*cos(a),.040-.018*sin(a),.007))
    for i in range(1,11):
        path.append((.076-.0031*i,.022,.007+.002*(i/10)**2))
    for k,(x,y,radius) in enumerate(path):
        left,right = path[max(0,k-1)],path[min(k+1,len(path)-1)]
        dx,dy = right[0]-left[0],right[1]-left[1]
        length = (dx*dx+dy*dy)**.5
        for i in range(24):
            a = pi*i/12
            v.append((x-radius*cos(a)*dy/length,-radius*sin(a)*1.18,y+radius*cos(a)*dx/length))
            if k:
                n = start+(k-1)*24
                j,h = n+i,n+(i+1)%24
                f.append((j,h,h+24,j+24))


cup_handle()
for name,(vertices,faces) in batches.items():
    data=bpy.data.meshes.new(name)
    data.from_pydata(vertices,[],faces)
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(*[(c/255)**2.2 for c in bytes.fromhex(palette[name])],1)
    shader.inputs["Roughness"].default_value=.22 if name in ("Glaze","Gold","Glass") else .69
    if name=="Gold":
        shader.inputs["Metallic"].default_value=.8
    data.materials.append(mat)
    if name=="Cup":
        for polygon in data.polygons:
            polygon.use_smooth = True
        shader.inputs["Roughness"].default_value=.22
    if name not in ("Glass","Rice","Glaze","Sprig","Granite","Cup","Bark","Pond"):
        mod=obj.modifiers.new("Eased edges","BEVEL")
        mod.width=.003
        mod.segments=2
        mod.harden_normals=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=2)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Residence.blend"))
bpy.ops.export_scene.gltf(filepath=str(root/"desktop/residence.glb"),export_format="GLB",export_yup=True)
