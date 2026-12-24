shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D behind : hint_screen_texture, filter_linear, repeat_disable;
varying float height;
void vertex(){
    height=VERTEX.y;
    VERTEX.xz*=1.+.035*sin(TIME*18.+height*72.);
}
void fragment(){
    float ripple=sin(height*152.+TIME*24.)*.012+sin(height*77.+TIME*13.)*.016;
    float glint=pow(abs(sin(12.*NORMAL.x+2.*ripple)),12.);
    vec3 wall=textureLod(behind,SCREEN_UV+vec2(NORMAL.x*.009,ripple*.15),0.).rgb;
    ALBEDO=mix(wall,vec3(.58,.83,.91),.25)+.46*glint+.22*pow(1.-abs(dot(NORMAL,VIEW)),2.);
    ALPHA=.71;
}
