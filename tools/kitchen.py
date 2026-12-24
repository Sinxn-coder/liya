"""Blender kitchen set. Run interior.py with -- --kitchen."""
import bpy
from math import cos, sin, pi
from typing import TYPE_CHECKING
if TYPE_CHECKING:
    from tools.interior import block, vessel, material, mats, base, mesh, cord, loc

for name,color in dict(Steel="a6b6bd",Black="202635",Milk="fff4d7",Mint="74a99f",
        Ice="badee9",Brew="532811",Red="c43e2b",Lime="99b636",Citrus="f89629",
        Tomato="b71d18",Soup="ce6626",Green="286544",Cream="eac184",Ceramic="e2e7db",Chrome="b3c3c6",Gasket="454b4c",Sage="9aa995",Oil="667127",Ink="213345",Cork="af724b",Frost="d7e4df").items():
    material(name,color,.23 if name not in ("Lime","Citrus","Tomato") else .53)
mats["Steel"].node_tree.nodes.get("Principled BSDF").inputs["Metallic"].default_value=.75
finished=set()

def batch(name: str, pivot: tuple=(0,0,0)) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for item in bpy.context.scene.objects:
        if item not in finished:
            item.select_set(True)
    bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    item=bpy.context.object
    item.name=name
    bpy.context.scene.cursor.location=loc(*pivot)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    finished.add(item)

def tube(points: list,r: float,m: str) -> None:
    cord([loc(*p) for p in points],r,m)

def ring(x: float,y: float,z: float,r: float,m: str,t: float=.002) -> None:
    cord([loc(x+r*cos(i*pi/36),y,z+r*sin(i*pi/36)) for i in range(72)],t,m,True)

def fruit(x: float,y: float,z: float,r: float,m: str,h: float=1.) -> None:
    vessel(x,y,z,[(r*sin(i*pi/16),-r*h*cos(i*pi/16)) for i in range(17)],m)

def disc(x: float,y: float,z: float,r: float,h: float,m: str) -> None:
    vessel(x,y,z,[(0,0),(r,0),(r,h),(0,h)],m)

# Stainless sink with sloped walls and a rolled flange.
x,z=7.99,-3.22
verts,faces=[],[]
for k,(w,d,y) in enumerate([(.475,.263,1.001),(.473,.261,1.007),(.44,.234,1.007),(.431,.225,.997),(.403,.197,.817),(.383,.177,.791),(.064,.064,.779)]):
    for i in range(80):
        a=i*pi/40
        def edge(v: float) -> float:
            return (1 if v>=0 else -1)*abs(v)**(.095 if k<3 else .34)
        verts.append(loc(x+w*edge(cos(a)),y,z-d*edge(sin(a))))
        if k:
            u=(k-1)*80+i
            v=(k-1)*80+(i+1)%80
            faces.append((u,v,v+80,u+80))
mesh("Sink",verts,faces,"Steel")
block((x,.771,z),(.812,.016,.404),"Steel",.007)
disc(x,.78,z,.062,.003,"Black")
for r in (.021,.036,.05):
    ring(x,.784,z,r,"Steel",.003)
for u in (-1,1):
    for v in (-1,1):
        block((x+.437*u,1.001,z+.229*v),(.066,.007,.058),"Steel",.003)
for j in range(12):
    tube([(x+r*cos(j*pi/6),.784,z+r*sin(j*pi/6)) for r in (.013,.057)],.0018,"Steel")
batch("Basin")
disc(x,1,-3.57,.045,.027,"Steel")
tube([(x,1.02,-3.57)]+[(x,1.28+.17*sin(i*pi/40),-3.275-.295*cos(i*pi/40)) for i in range(41)],.018,"Steel")
disc(x,1.247,-2.98,.026,.064,"Steel")
disc(x,1.242,-2.98,.022,.006,"Black")
tube([(x,1.097,-3.57),(x+.074,1.097,-3.57),(x+.086,1.173,-3.54)],.012,"Steel")
for h in (1.03,1.082,1.137):
    ring(x,h,-3.57,.022,"Gasket",.001)
