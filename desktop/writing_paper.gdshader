shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D pages : source_color, filter_linear;
uniform vec2 support;
uniform vec2 grip;
uniform vec3 nib;
varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}

float shadow(vec2 v, vec2 size) {
	vec2 q = v / size;
	return exp(-dot(q,q));
}

void fragment() {
	vec3 color = texture(pages, UV).rgb;
	float d = abs(p.x);
	float shade = .23*exp(-d/.007) + .07*exp(-d/.024);
	shade += .20*shadow(p-support,vec2(.046,.059));
	shade += .24*shadow(p-grip,vec2(.042,.038));
	shade += .34*shadow(p-nib.xz,vec2(.004,.003)) * (1.-smoothstep(.767,.777,nib.y));
	ALBEDO = color*(1.-shade*vec3(.84,1.,.95));
}
