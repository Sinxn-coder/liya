shader_type spatial;
render_mode unshaded;
#include "res://pastel_fabric.gdshaderinc"
#include "res://daylight.gdshaderinc"

uniform bool frame_fabric;
uniform bool apron;
uniform bool cushion;

uniform sampler2D dye : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D roughness_map : filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 tint;
uniform bool wood;
uniform bool brass;
uniform vec2 touch;
uniform float pressure;
// Lateral position, back support, seat load and depth in cushion space.
uniform vec4 occupant;
uniform bool backrest;
uniform bool fitted;
uniform vec3 contact[16];
varying float compressed;
varying vec3 pos;
varying vec3 point;
varying vec3 normal_world;
varying vec3 warp;
varying vec3 weft;

void vertex() {
    point = VERTEX;
    compressed = 0.;
    if (fitted) {
        // Compare each cushion vertex to the nearby fabric in its own
        // normal direction. A positive clearance always produces zero load.
        vec3 p = backrest ? point.xzy : point;
        float depth = 0.;
        vec2 slope = vec2(0.);
        for (int i=0; i<16; i++) {
            vec3 q = backrest ? contact[i].xzy : contact[i];
            vec2 d = p.xz-q.xz;
            float overlap = p.y-q.y-3.9*dot(d,d);
            if (overlap>depth) {
                slope = 7.8*d;
                depth = overlap;
            }
        }
        float surface = backrest ? smoothstep(-.18,-.12,p.y) : smoothstep(.32,.418,p.y);
        compressed = min(depth,.082)*surface;
        if (compressed>0.) {
            p.y -= compressed;
            vec3 normal = backrest ? NORMAL.xzy : NORMAL;
            normal.xz = mix(normal.xz,-slope*normal.y,smoothstep(0.,.019,compressed));
            NORMAL = normalize(backrest ? normal.xzy : normal);
            VERTEX = backrest ? p.xzy : p;
        }
    } else if (occupant.z>0.) {
        float x = VERTEX.x-occupant.x;
        if (backrest) {
            float y = VERTEX.y-.615;
            float press = occupant.z*(.012+.048*occupant.y)*exp(-17.*x*x-26.*y*y);
            press *= smoothstep(-.29,-.145,VERTEX.z);
            VERTEX.z -= press;
            NORMAL.xy -= NORMAL.z*vec2(34.*x,52.*y)*press;
        } else {
            float z = VERTEX.z-occupant.w;
            float weight = occupant.z*smoothstep(.286,.424,VERTEX.y);
            float press = weight*(.071-.013*occupant.y)*exp(-14.*x*x-21.*z*z);
            VERTEX.y -= press;
            NORMAL.xz -= NORMAL.y*vec2(28.*x,42.*z)*press;
        }
        NORMAL = normalize(NORMAL);
    }
    if (pressure>0. && backrest) {
        vec2 delta = VERTEX.xy-touch;
        float press = .045*pressure*exp(-76.*dot(delta,delta))*smoothstep(-.295,-.17,VERTEX.z);
        VERTEX.z -= press;
        NORMAL.xy -= NORMAL.z*152.*delta*press;
        NORMAL = normalize(NORMAL);
    } else if (pressure>0.) {
        vec2 delta = VERTEX.xz-touch;
        float r2 = dot(delta,delta);
        float weight = pressure*(1.-.46*occupant.z)*smoothstep(.286,.431,VERTEX.y);
        float core = exp(-r2*62.);
        float ring = exp(-r2*24.);
        VERTEX.y -= weight*(.063*core-.012*ring);
        NORMAL.xz -= NORMAL.y*weight*delta*(7.812*core-.576*ring);
        NORMAL = normalize(NORMAL);
    }
    pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world = MODEL_NORMAL_MATRIX*NORMAL;
    warp = mat3(MODEL_MATRIX)*TANGENT;
    weft = mat3(MODEL_MATRIX)*BINORMAL;
}

