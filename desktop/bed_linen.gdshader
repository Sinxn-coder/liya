shader_type spatial;
render_mode unshaded;
#include "res://pastel_fabric.gdshaderinc"
#include "res://daylight.gdshaderinc"

uniform sampler2D sky_art : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bunny_art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool pillow_print;

uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint;
uniform bool timber;
uniform bool rosewood;
uniform bool blanket;
uniform bool duvet;
uniform sampler2D offsets : filter_linear, repeat_disable;
uniform sampler2D sleeper : filter_linear, repeat_disable;
uniform bool in_use;
uniform vec3 bed_load;
uniform vec2 cuff_slip;
uniform vec4 sleep_head;
uniform vec4 hold_a;
uniform vec4 hold_b;
uniform vec3 seam_a;
uniform vec3 seam_b;
uniform float draw_height;
uniform float turnback;
uniform bool cuff;
uniform bool mattress;
uniform bool topper;
uniform bool pillow;
uniform bool panel;
uniform vec3 cushion_lift;
uniform vec3 grip;
uniform vec3 pull;
uniform float swing;
varying vec3 p;
varying vec3 world;
varying vec3 n_world;
varying vec3 warp;
varying vec3 weft;

vec4 support_at(vec2 at) {
    return textureLod(sleeper,at*(20./45.)+.5,0.);
}
float mattress_weight(vec2 q) {
    return (1.-smoothstep(.646,.749,abs(q.x)))*(1.-smoothstep(.974,1.066,q.y));
}
float slip_at(float x) {
    return cuff_slip.y*(1.-smoothstep(.07,.32,abs(x-cuff_slip.x)));
}
vec3 loose(vec2 uv) {
    vec3 original = textureLod(offsets,uv,0.).rgb;
    if (!in_use) return original;
    vec2 q = (uv*41.-.5)*.05-vec2(1.,.6);
    // Hold the blanket's resting footprint. Horizontal travel comes
    // only from an explicit change to Cover, never from a leg swing.
    float gather = 1.-bed_load.y;
    float dz = max(0.,1.107-q.y)*.816*gather;
    dz += slip_at(q.x)*(1.-smoothstep(-.445,.134,q.y));
    vec2 to = q+vec2(0.,dz)+original.xz;
    float top = mattress_weight(q);
    vec4 contact = support_at(to);
    float fold = .009*(1.+cos(q.y*19.+1.24*sin(q.x*6.)+.6*cos(19.*q.x)));
    // Fit the inside of the sewn shell. Its hem is taller than the
    // middle even before the extra turned-over layer is added.
    float edge = 1.-smoothstep(-.46,-.334,q.y);
    float base = .017+.048*edge;
    float drape = contact.r - base - contact.b*(1.-smoothstep(0.,.06,contact.a));
    float loft = ((drape+gather*fold)*bed_load.z + draw_height*(1.-smoothstep(-.40,.26,q.y)))*top;
    // The free side edge can curl up over an incoming shin. Follow
    // the pressure directly beneath this patch, leaving the rest still.
    float entry = smoothstep(.605,.735,q.x)*bed_load.z;
    loft += entry*max(0.,contact.r-.017)*(1.-top);
    return original+vec3(0.,loft,dz)*bed_load.x;
}
vec3 grip_offset(vec2 q,vec3 seam,vec4 hold) {
    vec2 d = (q-seam.xz)*vec2(5.,3.9);
    vec2 anchor = ((seam.xz+vec2(1.,.6))*20.+.5)/41.;
    return (hold.xyz-seam-loose(anchor))*exp(-dot(d,d))*hold.w;
}
vec3 warp_at(vec2 uv) {
    vec3 result = loose(uv);
    if(in_use) {
        vec2 q = (uv*41.-.5)*.05-vec2(1.,.6);
        if(hold_a.w>.0) result += grip_offset(q,seam_a,hold_a);
        if(hold_b.w>.0) result += grip_offset(q,seam_b,hold_b);
    }
    return result;
}
float dent(vec2 q) {
    vec2 d = q-sleep_head.xy;
    return pillow ? sleep_head.z*exp(-dot(d*d,vec2(39.,43.))) : support_at(q).b;
}
void vertex() {
    if(mattress && !topper){
        // The quilted pad is a separate high-resolution pressure surface.
        // Leave space in the foam for a hip to settle into the pad.
        float inner = max(abs(VERTEX.x)-.62,abs(VERTEX.z)-.936);
        VERTEX.y -= .052*smoothstep(.478,.525,VERTEX.y)*(1.-smoothstep(.01,.073,inner));
    }
    if (in_use && (mattress || pillow)) {
        vec2 e = vec2(.017,0.);
        float amount = smoothstep(pillow?.535:.32,pillow?.685:.527,VERTEX.y);
        vec2 q = VERTEX.xz;
        vec2 g = vec2(dent(q+e)-dent(q-e),dent(q+e.yx)-dent(q-e.yx))*(amount/.034);
        VERTEX.y -= dent(q)*amount;
        NORMAL = normalize(NORMAL+vec3(g.x,0.,g.y)*NORMAL.y);
        TANGENT.y -= dot(g,TANGENT.xz);
        BINORMAL.y -= dot(g,BINORMAL.xz);
    }
    if (duvet) {
        // Match the bed-local 5 cm grid, sampling texel centres. Use its
        // Jacobian for both tangent directions and the inverse-transpose normal.
        vec2 uv = ((VERTEX.xz+vec2(1.,.6))*20.+.5)/41.;
        vec2 step_uv = vec2(.5/41.,0.);
        vec3 dx = (warp_at(uv+step_uv)-warp_at(uv-step_uv))*20.;
        vec3 dz = (warp_at(uv+step_uv.yx)-warp_at(uv-step_uv.yx))*20.;
        vec3 x = vec3(1.,0.,0.)+dx;
        // Compress the filling under its weight. Keep the free skirt
        // and the held seam at their original thickness during a pull.
        float press = in_use ? bed_load.x*bed_load.z*mattress_weight(VERTEX.xz) : 0.;
        press *= 1.-max(hold_a.w,hold_b.w);
        vec3 y = vec3(0.,1.-.41*press,0.);
        vec3 z = vec3(0.,0.,1.)+dz;
        mat3 jacobian = mat3(x,y,z);
        NORMAL = normalize(mat3(cross(y,z),cross(z,x),cross(x,y))*NORMAL);
        TANGENT = normalize(jacobian*TANGENT);
        BINORMAL = normalize(jacobian*BINORMAL);
        float lip = 1.-smoothstep(-.46,-.334,VERTEX.z);
        VERTEX.y -= .41*press*(VERTEX.y-(.551+.028*lip));
        VERTEX += warp_at(uv);
        if(in_use && bed_load.z>.0){
            // Keep the underside clear even over a recessed quilt seam.
            // Sample the actual displaced position after both grip offsets.
            vec4 contact = support_at(VERTEX.xz);
            float limit = contact.a*bed_load.z;
            float lip_load = smoothstep(.63,.734,VERTEX.x)*smoothstep(.018,.175,contact.r*bed_load.z);
            VERTEX.y += lip_load*max(0.,.536+limit-VERTEX.y)*.94;
            float top = smoothstep(.42,.502,VERTEX.y);
            float touch = max(smoothstep(.0,.04,limit),press)*top;
            float sheet = .536-contact.b*(1.-smoothstep(.0,.05,limit));
            float gap = max(.0,sheet+limit-VERTEX.y);
            VERTEX.y += touch*gap;
        }
    }
    // Local deformation falls off smoothly from the grip. Keep the seam and
    // underside attached and transform normals by the same surface gradient.
    if (dot(pull,pull)>.0000001) {
        vec3 delta = VERTEX-grip;
        vec3 falloff = pillow ? vec3(16.,1.,26.) : vec3(8.,4.,8.);
        float w = exp(-dot(delta*delta,falloff));
        // A press compresses the filling, keeping the underside on the sheet.
        float base_weight = (pillow && pull.y<0.) ? smoothstep(.536,.686,VERTEX.y) : 1.;
        w *= base_weight;
        vec3 grad = -2.*delta*falloff*w;
        NORMAL = normalize(NORMAL-grad*dot(pull,NORMAL)/max(.25,1.+dot(grad,pull)));
        TANGENT = normalize(TANGENT+pull*dot(grad,TANGENT));
        BINORMAL = normalize(BINORMAL+pull*dot(grad,BINORMAL));
        VERTEX += pull*w;
    }
    p = VERTEX;
    world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    n_world = MODEL_NORMAL_MATRIX*NORMAL;
    warp = mat3(MODEL_MATRIX)*TANGENT;
    weft = mat3(MODEL_MATRIX)*BINORMAL;
}

