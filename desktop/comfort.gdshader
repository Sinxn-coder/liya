shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://daylight.gdshaderinc"

uniform vec3 tint = vec3(1.);
uniform bool trim = false;
uniform bool lamp_indicator = false;
uniform bool air_indicator = false;
uniform bool digits = false;
uniform bool running = false;
varying vec3 point;
varying vec3 normal_world;

void vertex() {
    point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world = MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
    vec3 n = normalize(normal_world);
    vec3 view = normalize(CAMERA_POSITION_WORLD-point);
    vec3 r = reflect(-view,n);
    float fresnel = pow(1.-abs(clamp(dot(n,view),-1.,1.)),4.);
    float lip = smoothstep(.0,.046,point.z+2.60);
    float light = .79+.13*n.y+.07*n.z-.10*n.x;
    float cavity = 1.-.27*max(0.,-n.y)-.14*(1.-lip);
    if (point.y>2.2 && point.y<2.339) {
        cavity *= mix(.51,1.,smoothstep(.163,.21,point.z+2.60));
    }
    vec3 base = room_daylight(tint*light*cavity,point,n);
    // Lacquered plastic picks up a broad window strip and a softer ceiling reflection.
    float sky = smoothstep(.20,.73,-r.x)*exp(-pow(abs(r.y+.19)*2.2,2.));
    float ceiling = pow(max(0.,dot(r,normalize(vec3(-.95,2.56-point.y,2.53)))),38.);
    vec3 reflection = (.08+.13*fresnel)*sky*window_glow*(1.-.78*drawn);
    reflection += vec3(1.,.84,.64)*(.155*ceiling+.05*fresnel)*roof_lamp;
    base += reflection*(trim ? 2.25 : 1.);
    if (trim) base *= .78+.32*abs(r.y);
    if (digits) base = vec3(.81,1.,.99);
    if (air_indicator) base = running ? vec3(.46,.96,1.) : base*.31;
    if (lamp_indicator) base = mix(vec3(1.,.43,.18),vec3(1.,.93,.63),roof_lamp);
    ALBEDO = OUTPUT_IS_SRGB ? clamp(base,vec3(.012),vec3(1.)) : pow(base,vec3(2.2));
}
