shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec2 p = UV;
	vec3 paper = vec3(0.94,0.8,0.58);
	float sun = 1.0-smoothstep(0.143,0.145,length((p-vec2(0.62,0.34))*vec2(1.75,1.0)));
	vec3 color = mix(paper,vec3(0.69,0.12,0.055),sun);
	for(int i=0;i<5;i++){
		float f=float(i);
		float y=0.54+0.085*f+0.15*sin(6.0*p.x+f*1.76)+0.037*sin(p.x*17.0+f)+0.009*sin(p.x*91.0);
		color = mix(color,mix(vec3(0.36,0.5,0.44),vec3(0.024,0.068,0.076),f*0.25),smoothstep(y,y+0.002,p.y));
	}
	ALBEDO=color;
}
