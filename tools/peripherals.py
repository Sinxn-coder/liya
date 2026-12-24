"""Workstation components. Y up, dimensions in metres. Loaded from workspace.py."""
from typing import TYPE_CHECKING
from math import sin, cos, pi, sqrt
import bpy

if TYPE_CHECKING:
    from tools.workspace import group,rail
    from tools.interior import loc,mesh,block,pillow,vessel,material,mats

material("Carbon","252933",.44)
material("Steel","9faab2",.27)
mats["Steel"].node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value=.82
material("Rubber","15171e",.79)
material("Cone","434950",.64)
material("PBT","f2ecdc",.46)
material("Mod","879a99",.43)
material("Legend","1d2530",.62)
material("Panel","0b1421",.18)


def driver(x:float,y:float,z:float,profile:list,mat:str)->None:
    # Revolved speaker parts face the seated listener.
    points,faces=[],[]
    for j,(radius,depth) in enumerate(profile):
        for i in range(64):
            a=i*pi/32
            points.append(loc(x+radius*cos(a),y+radius*sin(a),z-depth))
            if j:
                l=(j-1)*64+i
                r=(j-1)*64+(i+1)%64
                faces.append((l,l+64,r+64,r))
    mesh("Driver",points,faces,mat)


def chair()->None:
    # A sloping backrest with an integral padded lumbar support.
    pillow(2,.409,8.55,.554,.124,.492,0,"Linen")
    block((2,.35,8.55),(.482,.047,.437),"Carbon",.021)
    for side in (-1,1):
        x=2+.185*side
        rail([(x,.35,8.51),(x,.319,8.289),(x,.343,8.216),(x,.445,8.193),(x,.944,8.14)],.016,"Carbon")
    for layer,mat in [(0,"Linen"),(.026,"Carbon")]:
        v,f=[],[]
        for j in range(33):
            t=j/32
            for k in range(33):
                u=k/16-1
                x=2+u*(.237+.026*cos(2*pi*t)-.018*t)
                y=.454+t*.746-.034*u**6*(2*t-1)
                z=8.235-.124*t+.039*sin(pi*t*1.85)+u*u*.055-layer
                v.append(loc(x,y,z))
                n=len(v)-1
                if j and k:
                    f.append((n-34,n-33,n,n-1))
        shell=mesh("Back",v,f,mat)
        shell.modifiers.new("Padding","SOLIDIFY").thickness=.021
        if not layer:
            rail([(x,h,-z) for x,z,h in v[-33:]],.006,"Piping")
            for index in (0,32):
                rail([(x,h,-z) for x,z,h in v[index::33]],.006,"Piping")
    pillow(2,.631,8.273,.429,.154,.083,0,"Piping")
    pillow(2,1.121,8.154,.392,.147,.082,0,"Linen")
    vessel(2,.074,8.55,[(.057,0),(.056,.068),(.046,.086),(.04,.168)],"Carbon")
    vessel(2,.235,8.55,[(.027,0),(.027,.085),(.071,.094)],"Steel")
    for i in range(5):
        a=i*2*pi/5
        x,z=2+.288*cos(a),8.55+.288*sin(a)
        rail([(2,.154,8.55),(2+.157*cos(a),.124,8.55+.157*sin(a)),(x,.089,z)],.021,"Carbon")
        vessel(x,.039,z,[(.016,0),(.018,.056)],"Steel")
        for offset in (-.014,.014):
            bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.035,depth=.021,location=loc(x+offset,.035,z))
            obj=bpy.context.object
            obj.rotation_euler.y=pi/2
            obj.data.materials.append(mats["Rubber"])
            mod=obj.modifiers.new("Sidewall","BEVEL")
            mod.width=.005
            mod.segments=3
    rail([(2,.321,8.55),(1.805,.286,8.57),(1.713,.297,8.57)],.008,"Steel")
    block((1.709,.297,8.57),(.082,.018,.041),"Carbon",.008)
    bpy.ops.object.select_all(action="SELECT")
    group("Swivel")


