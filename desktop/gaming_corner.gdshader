shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://daylight.gdshaderinc"
#include "res://pastel_fabric.gdshaderinc"

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint;
uniform bool metal;
uniform bool oak;
uniform bool swivel;
uniform bool textile;
uniform bool quilt;
uniform bool pillow;
uniform bool bow;
uniform bool reverse;
uniform bool drawer;
uniform bool liner;
uniform bool cover_only;
uniform float diary_shadow = 1.;
uniform float pen_shadow = 1.;
uniform vec2 book_center;
uniform vec2 pen_center;
uniform bool cover;
uniform float opening;
varying vec3 pos;
varying vec3 p;
varying vec3 normal_world;
varying vec3 warp;
varying vec3 weft;

void vertex() {
    pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    p = VERTEX;
    normal_world = MODEL_NORMAL_MATRIX*NORMAL;
    warp = mat3(MODEL_MATRIX)*TANGENT;
    weft = mat3(MODEL_MATRIX)*BINORMAL;
}

vec3 kitten(vec3 cloth, vec2 xy) {
    // Mirror the two embroidered eyes, whiskers and muzzle about the pillow seam.
    vec2 a = vec2(abs(xy.x),xy.y);
    vec2 eye = a-vec2(.055,.009);
    vec2 muzzle = a-vec2(.012,-.009);
    float lid = abs(length(eye-vec2(0.,.011))-.021)-.0026;
    float mouth = abs(length(muzzle)-.012)-.0019;
    float line = painted(max(lid,eye.y+.002));
    line = max(line,painted(max(mouth,muzzle.y)));
    line = max(line,painted(length(vec2(a.x,a.y+.005)*vec2(.76,1.25))-.006));
    vec2 cheek = a-vec2(.083,-.019);
    cloth = mix(cloth,vec3(1.,.426,.544),.78*painted(length(cheek*vec2(.58,1.))-.010));
    vec2 whisker = a-vec2(.106,-.004);
    float whiskers = abs(abs(whisker.y)-.006-.20*whisker.x);
    line = max(line,painted(max(whiskers-.00155,abs(whisker.x)-.012)));
    return mix(cloth,vec3(.343,.161,.221),line);
}

vec3 inlay(vec3 wood, vec2 cut) {
    // Narrow metal inlay traced around the rounded corners of the writing surface.
    vec2 q = abs(cut)-vec2(.722,.277);
    float dist = length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-.042;
    wood = mix(wood,vec3(.796,.492,.282),.55*painted(abs(dist)-.0026));
    wood = mix(wood,vec3(1.,.886,.657),.91*painted(abs(dist)-.00145));
    vec2 p0 = vec2(abs(cut.x)-.706,cut.y+.263);
    float a = atan(p0.x,p0.y+.00001);
    float r = length(p0);
    float flower = painted(r-.022-.009*cos(5.*a));
    wood = mix(wood,vec3(1.,.83,.796),flower);
    wood = mix(wood,vec3(.896,.522,.25),painted(r-.006));
    return wood;
}

vec3 back_patch(vec3 cloth, vec2 cut) {
    vec2 d = vec2(abs(cut.x),cut.y-1.108);
    float pad = painted(length(vec2(d.x,d.y+.012)*vec2(.81,1.05))-.028);
    pad = max(pad,painted(length(d-vec2(.014,.025))-.011));
    pad = max(pad,painted(length(d-vec2(.042,.009))-.010));
    return mix(cloth,vec3(1.,.886,.836),pad);
}

