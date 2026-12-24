shader_type spatial;
varying vec2 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	vec2 p=pos*2.;
	vec2 grid=abs(fract(p-.5)-.5)/max(fwidth(p),vec2(.00001));
	float line=1.-min(min(grid.x,grid.y),1.);
	float fade=1.-smoothstep(1.,9.,distance(CAMERA_POSITION_WORLD.xz,pos));
	ALBEDO=mix(vec3(.016,.029,.055),vec3(.062,.092,.128)+line*.043,fade);
	ROUGHNESS=.94;
}