ring(x,1.261,-2.98,.026,"Brass",.0014)
for i in range(10):
    ring(x,1.273+i*.003,-2.98,.026,"Steel",.0007)
for s in (-1,1):
    fruit(x+.085+.005*s,1.17,-3.535,.004,"Red" if s==1 else "Indigo")
batch("Faucet")
disc(7.68,1,-2.893,.039,.025,"Steel")
disc(7.68,1.025,-2.893,.025,.069,"Steel")
batch("TapBase")
disc(0,0,0,.029,.018,"Chrome")
tube([(0,.009,0),(0,.009,.067)],.009,"Steel")
batch("Lever")
for u in (7.93,8.05):
    tube([(u,1.016,-3.474),(u,1.016,-2.883)],.005,"Steel")
for i in range(6):
    v=-3.05+i*.028
    tube([(7.926,1.022,v),(8.054,1.022,v)],.003,"Chrome")
batch("Bridge")
vessel(0,0,0,[(.009,-.47),(.012,-.08),(.012,0)],"Ice")
batch("Flow")
# Tumbler with weighted base.
vessel(0,0,0,[(0,0),(.037,0),(.039,.006),(.046,.14),(.045,.143),(.042,.143),(.034,.011),(0,.011)],"Ice")
batch("Tumbler")
disc(0,0,0,.035,.123,"Ice")
batch("Drink")

# Plugged glass ceramic hob.
block((9.34,1.024,-3.167),(1.03,.048,.718),"Steel",.021)
block((9.34,1.05,-3.167),(1.023,.011,.71),"Black",.005)
for u in (9.11,9.57):
    for v in (-3.325,-3.022):
        for r in (.117,.13):
            ring(u,1.056,v,r,"Steel",.0014)
for j in range(6):
    block((9.195+.059*j,1.056,-2.85),(.032,.002,.005),"Milk",.001)
disc(9.65,1.056,-2.853,.028,.018,"Steel")
batch("Hob")
for u in (9.035,):
    disc(u,1.056,-2.853,.028,.018,"Steel")
    block((u,1.074,-2.84),(.003,.002,.014),"Black",.001)
batch("Dial",(9.035,1.056,-2.853))
for r in (.119,.127,.134):
    ring(9.11,1.059,-3.022,r,"Red",.003)
batch("Heat")
x,z=9.11,-3.022
vessel(x,1.056,z,[(0,0),(.104,0),(.113,.01),(.116,.14),(.111,.142),(.105,.015),(0,.015)],"Mint")
ring(x,1.197,z,.114,"Steel",.004)
for s in (-1,1):
    tube([(x+s*.109,1.154,z-.036),(x+s*.166,1.154,z-.036),(x+s*.166,1.154,z+.036),(x+s*.109,1.154,z+.036)],.009,"Black")
disc(x,1.16,z,.108,.005,"Soup")
for i in range(17):
    fruit(x+.022*(i%4)*cos(i*4),1.165,z+.024*(i%4)*sin(i*4),.009,["Green","Cream","Red"][i%3],.38)
for s in (-1,1):
    for v in (-.033,.033):
        fruit(x+s*.115,1.154,z+v,.008,"Steel")
ring(x,1.079,z,.114,"Steel",.002)
batch("Pot")
vessel(0,0,0,[(0,0),(.029,.007),(.043,.025),(.047,.047),(.043,.047),(.039,.026),(.024,.011),(0,.006)],"Steel")
tube([(0,.035,.04),(0,.142,.105),(0,.165,.119)],.006,"Steel")
tube([(0,.145,.107),(0,.223,.154)],.014,"Walnut")
batch("Ladle")
disc(0,.034,0,.040,.004,"Soup")
batch("Scoop")
vessel(0,0,0,[(0,0),(.064,0),(.11,.046),(.117,.078),(.111,.08),(.103,.05),(.06,.009),(0,.01)],"Oak")
batch("Basket")
for u,end in [(9.35,-3.50),(6.79,-3.47)]:
    block((u,1.254,-3.775),(.146,.164,.034),"Milk")
    block((u,1.254,-3.734),(.079,.086,.064),"Black")
    tube([(u,1.254,-3.71),(u,1.254,-3.676),(u,1.23,-3.646),(u,1.096,-3.632),(u-.05,1.054,-3.614),(u-.13,1.027,end)],.009,"Black")
