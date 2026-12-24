shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://daylight.gdshaderinc"

uniform vec3 tint;
uniform bool led;
uniform bool felt;
uniform float keyboard_shift;
uniform vec3 book_shadow;
uniform bool metal;
uniform bool legends;
uniform bool mouse_palm;
uniform vec2 mouse_pos;
varying vec3 world;
varying vec2 cut;
varying vec3 n_world;

void vertex() {
    cut = VERTEX.xz;
    world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    n_world = MODEL_NORMAL_MATRIX * NORMAL;
}

float mask(float dist) {
    float w = max(.00004,.64*fwidth(dist));
    return 1.-smoothstep(-w,w,dist);
}

vec3 embroidery(vec2 p) {
    vec2 q = p+vec2(.158,.139);
    vec3 dye = mix(vec3(.756,.665,.92),vec3(1.,.734,.808),smoothstep(-.4,.32,q.x-.9*q.y));
    vec2 uv = mat2(vec2(.96,.28),vec2(-.28,.96))*q/.082;
    vec2 tile = abs(fract(uv)-.5);
    float star = mask(sqrt(tile.x)+sqrt(.7*tile.y)-.375);
    float dots = mask(length(abs(tile-.5))-.023);
    vec3 thread = vec3(1.,.95,.856);
    dye = mix(dye,thread,.52*max(star,dots));
    vec2 emblem = q-vec2(.344,.091);
    float moon = mask(max(length(emblem)-.039,.036-length(emblem-vec2(-.015,.010))));
    dye = mix(dye,thread,moon);
    vec2 edge = abs(q)-vec2(.405,.1415);
    float seam = length(max(edge,vec2(0.)))+min(max(edge.x,edge.y),0.)-.017;
    float angle = atan(max(edge.y,.00001),max(edge.x,.00001));
    float run = min(edge.x,0.)+min(edge.y,0.)+.017*angle;
    dye = mix(dye,thread,mask(abs(seam)-.00087)*(.76+.24*cos(run*1370.)));
    float weave = sin(4150.*q.x)*sin(4100.*q.y);
    dye *= 1.+.025*weave*(1.-smoothstep(.0003,.0013,fwidth(q.x)+fwidth(q.y)));
    if (book_shadow.z > 0.) {
        vec2 book = max(abs(p+vec2(.158+book_shadow.x,.188))-vec2(book_shadow.y,.094),vec2(0.));
        dye *= 1.-.51*book_shadow.z*exp(-length(book)/.006);
    }
    vec2 board = abs(p+vec2(.089,.151-keyboard_shift))-vec2(.154,.048);
    float d = length(max(board,vec2(0.)));
    float m = length((p-mouse_pos)*vec2(1.,.57));
    dye *= 1.-.48*exp(-max(d-.01,0.)/.009)-.52*exp(-max(m-.031,0.)/.007);
    return dye;
}

vec3 cat_print(vec3 plastic, vec2 point) {
    vec2 p = vec2(abs(point.x),point.y+.024);
    vec2 eye = p-vec2(.008,.0036);
    float ink = mask(length(eye*vec2(1.,.66))-.00145);
    float glint = mask(length(eye-vec2(.0004,.0008))-.0005);
    vec2 lips = p-vec2(.0023,-.0003);
    ink = max(ink,mask(max(abs(length(lips)-.0023)-.00054,lips.y)));
    vec2 line = p-vec2(.014,-.001);
    ink = max(ink,mask(max(abs(abs(line.y)-.0018-.14*line.x)-.00044,abs(line.x)-.0025)));
    float blush = mask(length((p-vec2(.0088,-.001))*vec2(.6,1.))-.00147);
    plastic = mix(plastic,vec3(.98,.42,.54),blush);
    plastic = mix(plastic,vec3(.38,.18,.31),ink);
    return mix(plastic,vec3(1.),glint);
}

void fragment() {
    vec3 n = normalize(n_world);
    vec3 view = normalize(CAMERA_POSITION_WORLD-world);
    if(dot(n,view)<0.) n = -n;
    vec3 sun = normalize(vec3(-1.95,2.27,.18)-world);
    float spec = pow(max(0.,dot(n,normalize(sun+view))),48.);
    float edge = pow(1.-clamp(dot(view,n),0.,1.),3.);
    vec3 base = felt ? embroidery(cut) : tint;
    if(mouse_palm) base = cat_print(base,cut);
    vec3 light = vec3(.67,.62,.70)+vec3(.19,.196,.18)*n.y+.32*max(dot(n,sun),0.);
    vec3 color = base*light;
    if (!felt && !legends) {
        color += .123*edge+.21*spec;
        if(metal) {
            vec3 ray = reflect(-view,n);
            color = tint*(.79+.26*ray.y+.57*exp(-abs(ray.y-.4)*12.)+.42*edge)+.56*spec;
        }
    }
    color = room_daylight(color,world,n);
    if (led) {
        float a = world.x*10.+world.y*13.+world.z*7.+TIME*.82;
        color = vec3(.88,.75,.92)+vec3(.13,.17,.105)*cos(a+vec3(0.,2.1,4.2));
    }
    ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color,vec3(.0)),vec3(2.2));
}