float sq(float v){return v*v;}
float line(float dist, float width) {
    float blur = max(.00025,.55*fwidth(dist));
    return 1.-smoothstep(width-blur,width+blur,abs(dist));
}

vec3 pillowcase(vec2 fabric) {
    // Undo the denser sampling near the pillow seam before placing the illustration.
    vec2 cut = .5*vec2(.884,.476)*sin(3.141593*(fabric/vec2(.884,.476)-.5));
    float end = abs(cut.x)-.304;
    vec3 base = mix(tint,vec3(1.,.76,.827),smoothstep(.05,.245,abs(cut.y))*.46);
    vec3 check = mix(vec3(.97,.537,.72),vec3(1.,.827,.881),gingham(cut,.033));
    base = mix(base,check,smoothstep(-.006,.0,end));
    base = lace(base,cut.y,.003-end,.053);
    vec2 art_uv = cut/vec2(.61,.407)+vec2(.5,.492);
    return applique(base,texture(bunny_art,art_uv));
}

vec3 duvet_print(vec2 cut) {
    if (cuff) {
        float depth = min(cut.y,.25-cut.y);
        vec3 base = mix(tint,vec3(1.,.888,.913),gingham(cut,.033)*.81);
        base = lace(base,cut.x,depth-.014,.058);
        float band = (fract((cut.x-1.045)/.348+.5)-.5)*.348;
        vec2 uv = vec2(band/.194,cut.y/.145)+vec2(.5,-.362);
        // Take derivatives before the repeat boundary to keep the transparent
        // gutter from picking up a mip level containing the whole ribbon.
        vec2 unwrapped = cut/vec2(.194,.145);
        return applique(base,textureGrad(bow_art,uv,dFdx(unwrapped),dFdy(unwrapped)));
    }
    vec3 ground = mix(tint,vec3(.592,.702,.981),.63*smoothstep(.33,1.68,cut.y));
    vec2 uv = cut/.819+vec2(.03,.18);
    return applique(ground,texture(sky_art,uv));
}

