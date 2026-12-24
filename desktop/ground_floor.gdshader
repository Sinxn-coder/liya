shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://daylight.gdshaderinc"

uniform int finish;
uniform vec2 visitor = vec2(100.);
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying vec3 normal_world;
varying vec3 along;
varying vec3 across;

void vertex() {
    world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world = MODEL_NORMAL_MATRIX*NORMAL;
    along = MODEL_NORMAL_MATRIX*BINORMAL;
    across = MODEL_NORMAL_MATRIX*TANGENT;
}

// Trace from the room surface back to the six panes or the circular light.
float transmitted(vec3 p, bool lounge) {
    float run = max(0.,lounge ? p.z+9.94 : p.x+2.30);
    float h = p.y + run*sun_ray.y;
    float edge = .009+.012*run;
    float u = (lounge ? p.x-.78 : p.z+3.75)+run*sun_ray.z;
    float bound;
    float bars;
    if (lounge) {
        float hem = 1.68+.33*exp(-pow(abs(h-1.02)*2.,2.));
        bound = max(abs(u)-hem,abs(h-1.396)-.98);
        bars = min(abs(h-1.954),abs(mod(u+.3485,.697)-.3485));
    } else {
        bound = length(vec2(u,h-1.71))-.632;
        bars = min(abs(abs(h-1.71)-.306),abs(abs(abs(u)-.375)-.03));
    }
    return (1.-smoothstep(-edge,edge,bound))*smoothstep(.018-edge,.026+edge,bars);
}

void fragment() {
    vec3 p = world;
    vec3 n = normalize(normal_world);
    vec3 v = normalize(CAMERA_POSITION_WORLD-p);
    if (dot(n,v)<0.) n = -n;
    bool lounge = p.z < -4.81;
    float axis = abs(n.x)>.65 ? p.z : p.x;
    vec3 base = vec3(1.);
    float rough = .72;
    if (finish<=2 || finish==8) {
        vec3 dye = texture(pigment,UV).rgb;
        if (!OUTPUT_IS_SRGB) dye = pow(dye,vec3(.454545));
        float l = dot(dye,vec3(.27,.58,.15));
        rough = texture(grain,UV).r;
        vec2 bump = texture(relief,UV).xy*2.-1.;
        n = normalize(n+.52*(across*bump.x+along*bump.y));
        if (finish==0) {
            vec3 paint = lounge ? vec3(1.,.907,.865) : vec3(.998,.937,.857);
            float stripe = smoothstep(.89,.99,cos(axis*61.));
            base = paint*(1.+.56*(l-.739)-.035*stripe);
        } else if (finish==1) {
            base = vec3(.765,.626,.479)+vec3(1.,.96,.85)*(l-.382)+.23*(dye-vec3(.519,.388,.257));
        } else {
            base = vec3(.737,.546,.39)+vec3(.85,.76,.68)*(l-.525);
            if (finish==8) base *= .85;
        }
    } else if (finish==4) {
        base = vec3(1.,.955,.87);
    } else if (finish==5) {
        base = vec3(.685,.81,.772)*(.89+.11*smoothstep(0.,.07,.71-p.y));
    } else if (finish==6 || finish==7) {
        base = vec3(1.,.762,.433)*(.79+.28*cos(9.*dot(n,v)));
        rough = .11;
    } else if (finish==9) {
        float trim = min(abs(UV.y-.942),abs(UV.y-.962));
        float binding = min(trim,abs(UV.y-.61)*.17);
        float stitch = sin(UV.y*190.)*sin(UV.x*91.);
        base = mix(vec3(1.,.868,.679),vec3(.951,.65,.714),smoothstep(.002,.004,binding));
        base *= .895+.11*abs(n.z)+.013*stitch;
    } else if (finish==10) {
        base = vec3(1.,.97,.9)*(.94+.06*cos(p.y*440.));
    }
    float xside = min(p.x+2.30,(lounge?3.86:5.58)-p.x);
    float entrance = length(vec2(max(0.,1.10-abs(p.x-1.058)),max(0.,abs(p.z+4.81)-.09)));
    float endwall = lounge ? p.z+9.94 : length(vec2(max(0.,.46-abs(p.x-1.058)),p.z+2.78));
    float rim = max(0.,min(xside,min(endwall,entrance)));
    float occlusion = 1.-.20*exp(-rim*13.)-.093*exp(-rim*2.7);
    if (abs(normal_world.y)<.65) {
        float dy = min(p.y,2.76-p.y);
        occlusion = .99-.194*exp(-max(dy,0.)*8.)-.085*exp(-abs(p.y-.817)*27.);
        if (abs(normal_world.z)>.65) occlusion -= .14*exp(-max(xside,0.)*6.);
        if (abs(normal_world.x)>.65) occlusion -= .14*exp(-max(min(endwall,entrance),0.)*6.);
    }
    if (finish==1) {
        vec2 d = p.xz-visitor;
        occlusion *= 1.-.29*exp(-dot(d,d)*12.)-.14*exp(-dot(d,d)*44.);
    }
    vec3 source = lounge ? vec3(.78,1.52,-9.9) : vec3(-2.3,1.71,-3.75);
    vec3 light_dir = normalize(source-p);
    float light = max(0.,dot(n,light_dir));
    float spread = exp(-length(source-p)*(lounge?.39:.64));
    float lamp_x = p.x<0. ? -1.08 : (p.x<2.11 ? 1.058 : (p.x<4.045?3.16:4.93));
    vec3 lamp = lounge ? vec3(.78,2.33,-7.42) : vec3(lamp_x,2.66,-3.75);
    float pool = point_lamp(p,n,lamp,lounge?.22:.36);
    vec3 illum = room_ambient*(.82+.055*n.y+.05*n.x+.06*n.z);
    illum += window_glow*(.06+.31*light)*spread*(.21+.79*sky_day);
    illum += vec3(1.,.832,.645)*roof_lamp*(.41+.65*pool);
    float direct = transmitted(p,lounge)*sun_power*max(0.,dot(n,normalize(lounge?sun_ray.zyx:sun_ray)));
    illum += .74*direct*sun_color;
    float gloss = pow(max(0.,dot(reflect(-v,n),light_dir)),16.)*(1.-rough);
    vec3 color = (base*illum+.21*window_glow*gloss*sky_day)*occlusion;
    if (finish==10) color = mix(color,vec3(1.,.947,.795),smoothstep(.0,.53,roof_lamp));
    ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color,vec3(0.)),vec3(2.2));
}
