"""Blender 4.5 background build for LIYA's local Free3 armature and action library."""
from math import sin, cos, tau, pi, radians
from pathlib import Path
import hashlib
import json
import bpy
from mathutils import Quaternion, Vector

ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / ".local/free3.glb"
OUTPUT = ROOT / ".local/world"
DIGITS = ("Index", "Middle", "Ring", "Little", "Thumb")
CONVERT = Quaternion((1, 0, 0), pi / 2)


def add_detail(name: str, t: float, angles: dict[str, Quaternion]) -> None:
    """Layer local joint rotations before foot locking and object IK."""
    moving = name in ("walk", "run")
    turning = name in ("left", "right")
    wave = name == "hello"
    envelope = sin(pi*t)**2
    cycle = tau*t
    stride = sin(cycle)
    if moving:
        drive = 1.45 if name == "run" else 1.0
    elif turning:
        drive = .78*envelope
    else:
        drive = .19

    def rotate(joint: str, axis: int, degrees: float) -> None:
        angles[joint] = angles[joint] @ Quaternion(Vector((axis==0,axis==1,axis==2)), radians(degrees))

    # Counter-rotation through the trunk, with less displacement at the head.
    follow = drive*sin(cycle-.45)
    rotate("J_Bip_C_Spine", 1, 1.8*follow)
    rotate("J_Bip_C_Chest", 1, -2.6*follow)
    rotate("J_Bip_C_UpperChest", 2, .85*drive*stride)
    rotate("J_Bip_C_Neck", 2, -.65*drive*stride)
    if wave:
        rotate("J_Bip_C_Chest", 1, 3.8*envelope)
        rotate("J_Bip_C_Neck", 2, -4.5*envelope)
    for side, sign in (("L",1),("R",-1)):
        prefix = "J_Bip_"+side+"_"
        phase = cycle + (pi if side=="R" else 0)
        greeting = envelope if wave and side=="R" else 0
        rotate(prefix+"Shoulder", 1, 2.6*sign*drive*sin(phase+.25))
        rotate(prefix+"Shoulder", 2, sign*(1.6*drive*cos(phase)-3*greeting))
        rotate(prefix+"LowerArm", 0, sign*3.4*drive*sin(phase-.23))
        rotate(prefix+"Hand", 2, sign*(4*drive*sin(phase-.7)+greeting*7*sin(3*phase)))
        rotate(prefix+"Hand", 1, 3*drive*cos(phase-.4)+greeting*6*cos(3*phase))
        if moving:
            # Only flex the toe during swing. Preserve the flat support foot.
            lift = max(0.,-cos(phase))
            rotate(prefix+"ToeBase", 0, -6*lift**3)
        for index, digit in enumerate(DIGITS):
            lag = index*.24
            pulse = sin(phase-lag-.5)
            flex = drive*6*pulse + 1.8*sin(phase*2-lag)
            if name=="talk":
                flex += 9*sin(2*phase-lag)+9
            if name=="run":
                flex += 14+index*1.8
            flex += greeting*(4*sin(3*phase-lag)-2)
            if digit=="Thumb":
                for joint, ratio in enumerate((.46,.56,.33),1):
                    rotate(prefix+digit+str(joint),1,sign*ratio*(flex+greeting*13))
                    rotate(prefix+digit+str(joint),2,sign*.35*flex)
                continue
            spread = (1.5-index)*(greeting*5.4+1.25*cos(phase-lag))
            rotate(prefix+digit+"1",1,sign*spread)
            for joint, ratio in enumerate((.49,.83,.47),1):
                rotate(prefix+digit+str(joint),2,sign*ratio*(flex+.7*sin(phase-joint*.28)))
            if index>=2:
                rotate(prefix+digit+"1",0,sign*(index-1)*(.85+flex*.12-greeting*.7))


