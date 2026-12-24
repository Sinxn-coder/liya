"""Measure posed bone coordinates in centimetres before saving a comparison."""
import unreal as u
level = u.get_editor_subsystem(u.LevelEditorSubsystem)
actors = u.get_editor_subsystem(u.EditorActorSubsystem)
level.load_level("/Game/StudyV3/SalonMap")
actor = next(a for a in actors.get_all_level_actors() if a.get_actor_label()=="Liya")
comp = actor.get_component_by_class(u.SkeletalMeshComponent)
clip = u.load_asset("/Game/StudyV3/Liya/Liya_Anim")
u.log("LIYA mesh "+str(actor.get_actor_bounds(False)))
u.log("LIYA anim "+str(clip.get_play_length()))
height = comp.get_socket_location("J_Bip_C_Head").z
if 1 < height < 2:
    actor.set_actor_scale3d(u.Vector(111.5,111.5,111.5))
    corrected = comp.get_socket_location("J_Bip_C_Head").z
    u.log("LIYA corrected "+str(corrected))
    assert 130 < corrected < 175
    assert level.save_current_level()
comp.set_animation_mode(u.AnimationMode.ANIMATION_SINGLE_NODE)
comp.set_animation(clip)
for t in (0.0,0.32):
    comp.set_position(t,False)
    for bone in ("J_Bip_C_Head","J_Bip_C_Hips","J_Bip_R_Foot","J_Bip_L_Foot"):
        u.log("LIYA "+bone+" "+str(comp.get_socket_location(bone)))
    u.log("LIYA bounds "+str(actor.get_actor_bounds(False)))
