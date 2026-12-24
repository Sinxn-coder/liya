shader_type spatial;
uniform float travel = 0.0;
uniform vec3 pearl : source_color;
void vertex() {
    if (VERTEX.x>0.0 && VERTEX.z>0.0) {
        VERTEX.y -= travel*smoothstep(0.0,.042,VERTEX.z);
    }
}
void fragment() {
    ALBEDO = pearl;
    ROUGHNESS = .37;
    METALLIC = .06;
}
