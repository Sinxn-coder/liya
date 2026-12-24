shader_type spatial;
uniform vec3 tint : source_color;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
float grain(vec2 p){
	return fract(sin(dot(floor(p),vec2(17.127,78.233)))*2354.234);
}
void fragment(){
	vec2 uv = vec2(world.x + world.y, world.z + world.y);
	float t = uv.y*195.0 + 3.0*sin(uv.x*2.2+uv.y*9.0) + sin(uv.x*6.1+uv.y*24.0);
	float fibres = sin(t) * sin(t*0.73) + 0.65*sin(t*2.2);
	float s = smoothstep(0.001,0.017,fwidth(uv.y));
	ALBEDO = tint*(0.95+mix(0.078*fibres+0.055*grain(uv*vec2(8.,480.)),0.,s));
	ROUGHNESS = 0.6;
}
