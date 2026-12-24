shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform sampler2D room : hint_screen_texture, filter_linear, repeat_disable;
uniform bool water = false;

void fragment() {
    float edge = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
    vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float window = smoothstep(.94,.995,abs(reflected.x))*smoothstep(-.4,.25,reflected.y);
    vec3 light = vec3(.78,.93,1.0)*(edge*.84+window*.72+.08);
    if (water) {
        vec2 offset = NORMAL.xy*vec2(-1.,1.)*vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.);
        vec3 transmitted = textureLod(room,SCREEN_UV+offset*.036,0.).rgb;
        ALBEDO = transmitted*vec3(.73,.91,.97)+light*.59;
        ALPHA = .93;
    } else {
        ALBEDO = light+vec3(.22,.32,.36);
        ALPHA = clamp(.13+edge*.77+window*.68,.0,.96);
    }
}