void fragment() {
    if (cover_only && p.y < .01798) discard;
    vec2 uv = liner ? p.xz*4.75 : (textile ? UV*2.7 : UV);
    vec3 ink = texture(grain,uv).rgb;
    if (!OUTPUT_IS_SRGB) ink = pow(ink,vec3(.454545));
    float value = dot(ink,vec3(.28,.58,.14));
    vec2 grain_normal = texture(relief,uv).xy*2.-1.;
    float rough = texture(roughness_map,uv).r;
    vec3 n = normalize(normal_world);
    vec3 v = normalize(CAMERA_POSITION_WORLD-pos);
    if(dot(n,v)<0.) n = -n;
    vec3 dye = tint;
    float ao = swivel ? mix(.31,1.,COLOR.r) : 1.;
    if(oak || textile) {
        n = normalize(n+(oak?.51:.22)*(warp*grain_normal.x+weft*grain_normal.y));
        if(oak) {
            dye = vec3(.915,.716,.517)+vec3(.91,.842,.752)*(value-.525);
            if(p.y>.749) dye = inlay(dye,p.xz);
        } else {
            dye += .25*(value-.65)+.047*(rough-.54);
            if(pillow && p.z>-.161) dye = kitten(dye,p.xy-vec2(0.,1.122));
            if(bow && p.z>-.159) {
                vec2 logo = (p.xy-vec2(0.,.61))/vec2(.171,-.128)+.5;
                dye = applique(dye,texture(bow_art,logo));
            }
            if(quilt || reverse) {
                // Crossed channels, twin rows of stitches and the raised foam between them.
                vec2 angle = vec2(p.x+p.y,p.x-p.y)/.091;
                vec2 dist = abs(fract(angle+.5)-.5)*.06435;
                float seam = min(dist.x,dist.y);
                float thread = painted(abs(seam-.002)-.00055);
                float dash = smoothstep(-.45,.45,cos(990.*(dist.x<dist.y?p.x-p.y:p.x+p.y)));
                float pad = (1.-exp(-dist.x/.012))*(1.-exp(-dist.y/.012));
                dye *= .944+.09*pad-.155*exp(-seam/.00195)+.10*thread*dash;
                dye = mix(dye,vec3(.945,.597,.652),.26*painted(seam-.0014));
                if(reverse) dye = back_patch(dye,p.xy);
            }
        }
    }
    if(liner) {
        // Contact shadows stay on the felt in drawer space, including while sliding.
        vec2 book = max(abs(p.xz-book_center)-vec2(.061,.082),vec2(0.));
        vec2 axis = vec2(-.17903,.98384);
        vec2 pen = p.xz-pen_center;
        float nib = length(pen-axis*clamp(dot(pen,axis),-.067,.068));
        ao *= 1.-.62*diary_shadow*exp(-max(length(book)-.010,0.)/.005);
        ao *= 1.-.53*pen_shadow*exp(-max(nib-.004,0.)/.0034);
        float edge = min(.169-abs(p.x-.532),.248-abs(p.z-.01));
        ao *= 1.-.28*exp(-max(0.,edge)/.015);
        dye += .30*(value-.65)+.053*(rough-.54);
    }
    if(cover && p.y>.020) {
        vec2 edge = abs(p.xz)-vec2(.061,.082);
        float seam = length(max(edge,vec2(0.)))+min(max(edge.x,edge.y),0.)-.0053;
        float along = min(edge.x,0.)-min(edge.y,0.)+.0053*atan(max(.00001,edge.y),max(.00001,edge.x));
        float stitch = painted(abs(seam)-.00051)*smoothstep(-.88,-.40,cos(along*1850.));
        dye = mix(dye,vec3(1.,.919,.838),stitch);
        ao *= 1.-.25*exp(-max(abs(p.x+.054)-.0045,.0)/.0015);
    }
    // Contact shade at the desk sides, modesty rail and under the top.
    if(!swivel && pos.y<.70 && (drawer || pos.z>1.80)) {
        ao *= 1.-.17*exp(-abs(pos.y-.696)/.033);
        if (drawer) {
            float inside = smoothstep(1.91,2.012,pos.z);
            ao *= 1.-.56*inside-.075*(1.-opening)*smoothstep(1.74,1.91,pos.z);
        }
    }
    ao *= 1.-.33*exp(-max(pos.y,0.)/.055);
    ao *= 1.-.16*exp(-max(2.6-pos.z,0.)/.188)-.15*exp(-max(2.30-pos.x,0.)/.16);
    vec3 key = normalize(vec3(-1.95,2.27,.18)-pos);
    float broad = max(0.,dot(n,key));
    float top = .5+.5*n.y;
    vec3 light = vec3(.621,.576,.606)+vec3(.211,.215,.207)*top+vec3(.299,.331,.337)*broad;
    light += vec3(.185,.124,.082)*max(-n.y,.0);
    float rim = pow(1.-clamp(dot(v,n),0.,1.),3.);
    float sheen = pow(max(.0,dot(n,normalize(key+v))),textile?15.:39.);
    vec3 color = dye*light+vec3(1.,.953,.879)*(rim*.102+sheen*(textile?.045:.115));
    if (metal) {
        vec3 ray = reflect(-v,n);
        float band = exp(-pow(abs(ray.y-.41)*8.,2.))+.74*exp(-pow(abs(ray.x+.63)*9.,2.));
        color = dye*(.631+.32*ray.y+.685*band+.38*rim)+.087+.43*sheen;
    }
    if(oak && p.y>.749) {
        vec2 mat = abs(p.xz-vec2(-.158,-.139))-vec2(.406,.142);
        vec2 stand = abs(p.xz-vec2(-.134,.154))-vec2(.071,.033);
        vec2 tower = abs(p.xz-vec2(.526,.053))-vec2(.113,.20);
        ao *= 1.-.36*exp(-max(0.,length(max(mat,vec2(0.)))-.025)/.004);
        ao *= 1.-.48*exp(-max(0.,length(max(stand,vec2(0.)))-.056)/.013);
        ao *= 1.-.47*exp(-length(max(tower,vec2(0.)))/.029);
        ao *= 1.-.19*exp(-length(max(abs(p.xz-vec2(-.134,.168))-vec2(.34,.02),vec2(0.)))/.087);
    }
    color = room_daylight(color*ao,pos,n);
    color = clamp(color,vec3(.014),vec3(1.));
    ALBEDO = OUTPUT_IS_SRGB ? color : pow(color,vec3(2.2));
}
