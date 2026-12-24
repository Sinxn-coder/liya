shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D image : source_color, filter_linear, repeat_disable;

void fragment() {
    vec3 reflected = texture(image,UV).rgb;
    if(!OUTPUT_IS_SRGB) reflected = pow(reflected,vec3(.454545));
    float edge = min(min(UV.x,1.-UV.x),UV.y*2.);
    float glint = .021*exp(-abs(UV.x+.93*UV.y-.657)*11.);
    vec3 silver = mix(reflected,vec3(.802,.87,.951),.098)+glint;
    silver *= 1.-.21*exp(-edge*100.);
    ALBEDO = OUTPUT_IS_SRGB ? silver : pow(silver,vec3(2.2));
}