batch("Outlet")
# Espresso machine with portafilter, gauge, steam wand and drip grate.
x=6.86
block((x,1.035,-3.194),(.454,.07,.499),"Black",.024)
block((x,1.276,-3.341),(.441,.49,.246),"Mint",.052)
block((x,1.447,-3.159),(.447,.157,.374),"Mint",.033)
block((x,1.448,-2.971),(.408,.117,.018),"Steel",.009)
for u in (6.735,6.858,6.981):
    tube([(u,1.45,-2.971),(u,1.45,-2.945)],.029,"Black")
    tube([(u,1.45,-2.946),(u,1.45,-2.943)],.021,"Brass")
for j in range(15):
    block((6.69+.024*j,1.074,-3.087),(.012,.008,.22),"Steel",.003)
disc(x,1.326,-3.085,.061,.044,"Steel")
disc(x,1.305,-3.085,.011,.028,"Black")
tube([(x+.04,1.344,-3.085),(x+.201,1.344,-3.02)],.016,"Black")
tube([(6.698,1.39,-3.15),(6.698,1.215,-3.13),(6.658,1.169,-3.09)],.008,"Steel")
for u in (6.735,6.858,6.981):
    for j in range(11):
        a=pi*(j/12-.4)*1.4
        tube([(u+r*sin(a),1.45+r*cos(a),-2.94) for r in (.024,.029)],.0012,"Milk")
    tube([(u,1.45,-2.941),(u+.011,1.462,-2.94)],.0018,"Ink")
    fruit(u,1.45,-2.939,.003,"Steel")
for u in (6.73,6.99):
    for v in (-3.33,-3.03):
        tube([(u,1.514,v),(u,1.554,v)],.005,"Steel")
    tube([(u,1.551,-3.34),(u,1.551,-3.02)],.005,"Steel")
for u in (6.802,6.914):
    vessel(u,1.525,-3.174,[(0,0),(.045,0),(.043,.016),(.029,.078),(.031,.084),(0,.084)],"Milk")
    ring(u,1.54,-3.174,.044,"Indigo",.002)
batch("Espresso")
tube([(0,0,0),(0,0,.012)],.014,"Red")
batch("BrewSwitch")
vessel(0,0,0,[(0,0),(.042,0),(.049,.009),(.058,.109),(.052,.11),(.044,.016),(0,.016)],"Milk")
tube([(.049+.039*sin(i*pi/24),.056+.035*cos(i*pi/24),0) for i in range(25)],.007,"Milk")
for y in (.02,.026,.096):
    ring(0,y,0,.048+.009*y/.096,"Celadon",.0016)
batch("Mug")
disc(0,0,0,.046,.079,"Brew")
disc(0,.079,0,.047,.006,"Cream")
batch("Coffee")
disc(0,-.213,0,.003,.213,"Brew")
batch("Pour")
for i in range(5):
    vessel(10.32,1+.017*i,-3.26,[(0,0),(.094,0),(.139,.022),(.14,.029),(.099,.012),(0,.012)],"Milk")
    ring(10.32,1.029+.017*i,-3.26,.138,"Celadon")
batch("Plates")
for i in range(3):
    vessel(0,i*.026,0,[(0,0),(.043,0),(.078,.032),(.094,.085),(.09,.087),(.07,.035),(.042,.01),(0,.01)],"Celadon")
for i in range(3):
    ring(0,.086+i*.026,0,.092,"Brass",.0018)
batch("Bowls")
disc(0,0,0,.077,.004,"Soup")
batch("Serving")

from runpy import run_path
run_path(str(base/"tools/kitchen_tools.py"),init_globals=globals())
# Fridge and door are built around a local origin facing +Z.
block((0,.977,-.32),(.90,1.936,.098),"Milk",.034)
for s in (-1,1):
    block((s*.43,.976,-.005),(.065,1.928,.645),"Milk",.026)
for y in (.055,1.91):
    block((0,y,0),(.858,.079,.644),"Milk",.024)
