shader_type spatial;
render_mode unshaded, depth_draw_never;
void fragment(){
    vec2 p=(UV-.5)*2.;
    float r=length(p);
    float edge=length(p-vec2(.10,.04));
    ALBEDO=vec3(.105,.062,.04);
    ALPHA=.41*(1.-smoothstep(.33,.58,r))+.24*(1.-smoothstep(.28,.96,edge));
}
