"""Free3 idle performance. Positions are in skeleton metres at 30 Hz."""
from math import pi, radians, sin, sqrt, tau
import bpy
from mathutils import Vector, Quaternion
from gestures import write, pitch, yaw, roll, smooth
from support import arm, frame


def bend(to: Vector, pole: Vector, upper: float, lower: float) -> Vector:
    if to.length > upper+lower:
        raise ValueError(f"Studio target too far by {to.length-upper-lower:.5f} m")
    axis = to.normalized()
    along = (to.length_squared+upper**2-lower**2)/(2*to.length)
    return axis*along+(pole-pole.project(axis)).normalized()*sqrt(max(0.,upper**2-along**2))


def perform(data: dict, rig: object) -> None:
    def rest(i: int) -> Vector:
        p = rig.data.bones[data["bones"][i]].head_local
        return Vector((p.x,p.z,-p.y))

    def envelope(t: float, a: float, b: float, c: float, d: float) -> float:
        return smooth(a,b,t)*smooth(d,c,t)

    # Evaluate the actual sock surface under the ankle and toe rotations.
    # A rigid heel-to-toe radius buries the far toes when the heel rises.
    body = bpy.data.objects["Body"]
    to_rig = rig.matrix_world.inverted() @ body.matrix_world
    soles: list[list[tuple[Vector, float]]] = [[], []]
    for vertex in body.data.vertices:
        point = to_rig @ vertex.co
        if point.z > .037:
            continue
        p = Vector((point.x,point.z,-point.y))
        side = int(p.x>0.)
        toe_index = body.vertex_groups[data["bones"][9+side*7]].index
        weight = sum(g.weight for g in vertex.groups if g.group==toe_index)
        soles[side].append((p-rest(8+side*7),weight))

    def clearance(side: int, foot: Quaternion, toes: Quaternion) -> float:
        pivot = rest(9+7*side)-rest(8+7*side)
        return -min((foot @ v.lerp(pivot+toes @ (v-pivot),w)).y
                    for v,w in soles[side])

    rows: list[list[float]] = []
    frames = 444
    for f in range(frames+1):
        t = f/30.
        row = data["clips"]["rest"]["samples"][0].copy()
        for i in range(52):
            write(row,i,Quaternion())
        along = tau*f/frames
        chest = envelope(t,2.17,3.09,5.12,6.16)
        back = envelope(t,5.93,7.52,12.14,13.61)
        lift = envelope(t,6.31,7.61,11.86,13.4)
        dip = envelope(t,4.76,5.40,5.57,6.60)
        side = (envelope(t,5.81,6.64,7.08,7.81)-envelope(t,7.46,8.12,8.36,8.94)
                -envelope(t,8.58,9.38,10.5,11.65)+envelope(t,11.29,12.24,12.65,13.55))
        drift = .007*sin(along*2)-.022*chest-.053*lift
        root = Vector((drift,.888-.007*dip-.003*lift+.0014*sin(4*along),-.004*chest+.008*lift))
        row[:3] = list(root-rest(0))
        hips = yaw(.074*chest-.113*lift) @ roll(.047*chest+.059*lift)
        write(row,0,hips)
        for i in (1,2,3):
            q = pitch(-.036*dip-.013*back) @ roll(.055*side-.014*lift-.021*chest) @ yaw(-.055*chest+.049*back)
            write(row,i,q)
        nod = envelope(t,3.78,4.41,4.72,5.41)
        tilt = envelope(t,1.83,2.53,2.84,3.67)-envelope(t,3.4,4.43,4.72,5.52)
        head = (yaw(-.131*tilt+.093*side+.035*sin(3*along))
                @ pitch(.059*nod-.142*dip+.026*sin(4*along))
                @ roll(.204*tilt+.248*side+.018*sin(2*along)))
        neck = Quaternion().slerp(head,.43)
        write(row,4,neck)
        write(row,5,neck.inverted() @ head)
        for j in range(2):
            s = 2*j-1
            k = 6+7*j
            hip = root+hips @ (rest(k)-rest(0))
            rock = lift if j else 0.
            toe = yaw(-s*(.058+.12*rock)) @ pitch(-.51*rock)
            toes = pitch(.50*rock)
            pivot = Vector((0.,-.1,-.136))
            ankle = Vector((s*.068-.062*rock,0.,.026+.067*rock))
            ankle += pivot-toe @ pivot
            ankle.y = clearance(j,toe,toes)+.00055+.015*sin(pi*rock)**2
            target = ankle-hip
            upper = rest(k+1)-rest(k)
            lower = rest(k+2)-rest(k+1)
            thigh = bend(target,Vector((s*.175+.104*rock,0.,-1.)),upper.length,lower.length)
            qa = upper.rotation_difference(thigh)
            qb = lower.rotation_difference(target-thigh)
            write(row,k,hips.inverted() @ qa)
            write(row,k+1,qa.inverted() @ qb)
            write(row,k+2,qb.inverted() @ toe)
            write(row,k+3,toes)
            # Bring the elbow forward before laying the fingers over the knit.
            h = chest if j else 0.
            join = envelope(t,5.81+.22*j,7.38+.19*j,12.14-.13*j,13.62-.11*j)
            sweep = sin(h*pi)
            swing = sin(join*pi)
            hand = Vector((s*(.112+.013*sin(2*along+.2*j)), -.411, -.022+.016*sin(3*along)))
            hand = hand.lerp(Vector((-.027-.044*dip,-.034-.029*dip,-.144)),h)
            hand += Vector((s*.061,.003,-.172))*sweep
            hand = hand.lerp(Vector((-s*.050,-.356,.164+.022*s)),join)
            hand += Vector((s*.1,.019,.076))*swing
            pole = Vector((s*.64,-1.,.94)).lerp(Vector((s*.67,-1.,-.2)),h)
            pole = pole.lerp(Vector((s,-.38,.67)),join)
            arm_id = 10+7*j
            first = bend(hand,pole,(rest(arm_id+1)-rest(arm_id)).length,(rest(arm_id+2)-rest(arm_id+1)).length)
            palm = frame(Vector((.33,-s,-.047)),Vector((s,.11,.09)))
            mid = frame(Vector((-.36,.66,-.87)),Vector((.81,.42,-.09)))
            high = frame(Vector((-.817,.572,.073)),Vector((-.32,-.27,-1.)))
            palm = palm.slerp(mid,h).slerp(mid.slerp(high,h),h)
            behind = frame(Vector((-.81,-s*.64,.034)),Vector((0.,.17,1.)))
            palm = palm.slerp(behind,join)
            arm(row,j,first,hand-first,palm,Quaternion())
            for digit in range(5):
                k = 21+j*16+digit*3
                curl = envelope(t-.031*(3-digit),2.33,3.07,5.03,6.12) if j else 0.
                pressure = join*(.7+.3*sin(3*along-.2*digit))
                spread = (5.,1.,-2.,-6.,6.)[digit]
                for l in range(3):
                    idle = (5.+digit*2.8+1.2*sin(3*along+.72*j-.51*digit))
                    amount = idle+pressure*(5.+2.5*digit)
                    resting = amount*(.68,1.,.52)[l]
                    grip = (49.,71.,42.)[l]+digit*3.
                    angle = radians(resting+curl*(grip-resting))
                    q = roll(-s*angle)
                    if l==0:
                        q = yaw(s*radians(spread*(1.-.51*pressure))) @ q
                    if digit==4:
                        thumb = radians((23.,22.,17.)[l])
                        q = yaw(-s*(.086+thumb*curl)) @ roll(-s*(.084+thumb*curl*(1.35 if l==0 else .33)))
                    write(row,k+l,q)
        rows.append(row)
    data["clips"]["studio"] = {"samples":rows,"pose":True,"stride":0.}
