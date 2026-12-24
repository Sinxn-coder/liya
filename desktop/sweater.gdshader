shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dye : source_color = vec3(1.);
uniform bool studio = false;
uniform vec3 window_tint = vec3(1.);
uniform bool replaced = false;
const int finish = -1;
#include "res://tee_pull.gdshaderinc"
#include "res://fabric_finish.gdshaderinc"
uniform float collar_reach = 0.;
uniform vec3 drift;
uniform vec2 sleeves;
uniform vec3 arm[8];
uniform vec4 resting_hand;
varying float hand_shadow;
uniform vec3 torso;
varying float facing;
varying float pressure;
varying float waist;
varying float welt;
varying float edging;

float stitched_line(float where, float width){
    float feather = max(fwidth(where)*.72,.00024);
    return 1.-smoothstep(width-feather,width+feather,abs(where));
}

float embroidery(vec2 uv, out float center){
    float r = length(uv);
    float a = atan(uv.y,uv.x+.000001);
    float shape = .0146+.0045*sin(a*5.)-.0013*cos(10.*a);
    center = 1.-smoothstep(.0032,.0047,r);
    return 1.-smoothstep(shape-.0012,shape+.00065,r);
}
varying float seam;
varying float cuff_knit;
uniform vec2 stride;
varying float fold;
varying float rib;
void vertex(){
    float h = UV2.y;
    float x = UV2.x;
    float along = abs(x);
    facing = 1.-smoothstep(.459,.495,COLOR.r);
    float cuff = smoothstep(.446,.468,along);
    welt = 1.-smoothstep(.856,.872,h);
    waist = (1.-smoothstep(.095,.181,along))*smoothstep(.838,.971,h)*(1.-smoothstep(1.073,1.191,h));
    float stress = -torso.x*(facing*2.-1.)+torso.z*sign(x);
    float phase = 77.*h+sin(19.*x+.3)*2.7+torso.y*15.*x;
    pressure = waist*(.18+clamp(stress,0.,.65))*(.7*sin(phase)+.3*sin(phase*1.59+7.*x));
    VERTEX += NORMAL*(.007*pressure+.0015*waist*sin(44.*x+11.*h));
    edging = along;
    float loose = smoothstep(.204,.34,along)*(1.-.94*cuff);
    float hem = 1.-smoothstep(.82,1.05,h);
    float side = smoothstep(-.03,.03,x);
    float bend = mix(sleeves.x,sleeves.y,side);
    float step_lift = mix(stride.x,stride.y,side);
    float sweep = sin(67.*h+23.*x+drift.z*100.);
    float wrinkle = sweep*hem;
    seam = 0.;
    cuff_knit = cuff;
    if(along>.195){
        int i = x<0. ? 0 : 4;
        vec3 upper = arm[i+1]-arm[i];
        vec3 lower = arm[i+2]-arm[i+1];
        if(length(lower)>.1){
            vec3 axis = normalize(lower);
            vec3 compression = normalize(axis-normalize(upper)+vec3(.0001));
            float inner = smoothstep(-.24,.95,dot(NORMAL,compression));
            float crease = 1.-smoothstep(.012,.105,abs(along-.33));
            float flow = 99.*along+15.*h+1.7*sin(51.*along+1.6*h);
            float tension = bend*crease*(.16+.84*inner);
            float gathering = smoothstep(.305,.434,along)*(1.-cuff);
            float pleat = sin(flow+bend*2.+dot(NORMAL,axis)*.62);
            wrinkle += loose*(tension*pleat+.46*gathering*sin(flow*.81+bend));
            VERTEX += arm[i+3]*(loose+.25*cuff);
            if(studio){
                float puff = smoothstep(.22,.366,along)*(1.-smoothstep(.438,.49,along));
                // Both faces of the turned cuff must expand away from
                // the arm. Their surface normals point in opposite directions.
                vec3 off = VERTEX-arm[i+2];
                vec3 radius = off-axis*dot(off,axis);
                vec3 outwards = radius/max(.002,length(radius));
                vec3 normal_plane = NORMAL-axis*dot(NORMAL,axis);
                vec3 radial = mix(normal_plane,outwards,smoothstep(.36,.438,along));
                float reach = side*collar_reach;
                VERTEX += axis*(.032+.034*reach)*cuff;
                VERTEX += radial*((.009*puff+.012*cuff)*(1.-.71*bend)+reach*(.016*puff+.016*cuff));
            }
            VERTEX += NORMAL*(.0014*wrinkle+.0011*tension);
            // Both upper and lower envelopes follow the animated elbow.
            for(int k=0;k<2;k++){
                vec3 start = arm[i+k];
                vec3 line = arm[i+k+1]-start;
                float t = clamp(dot(VERTEX-start,line)/max(.0001,dot(line,line)),0.,1.);
                vec3 delta = VERTEX-(start+line*t);
                float radius = k==0 ? mix(.044,.037,t) : mix(.037,.027,t);
                float correction = clamp(radius-length(delta),0.,.023);
                VERTEX += delta/max(.0001,length(delta))*correction*smoothstep(.195,.24,along);
            }
            NORMAL = normalize(NORMAL+axis*loose*.135*cos(flow)*tension);
        }
        seam = 1.-smoothstep(.0007,.0026,abs(along-.474));
        seam += 1.-smoothstep(.0007,.002,abs(along-.522));
    }
    VERTEX += hem*(drift+vec3(0.,step_lift*.012,0.))+NORMAL*(.0038*hem*wrinkle+.005*hem*step_lift);
    hand_shadow = 0.;
    if (x*resting_hand.w<0. && along>.30) {
        vec3 toward = resting_hand.xyz-VERTEX;
        float facing_hand = smoothstep(-.016,.023,dot(toward,NORMAL));
        hand_shadow = abs(resting_hand.w)*facing_hand*(1.-smoothstep(.025,.093,length(toward)));
    }
    fold = wrinkle;
    rib = (1.-smoothstep(.835,.858,h))+cuff;
    if (tee_transfer) {
        VERTEX = tee_position(VERTEX,CUSTOM0,UV,MODEL_MATRIX);
    }
}
void fragment(){
    if (replaced) discard;
    vec4 color = texture(paint,UV);
    if(color.a<.45) discard;
    float yarn = sin((UV.x+UV.y*.05)*1280.)*(1.-smoothstep(.00045,.002,fwidth(UV.x)));
    vec3 c = color.rgb*dye*vec3(.901,.672,.706)*(1.+.046*fold+.061*yarn*rib-.051*rib+.092*pressure);
    vec3 rose = vec3(.764,.422,.473)*dye;
    float ribbing = max(welt,cuff_knit);
    c = mix(c,rose*(1.+.065*yarn-.085*seam),ribbing*.62);
    float border = stitched_line(edging-.497,.0023)+stitched_line(edging-.504,.0011);
    float hemline = stitched_line(UV2.y-.855,.00125)*welt;
    vec3 cream = vec3(.96,.824,.729);
    c = mix(c,cream,clamp(.69*cuff_knit*border+.42*hemline,0.,1.));
    float tailor = stitched_line(UV2.y-.871,.00061)*(1.-smoothstep(.22,.26,edging));
    c *= 1.-.18*tailor*smoothstep(-.42,.32,sin(UV2.x*956.));
    // A small five-petal satin stitch on the left front. UV2 stays in
    // cloth space so the embroidery bends and stretches with the garment.
    vec2 flower = UV2-vec2(-.067,1.187);
    float heart;
    float petals = embroidery(flower,heart)*facing;
    float stitch = sin(1770.*length(flower))*(1.-smoothstep(.001,.003,length(fwidth(flower))));
    vec3 thread = mix(vec3(.985,.859,.841),vec3(.84,.35,.385),smoothstep(.005,.016,length(flower))*.46);
    c = mix(c,mix(thread,vec3(.87,.44,.13),heart)*(1.+stitch*.085),petals);
    float buds = 1.-smoothstep(.0023,.0034,length(flower-vec2(.019,.017)));
    buds += 1.-smoothstep(.0016,.0026,length(flower-vec2(.023,.009)));
    c = mix(c,cream,buds*facing);
    // Knit columns run along the sleeve, with paired Vs across the body.
    vec2 needle = mix(UV2.yx,UV2.xy,1.-smoothstep(.168,.24,edging))*vec2(324.,382.);
    float visible = 1.-smoothstep(.26,.72,max(fwidth(needle).x,fwidth(needle).y));
    float column = abs(fract(needle.x)-.5);
    float loop = sin((needle.y-column*.94)*6.2831853);
    float stitch_light = (.49*loop+.51*cos(needle.x*6.2831853))*visible;
    c *= 1.+.047*stitch_light;
    vec3 knit = texture(weave,UV*6.).rgb;
    knit.rg += vec2(.083,.062)*stitch_light;
    float nap = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    ALBEDO = c*(1.+.082*(knit.y-.5)+.15*nap);
    EMISSION = c*.025;
    ROUGHNESS = clamp(.86+.09*(knit.x-.5)+.04*rib,.72,.98);
    SPECULAR = .17;
    NORMAL_MAP = knit;
    NORMAL_MAP_DEPTH = .22+.125*rib;
    if(studio){
        if (tee_transfer) {
            vec3 face = cross(dFdx(VERTEX),dFdy(VERTEX));
            face *= inversesqrt(max(dot(face,face),1e-18));
            NORMAL = normalize(mix(face*sign(face.z),NORMAL,tee_at(8.38,9.43)));
        }
        vec3 key = normalize(mat3(VIEW_MATRIX)*vec3(-.78,.83,.41));
        vec3 fibre = normalize(NORMAL+vec3(knit.rg-.5,0.)*.084);
        float band = smoothstep(-.36,.79,dot(fibre,key));
        float detail = 1.+.028*fold+.022*yarn*rib-.054*seam+.055*pressure-.046*rib;
        detail += .03*stitch_light+.044*(knit.y-.5);
        vec3 pink = color.rgb*dye*mix(vec3(.87,.74,.91),vec3(1.,1.032,1.),band);
        pink = cloth_lustre(pink,fibre,VIEW,key,.46);
        // Paired teeth and tape follow the original painted centre line.
        float tape = (1.-smoothstep(.003,.008,edging))*facing;
        float teeth = .5+.5*cos(UV2.y*1180.+step(.0,UV2.x)*3.14159);
        float shine = 1.-smoothstep(.0004,.0022,abs(edging-.0024));
        float zip = (1.-smoothstep(.0003,.0019,abs(edging-.0024)));
        pink = mix(pink,pink*.72+vec3(.37,.31,.245)*shine*teeth+vec3(.09)*zip,tape);
        // Retain the painted zip and knit shading in a bright toon finish.
        ALBEDO = vec3(0.);
        SPECULAR = 0.;
        EMISSION = pink*detail*window_tint*(1.-.24*hand_shadow);
    }
}