vec3 upholstery(vec2 cut) {
    // Use rest coordinates so the appliques follow the tufted backs and seat.
    if (cushion && backrest) {
        float center = sign(point.x)*.2705;
        vec2 panel = vec2(point.x-center,dot(point.yz-vec2(.644,-.187),vec2(.9814,.1918)));
        vec3 fabric = mix(tint,vec3(1.,.824,.881),smoothstep(-.22,.18,panel.y));
        fabric = mix(fabric,VANILLA,.69*confetti(panel+vec2(.024,.02)));
        vec2 motif = panel*vec2(1.,-1.)/vec2(.254,.19)+vec2(.5,.65);
        return applique(fabric,texture(bow_art,motif));
    }
    if (cushion) {
        vec2 seat_uv = vec2(point.x,point.z+max(.0,.422-point.y));
        vec3 fabric = mix(vec3(1.,.602,.733),vec3(1.,.821,.877),gingham(seat_uv,.042)*.84);
        if (point.z>.35) {
            fabric = lace(fabric,point.x,.383-point.y,.043);
        }
        return fabric;
    }
    if (frame_fabric) {
        if (apron) {
            vec3 fabric = mix(tint,BERRY,.16);
            return lace(fabric,point.x+point.z,.255-point.y,.045);
        }
        float stripe = .5+.5*cos(cut.x*98.);
        vec3 fabric = mix(tint,vec3(1.,.711,.794),.31*stripe);
        return mix(fabric,VANILLA,.42*confetti(cut));
    }
    return tint;
}

void fragment() {
    vec2 uv = wood ? UV : 2.04*UV;
    vec3 sample_color = texture(dye,uv).rgb;
    if (!OUTPUT_IS_SRGB) sample_color = pow(sample_color,vec3(.454545));
    float value = dot(sample_color,vec3(.27,.58,.15));
    float rough = texture(roughness_map,uv).r;
    vec2 rg = texture(relief,uv).xy*2.-1.;
    vec3 n = normalize(normal_world+(wood?.38:.52)*(warp*rg.x+weft*rg.y));
    vec3 v = normalize(CAMERA_POSITION_WORLD-pos);
    vec3 light = normalize(vec3(.22,2.28,.17)-pos);
    float key = max(.0,dot(n,light));
    float sky = max(.0,dot(n,normalize(vec3(-.49,.86,-.32))));
    float rim = pow(1.-clamp(dot(n,v),0.,1.),3.);
    float gloss = pow(max(.0,dot(n,normalize(light+v))),19.);
    vec3 albedo = tint;
    float visibility = 1.;
    if (wood) {
        albedo += vec3(.82,.71,.61)*(value-.525);
        visibility = .92-.33*exp(-point.y/.043);
    } else {
        albedo = upholstery(UV);
        visibility = mix(.12,1.,COLOR.r);
    }
    if (cushion && fitted) {
        visibility *= 1.-.46*smoothstep(.0,.042,compressed);
    } else if (cushion && occupant.z>0.) {
        float x = point.x-occupant.x;
        float z = point.z-occupant.w;
        float hips = exp(-20.*x*x-22.*z*z);
        float thighs = exp(-87.*pow(abs(abs(x)-.094),2.)-39.*(z-.175)*(z-.175));
        float back = exp(-19.*x*x-11.*(point.y-.64)*(point.y-.64));
        visibility *= 1.-occupant.z*(backrest ? (.12+.34*occupant.y)*back : (.39*hips+.25*thighs)*smoothstep(.34,.422,point.y));
    }
    visibility *= 1.-.12*exp(-max(0.,2.30+pos.x)/.23)-.16*exp(-max(0.,2.60-pos.z)/.16);
    vec3 ambient = vec3(.443,.387,.357)+vec3(.21,.24,.25)*sky;
    ambient += vec3(.18,.132,.09)*max(-n.y,0.);
    vec3 bounce = ambient+vec3(.54,.555,.567)*key;
    vec3 result = albedo*bounce;
    result += vec3(1.,.91,.83)*(rim*(wood?.047:.132)+gloss*(1.-rough)*.13);
    if (brass) {
        vec3 r = reflect(-v,n);
        result = tint*(.66+.23*r.y+.61*exp(-pow(abs(r.x-.47)*6.,2.))+.34*rim);
    }
    if (!wood) {
        vec3 normal_soft = normalize(normal_world+.147*(warp*rg.x+weft*rg.y));
        result = cel_fabric(albedo,normal_soft,v,light,visibility,.34*(value-.658)+.032*(rough-.62));
    } else {
        result *= visibility;
    }
    result = clamp(result,vec3(.015),vec3(1.));
    result = room_daylight(result,pos,n);
    ALBEDO = OUTPUT_IS_SRGB ? result : pow(result,vec3(2.2));
}