def limb_controls(rig: bpy.types.Object, axes: dict[str, Quaternion]) -> None:
    """Keyable local offsets on the wrist, independent of the current action."""
    collection = bpy.data.collections.new("Limb driver transforms")
    bpy.context.scene.collection.children.link(collection)
    poses = json.loads((ROOT/"desktop/finger_poses.json").read_text())
    for side, sign in (("L",1), ("R",-1)):
        prefix = "J_Bip_"+side+"_"
        wrist = rig.pose.bones[prefix+"Hand"]

        def property_slider(label: str, lo: float, hi: float) -> None:
            wrist[label] = 0.0
            wrist.id_properties_ui(label).update(min=lo,max=hi,description="Additive angle in degrees")

        def drive(joint: str, label: str, axis: int, factor: float) -> None:
            helper = bpy.data.objects.new(side+" "+label+" "+joint,None)
            collection.objects.link(helper)
            helper.empty_display_size = .001
            helper.hide_render = True
            helper.rotation_mode = "AXIS_ANGLE"
            direction = axes[joint] @ Vector((axis==0,axis==1,axis==2))
            helper.rotation_axis_angle = (0.,*direction)
            driver = helper.driver_add("rotation_axis_angle",0).driver
            variable = driver.variables.new()
            variable.name = "angle"
            variable.type = "SINGLE_PROP"
            variable.targets[0].id = rig
            variable.targets[0].data_path = wrist.path_from_id()+'["'+label+'"]'
            driver.expression = "angle * "+str(radians(factor*sign))
            constraint = rig.pose.bones[joint].constraints.new("COPY_ROTATION")
            constraint.name = label
            constraint.target = helper
            constraint.owner_space = "LOCAL"
            constraint.target_space = "WORLD"
            constraint.mix_mode = "AFTER"

        palm = prefix+"Midcarpal"
        axes[palm] = rig.data.bones[palm].matrix_local.to_quaternion().inverted() @ CONVERT
        for label, joint, axis, lo, hi in (
            ("Forearm roll","LowerArm",0,-75,75),
            ("Wrist flexion","Hand",2,-45,50),
            ("Wrist deviation","Hand",1,-15,21),
            ("Midcarpal flexion","Midcarpal",2,-20,24),
            ("Midcarpal deviation","Midcarpal",1,-10,10),
        ):
            property_slider(label,lo,hi)
            drive(prefix+joint,label,axis,1.)
        property_slider("Palm cup",-8,20)
        for digit in DIGITS:
            thumb = digit=="Thumb"
            if not thumb:
                joint = prefix+digit+"Metacarpal"
                axes[joint] = rig.data.bones[joint].matrix_local.to_quaternion().inverted() @ CONVERT
                label = digit+" palm bend"
                property_slider(label,-6,16)
                drive(joint,label,2,1.)
            base = prefix+digit+"1"
            if digit in ("Ring","Little"):
                drive(base,"Palm cup",0,-.48 if digit=="Ring" else -1.)
            spread = digit+" spread"
            property_slider(spread,-25,55 if thumb else 24)
            drive(base,spread,1,-1.)
            if thumb:
                property_slider("Thumb opposition",-25,65)
                drive(base,"Thumb opposition",0,-1.)
            for segment, limit in enumerate((86,105,75),1):
                label = digit+" bend "+str(segment)
                property_slider(label,-35,limit)
                drive(prefix+digit+str(segment),label,1 if thumb else 2,1.)
        # Additive local controls on each foot, mirrored for abduction and roll.
        wrist = rig.pose.bones[prefix+"Foot"]
        for label, joint, axis, factor, lo, hi in (
            ("Hip flexion","UpperLeg",0,sign,-25,115),
            ("Hip abduction","UpperLeg",2,-1,-18,43),
            ("Hip rotation","UpperLeg",1,1,-32,42),
            ("Knee flexion","LowerLeg",0,-sign,0,135),
            ("Ankle dorsiflexion","Foot",0,sign,-46,26),
            ("Ankle roll","Foot",2,1,-14,20),
            ("Foot turn","Foot",1,1,-14,16),
            ("Toe bend","ToeBase",0,sign,-22,55),
        ):
            property_slider(label,lo,hi)
            drive(prefix+joint,label,axis,factor)
    for label, values in poses.items():
        action = bpy.data.actions.new("Hands_"+label)
        action.use_fake_user = True
        rig.animation_data.action = action
        for side, sign in (("L",1),("R",-1)):
            for i, digit in enumerate(DIGITS):
                thumb = digit=="Thumb"
                for segment in range(3):
                    name = "J_Bip_"+side+"_"+digit+str(segment+1)
                    pose = rig.pose.bones[name]
                    curl = radians(sign*values[i][segment])
                    q = Quaternion((0,0,1),curl)
                    if thumb:
                        q = Quaternion((0,1,0),curl) @ Quaternion((0,0,1),curl*(1.35 if segment==0 else .33))
                    if segment==0:
                        twist = -values[i][0]*.48 if thumb else values[5]*(0,.08,.48,1,0)[i]
                        q = Quaternion((1,0,0),radians(sign*twist)) @ Quaternion((0,1,0),radians(-sign*values[i][3])) @ q
                    pose.rotation_quaternion = axes[name] @ q @ axes[name].inverted()
                    pose.keyframe_insert(data_path="rotation_quaternion",frame=1,group=name)
        action.asset_mark()