def equipment()->None:
    # 32-inch 16:9 display with inset panel, cable run, hinge and ventilation.
    block((2,.814,10.115),(.321,.023,.213),"Carbon",.011)
    block((2,.828,10.115),(.282,.006,.173),"Steel",.002)
    block((2,1.026,10.186),(.069,.406,.049),"Steel",.018)
    block((2,1.161,10.148),(.136,.119,.084),"Carbon",.018)
    block((2,1.157,10.102),(.737,.427,.038),"Carbon",.014)
    block((2,1.161,10.081),(.716,.407,.007),"Panel",.003)
    block((2,.951,10.079),(.728,.014,.011),"Steel",.005)
    block((1.68,.951,10.072),(.012,.003,.003),"LED",.001)
    for j in range(37):
        block((1.769+.0128*j,1.359,10.124),(.005,.012,.007),"Rubber",.002)
    rail([(2.097,1.021,10.117),(2.077,.968,10.159),(2.039,.841,10.189),(2.05,.807,10.379),(2.08,.736,10.51)],.004,"Rubber")
    for x in (1.444,2.556):
        block((x,.815,10.051),(.155,.026,.183),"Rubber",.009)
        block((x,.962,10.051),(.172,.279,.191),"Walnut",.018)
        block((x,.962,9.955),(.164,.268,.021),"Carbon",.009)
        driver(x,.924,9.946,[(.069,0),(.069,.009),(.067,.012),(.059,.012)],"Steel")
        driver(x,.924,9.946,[(.06,.012),(.058,.018),(.054,.02),(.049,.017),(.047,.011)],"Rubber")
        driver(x,.924,9.946,[(.047,.011),(.022,.002),(.018,.009),(.011,.014),(.0001,.015)],"Cone")
        driver(x,1.042,9.946,[(.035,0),(.035,.009),(.033,.012),(.021,.012)],"Graphite")
        driver(x,1.042,9.946,[(.021,.012),(.018,.018),(.01,.024),(.0001,.026)],"Brass")
        for s in (-1,1):
            for t in (-1,1):
                driver(x+s*.054,.924+t*.053,9.946,[(.003,0),(.003,.004),(.0001,.005)],"Steel")
        block((x,.842,9.944),(.116,.009,.006),"Rubber",.003)
    # Laptop deck and hinged display. Keys remain individually addressable.
    block((2,.813,9.606),(.359,.013,.202),"Steel",.006)
    block((2,.819,9.534),(.117,.002,.052),"Graphite",.001)
    block((2,.820,9.534),(.115,.001,.050),"Steel",.0004)
    for side in (-1,1):
        block((2+side*.113,.824,9.696),(.076,.014,.014),"Graphite",.006)
        for i in range(18):
            block((2+side*.165,.820,9.566+i*.005),(.013,.001,.0014),"Carbon",.0004)
    block((2,.929,9.697),(.358,.216,.009),"Steel",.004)
    block((2,.929,9.692),(.355,.213,.003),"Carbon",.001)
    block((2,1.031,9.69),(.006,.004,.002),"Display",.001)
    block((1.991,1.031,9.69),(.002,.002,.002),"LED",.0006)
    # Low-profile ANSI keyboard with a recessed plate and contrast modifier keys.
    block((2,.814,9.612),(.309,.016,.113),"Carbon",.007)
    block((2,.823,9.612),(.305,.005,.109),"Steel",.002)
    block((2,.826,9.612),(.298,.004,.102),"Rubber",.002)


def keys()->None:
    rows=[
        "Esc 1 2 3 4 5 6 7 8 9 0 - = Back:2",
        "Tab:1.5 Q W E R T Y U I O P [ ] /:1.5",
        "Caps:1.75 A S D F G H J K L ; ' Enter:2.25",
        "Shift:2.25 Z X C V B N M , . ? Shift:2.75",
        "Ctrl:1.25 Win:1.25 Alt:1.25 Space:6.25 Alt:1.25 Fn:1.25 Menu:1.25 Ctrl:1.25"]
    for j,row in enumerate(rows):
        cursor=0.
        for i,name in enumerate(row.split()):
            label=name.split(":")[0]
            units=float(name.split(":")[1]) if ":" in name else 1.
            x=2+(.5*15-cursor-units*.5)*.01905
            cursor+=units
            z=9.612+(2-j)*.01905
            width=.01905*units-.00135
            color="Ochre" if label in ("Esc","Enter") else ("Mod" if units>1 and label!="Space" else "PBT")
            block((x,.83,z),(width,.009,.0177),color,.002)
            cap=bpy.context.object
            if label!="Space":
                bpy.ops.object.text_add(location=loc(x,.8346,z))
                glyph=bpy.context.object
                glyph.data.body=label
                glyph.data.align_x="CENTER"
                glyph.data.align_y="CENTER"
                glyph.data.size=.006 if len(label)==1 else .0045
                glyph.rotation_euler.z=pi
                glyph.data.materials.append(mats["Legend"])
                cap.select_set(True)
                bpy.ops.object.convert(target="MESH")
                bpy.context.view_layer.objects.active=cap
                bpy.ops.object.join()
            else:
                bpy.ops.object.convert(target="MESH")
            cap.name=f"Key_{j}_{i}"
            cap["legend"]=label
            bpy.ops.object.select_all(action="DESELECT")
        assert cursor==15
