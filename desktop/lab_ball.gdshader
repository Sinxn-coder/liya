shader_type spatial;

// Eight curved panels and a moulded, pebbled cover.
varying vec3 sphere;
void vertex() {
	sphere = normalize(VERTEX);
}

void fragment() {
	vec3 n = normalize(sphere);
	float curved = abs(abs(n.x) - .50 - .30*n.z*n.z);
	float seam = min(min(abs(n.y), abs(n.z)),curved);
	float w = clamp(fwidth(seam),.002,.042);
	float panel = smoothstep(.014-w,.017+w,seam);
	vec2 uv = UV * vec2(194.,97.);
	uv.x += mod(floor(uv.y),2.)*.5;
	vec2 grain = fract(uv)-.5;
	float pebble = (1.-smoothstep(.13,.445,length(grain)))*(1.-smoothstep(.26,.98,length(fwidth(uv))));
	vec3 rubber = mix(vec3(.535,.119,.023),vec3(.81,.263,.047),.35+.32*n.y);
	ALBEDO = mix(vec3(.032,.014,.011),rubber*(.92+.13*pebble),panel);
	ROUGHNESS = .83-.19*pebble;
	SPECULAR = .24;
	NORMAL_MAP = vec3(vec2(.5)+grain*.19*pebble,1.);
}
