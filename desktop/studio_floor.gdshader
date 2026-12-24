shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec2 pos;
void vertex(){
    pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
    float shadow = 1.-smoothstep(.0,.395,length(pos));
    ALBEDO = vec3(.949)-vec3(.31)*shadow;
}