def bake_capture(rig: bpy.types.Object, names: list[str], axes: dict[str, Quaternion], path: Path) -> None:
    """Make the procedural leg actions editable at the library's 30 fps."""
    rows = [json.loads(line) for line in path.read_text().splitlines()]
    if len(rows)<60 or any(len(row[4])!=4*len(names) for row in rows):
        raise ValueError(path)
    action = bpy.data.actions.new("LIYA_"+path.stem)
    action.use_fake_user = True
    rig.animation_data.action = action
    previous = {}
    for frame, (_,x,y,z,values) in enumerate(rows[::2],1):
        for i,bone in enumerate(names):
            v = values[i*4:i*4+4]
            axis = axes[bone]
            q = axis @ Quaternion((v[3],*v[:3])).normalized() @ axis.inverted()
            if bone in previous and q.dot(previous[bone])<0:
                q.negate()
            previous[bone] = q.copy()
            pose = rig.pose.bones[bone]
            pose.rotation_quaternion = q
            pose.keyframe_insert(data_path="rotation_quaternion",frame=frame,group=bone)
        hips = rig.pose.bones[names[0]]
        rest = rig.data.bones[names[0]]
        hips.location = rest.matrix_local.to_quaternion().inverted() @ (CONVERT @ Vector((x,y,z))-rest.head_local)
        hips.keyframe_insert(data_path="location",frame=frame,group=names[0])
    action.asset_mark()
    print("Baked",action.name,frame)


def build() -> None:
    if hashlib.sha256(MODEL.read_bytes()).hexdigest() != "a07a5bdf722963105821a578bdcac1a0ffc82eb4815a9ec6f1ecf1f58408c651":
        raise ValueError("Expected the reviewed Free3 GLB")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(MODEL), bone_heuristic="BLENDER")
    rig = next(obj for obj in bpy.context.scene.objects if obj.type=="ARMATURE")
    source = ROOT / "desktop/poses.json"
    data = json.loads(source.read_text())
    extra=OUTPUT/"extra-poses.json"
    if extra.exists():
        extended=json.loads(extra.read_text())
        assert extended["bones"]==data["bones"]
        data["clips"].update(extended["clips"])
    data["base_sha256"] = hashlib.sha256(source.read_bytes()).hexdigest()
    names = data["bones"]
    scene = bpy.context.scene
    scene.render.fps = 30
    import sys
    sys.path.insert(0,str(ROOT/"tools"))
    from hand_skin import refine
    OUTPUT.mkdir(exist_ok=True)
    refine(rig,OUTPUT)
    from lab_poses import add_poses
    add_poses(data,rig)
    rig.animation_data_create()
    # glTF bind rotations are identity. Cancel Blender's bone axis correction
    # so the local baked rotations can also drive the original Godot skin.
    axes = {n: rig.data.bones[n].matrix_local.to_quaternion().inverted() @ CONVERT for n in names}
    for name, clip in data["clips"].items():
        action = bpy.data.actions.new("LIYA_"+name)
        action.use_fake_user = True
        rig.animation_data.action = action
        rows = clip["samples"]
        for frame, row in enumerate(rows):
            angles = {}
            for i, bone in enumerate(names):
                j = 3+i*4
                x,y,z,w = row[j:j+4]
                angles[bone] = Quaternion((w,x,y,z)).normalized()
            if not clip.get("pose") and not clip.get("greeting") and not clip.get("folded"):
                add_detail(name,frame/(len(rows)-1),angles)
            for i, bone in enumerate(names):
                pose = rig.pose.bones[bone]
                pose.rotation_mode = "QUATERNION"
                axis = axes[bone]
                pose.rotation_quaternion = axis @ angles[bone] @ axis.inverted()
                pose.keyframe_insert(data_path="rotation_quaternion",frame=frame+1,group=bone)
                q = (axis.inverted() @ pose.rotation_quaternion @ axis).normalized()
                row[3+i*4:7+i*4] = [round(v,7) for v in (q.x,q.y,q.z,q.w)]
            hips = rig.pose.bones[names[0]]
            hips.location = axes[names[0]] @ Vector(row[:3])
            hips.keyframe_insert(data_path="location",frame=frame+1,group=names[0])
    limb_controls(rig,axes)
    for label in ("Balance","Karate"):
        path = OUTPUT/(label+".jsonl")
        if path.is_file():
            bake_capture(rig,names,axes,path)
    rig.animation_data.action = bpy.data.actions["LIYA_hello"]
    scene.frame_start = 1
    scene.frame_end = len(data["clips"]["hello"]["samples"])
    scene.frame_set(33)
    if bpy.data.actions.get("LIYA_Karate"):
        rig.animation_data.action = bpy.data.actions["LIYA_Karate"]
        scene.frame_end = int(rig.animation_data.action.frame_range.y)
        scene.frame_set(68)
    OUTPUT.mkdir(exist_ok=True)
    from articulation import controls
    controls(rig)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT/"Free3-Motion.blend"))
    target = OUTPUT / "free3-poses.json"
    target.with_suffix(".tmp").write_text(json.dumps(data,separators=(",",":")))
    target.with_suffix(".tmp").replace(target)
    print("Free3",len(names),"tracks",len(data["clips"]),"actions")


if __name__ == "__main__":
    build()