for y in (.41,.76,1.099,1.43):
    block((0,y,0),(.816,.022,.53),"Steel",.01)
    block((0,y,.268),(.819,.036,.022),"Mint",.009)
block((0,.219,.233),(.787,.242,.034),"Mint",.018)
for h in (.414,.756,1.091,1.418):
    block((0,h,.286),(.79,.009,.016),"Steel",.003)
block((0,.217,.26),(.27,.035,.04),"Steel",.009)
for u in (-.38,.38):
    block((u,1.11,-.248),(.024,1.496,.02),"Ice",.006)
batch("ColdCase")
for i in range(6):
    u=-.33+i*.132
    for v in (-.12,.069):
        vessel(u,1.441,v,[(0,0),(.051,0),(.055,.023),(.055,.211),(.026,.251),(.024,.30),(0,.30)],["Milk","Citrus","Green"][i%3])
        disc(u,1.74,v,.028,.021,"Red")
        disc(u,1.516,v,.056,.081,"Cream")
        ring(u,1.553,v,.056,"Mint",.009)
for i in range(5):
    u=-.303+i*.15
    block((u,.892,-.054),(.127,.241,.148),["Mint","Cream","Red"][i%3],.008)
    block((u,.927,.021),(.1,.083,.005),"Milk",.002)
    disc(u,1.013,-.035,.024,.016,"Milk")
    for k in range(2):
        disc(u,1.11+.112*k,-.111,.067,.099,"Milk")
        disc(u,1.21+.112*k,-.111,.07,.011,"Mint")
for i in range(8):
    fruit(-.331+i*.094,.826,.15,.038,"Milk",1.4)
for i in range(6):
    for j in range(3):
        for y in (.482,1.171):
            fruit(-.325+i*.13,y,-.145+.145*j,.059,["Citrus","Tomato","Lime"][(i+j+int(y))%3])
block((0,.787,.15),(.792,.031,.109),"Cream",.014)
for i in range(8):
    ring(-.331+i*.094,.806,.15,.037,"Cream",.005)
for i in range(6):
    u=-.33+i*.132
    fruit(u,1.55,.125,.022,["Indigo","Citrus","Lime"][i%3])
    for j in range(4):
        ring(u,1.746+j*.004,.069,.028,"Milk",.001)
for i in range(5):
    u=-.303+i*.15
    for j in range(3):
        block((u,.898+j*.009,.025),(.067-.012*j,.003,.002),"Ink",.001)
    fruit(u,.941,.026,.018,"Citrus")
batch("Produce")
block((0,.976,.373),(.904,1.922,.119),"Mint",.048)
block((0,.972,.311),(.86,1.867,.014),"Gasket",.007)
block((0,.42,.434),(.89,.012,.008),"Steel",.003)
for y in (.744,1.51):
    block((-.338,y,.467),(.032,.035,.084),"Brass",.011)
block((-.338,1.127,.505),(.032,.819,.038),"Brass",.015)
block((.22,1.624,.436),(.211,.094,.01),"Black",.004)
for i in range(4):
    block((.174+.032*i,1.625,.442),(.018,.028,.003),"Ice",.001)
block((0,.972,.300),(.79,1.798,.012),"Frost",.005)
# Shallow inside door rails, clear of the occupied shelf depths.
for h in (.145,.871,1.506):
    block((0,h,.277),(.74,.016,.044),"Milk",.007)
    for s in (-1,1):
        block((s*.36,h+.039,.277),(.018,.087,.05),"Milk",.008)
    block((0,h+.068,.252),(.735,.033,.012),"Steel",.005)
    for i in range(6):
        u=-.284+.112*i
        block((u,h+.094,.277),(.089,.163,.032),["Cork","Sage","Mint","Red"][i%4],.011)
        block((u,h+.111,.260),(.061,.044,.003),"Cream",.001)
batch("ColdDoor",(.45,0,.315))
bpy.ops.wm.save_as_mainfile(filepath=str(base/".local/world/Kitchen.blend"))
bpy.ops.export_scene.gltf(filepath=str(base/"desktop/kitchen.glb"),export_format="GLB",export_yup=True)
