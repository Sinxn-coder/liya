shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://daylight.gdshaderinc"

uniform sampler2D fleece : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nap : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 pos;
varying vec3 face;
varying vec3 dye;

void vertex() {
    pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    face = MODEL_NORMAL_MATRIX*NORMAL;
    dye = COLOR.rgb;
}

void fragment() {
    vec3 n = normalize(face);
    vec3 view = normalize(CAMERA_POSITION_WORLD-pos);
    if(dot(n,view)<0.) n = -n;
    vec2 weave = pos.xy*4.7 + pos.z*vec2(2.83,4.14);
    float fibers = texture(fleece,weave).r-.46;
    vec2 loops = texture(nap,weave).xy*2.-1.;
    float rim = pow(1.-max(dot(n,view),0.),3.);
    n = normalize(n+vec3(loops.x,loops.y,loops.x*.4)*.43);
    vec3 shade = pow(max(dye,vec3(.0001)),vec3(.454545));
    vec3 light = normalize(vec3(-.67,1.,-.53));
    float key = max(0.,dot(light,n));
    float plush = .843+.17*key+.07*n.y+.39*fibers;
    vec3 wool = shade*plush+vec3(.08,.059,.043)*rim;
    wool *= .65+.35*smoothstep(.0,.066,pos.y);
    vec3 color = room_daylight(wool,pos,n);
    ALBEDO = OUTPUT_IS_SRGB ? color : pow(color,vec3(2.2));
}