void fragment() {
    vec3 view = normalize(CAMERA_POSITION_WORLD-world);
    vec2 uv = timber ? UV : UV*2.8;
    vec3 tex = texture(pigment,uv).rgb;
    if(!OUTPUT_IS_SRGB) tex = pow(tex,vec3(.454545));
    float value = dot(tex,vec3(.27,.58,.15));
    float roughness = texture(grain,uv).r;
    vec2 bump = texture(relief,uv).xy*2.-1.;
    vec3 n = normalize(n_world+(timber?.49:.32)*(warp*bump.x+weft*bump.y));
    vec3 color = tint;
    float ao = 1.;
    if(timber){
        color += vec3(.86,.76,.68)*(value-.525)*(rosewood?.22:1.);
        if(rosewood) {
            color = mix(color,VANILLA,.77*line(p.y-.248,.005));
            color = mix(color,vec3(1.,.76,.41),.76*line(p.y-.209,.0028));
        }
        ao *= 1.-.36*exp(-max(.0,p.y)/.082);
        ao *= 1.-.19*exp(-abs(.244-p.y)/.043);
        if(p.z<-.99) ao *= 1.-.26*exp(-max(.0,p.y-.53)/.082);
    }else{
        float fibres = (value-.658)*.61+.055*(roughness-.62);
        color *= 1.+fibres;
        ao = mix(.16,1.,COLOR.r);
        if(pillow_print) color = pillowcase(UV);
        if(blanket){
            color = duvet_print(UV);
            vec2 dist = min(UV,vec2(2.09,cuff?.25:1.735)-UV);
            float edge = min(dist.x,dist.y);
            float hem = line(edge-.019,.0015)+line(edge-.025,.0009);
            color = mix(color,cuff?BERRY:VANILLA,(cuff?.43:.85)*hem);
            color *= 1.-.11*line(edge-.012,.001);
            if(!cuff) {
                vec2 channels = (UV+vec2(.009,.012)*sin(UV.yx*vec2(8.,7.)))/vec2(.418,.43375);
                vec2 stitch = abs(fract(channels+.5)-.5)*vec2(.418,.43375);
                float seam = min(stitch.x,stitch.y);
                float along = stitch.x<stitch.y ? UV.y : UV.x;
                float thread = smoothstep(.15,.72,cos(1270.*along))*(1.-smoothstep(.002,.006,fwidth(along)));
                color *= 1.-.122*line(seam,.0014)+.115*thread*line(seam,.00085);
                ao *= 1.-.067*exp(-seam/.013);
            }
        }
        if(mattress){
            vec3 ticking = mix(vec3(1.,.803,.87),vec3(1.,.93,.934),gingham(p.xy+vec2(p.z,0.),.029));
            ticking = lace(ticking,p.x+p.z,.452-p.y,.058);
            color = mix(color,ticking,1.-smoothstep(.46,.511,p.y));
            if(topper){
                vec2 bias = vec2(p.x+p.z,p.x-p.z);
                vec2 quilt = fract(bias/.165+.5)-.5;
                vec2 seam = abs(quilt)*.165;
                float dist = min(seam.x,seam.y);
                float thread = smoothstep(.05,.66,cos(848.*max(seam.x,seam.y)));
                vec3 cotton = mix(vec3(1.,.848,.907),vec3(1.,.918,.923),gingham(p.xz,.038));
                cotton *= 1.-.082*exp(-dist/.005)-.125*thread*line(dist,.00085);
                vec2 patch = (fract(bias/.33+.5)-.5)*.33;
                vec2 xy = vec2(patch.x+patch.y,patch.x-patch.y)*.5;
                vec2 art = xy/vec2(.082,.061)+.5;
                cotton = applique(cotton,texture(bow_art,art));
                float edge = min(.695-abs(p.x),1.01-abs(p.z));
                vec3 binding = mix(vec3(.76,.623,.893),vec3(.95,.817,1.),gingham(p.xz,.027));
                color = mix(binding,cotton,smoothstep(.082,.084,edge));
                color = lace(color,p.x+p.z,.083-edge,.055);
                color = mix(color,VANILLA,.82*line(edge-.042,.0016));
                color *= 1.+.48*fibres;
            }
            // Occlusion under the pillow, at the headboard and below the overhang.
            vec2 local = p.xz+vec2(.04,.711)-cushion_lift.xz*.42;
            local.y -= .072*local.x;
            float footprint = length(max(abs(local)-vec2(.342,.162),vec2(.0)));
            float lift = clamp(cushion_lift.y/.1,0.,1.);
            ao *= 1.-(.64-.25*lift)*exp(-footprint/(.072+.027*lift));
            ao *= 1.-.30*exp(-abs(p.z+1.)/.046);
            float blanket_start = -.445+.962*turnback;
            if(in_use) {
                blanket_start = mix(blanket_start,blanket_start+1.266*(1.-bed_load.y)+slip_at(p.x),bed_load.x);
                ao *= 1.-.36*support_at(p.xz).g*smoothstep(.25,.51,p.y);
            }
            ao *= 1.-.55*smoothstep(blanket_start-.10,blanket_start+.09,p.z);
            ao *= 1.-.24*exp(-abs(p.y-.266)/.035);
        }
        if(panel){
            float back = length(max(abs(p.xy-vec2(-.04,.597))-vec2(.36,.09),vec2(0.)));
            ao *= 1.-.31*exp(-back/.065)-.16*exp(-abs(p.y-.53)/.09);
        }
        if(pillow) {
            if(in_use) {
                vec2 d = p.xz-sleep_head.xy;
                ao *= 1.-.48*sleep_head.w*exp(-dot(d,d)*39.);
            }
            ao *= 1.-.31*exp(-max(.0,p.y-.53)/.038);
            ao *= 1.-.11*exp(-max(.0,p.z+.985)/.062);
        }
    }
    vec3 light_dir = normalize(vec3(-1.91,2.25,1.31)-world);
    float key = max(.0,dot(n,light_dir));
    float soft = .5+.5*dot(n,normalize(vec3(.57,.81,-.2)));
    vec3 radiance = vec3(.358,.332,.305)+vec3(.39,.416,.434)*soft+vec3(.437,.448,.438)*key;
    radiance *= 1.-.075*smoothstep(.35,1.1,-p.z);
    radiance += vec3(.155,.121,.083)*max(.0,-n.y);
    radiance += vec3(.186,.158,.122)*smoothstep(0.,1.6,swing)*exp(-sq((world.x-.82)/1.6));
    float sheen = pow(1.-clamp(dot(n,view),0.,1.),3.);
    float spec = pow(max(.0,dot(n,normalize(view+light_dir))),timber?23.:12.);
    vec3 reflected = vec3(.982,.942,.86)*(sheen*(timber?.036:.115)+spec*(1.-roughness)*.11);
    vec3 result = clamp((color*radiance+reflected)*ao,vec3(.02),vec3(1.));
    if (duvet || pillow) {
        float nap = (value-.658)*.28+.026*(roughness-.62);
        vec3 normal_soft = normalize(n_world+.135*(warp*bump.x+weft*bump.y));
        result = cel_fabric(color,normal_soft,view,light_dir,ao,nap);
        result = clamp(result+vec3(.064,.044,.015)*smoothstep(.2,1.5,swing),vec3(.01),vec3(1.));
    }
    result = room_daylight(result,world,n);
    ALBEDO = OUTPUT_IS_SRGB ? result : pow(result,vec3(2.2));
}
