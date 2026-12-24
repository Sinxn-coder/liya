shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 tint : source_color;
uniform sampler2D fabric : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D field : filter_linear, repeat_disable;
uniform bool quilt;
uniform vec3 center;
uniform float compression;
uniform float tilt;
uniform float yaw;
uniform vec3 touch;
uniform float dent;

vec3 offset(vec2 uv) {
	return textureLod(field,clamp(uv,vec2(0.),vec2(1.)),0.).xyz;
}
void vertex(){
	if(quilt){
		vec2 uv=(VERTEX.xz-vec2(-4.16,7.44))/vec2(2.32,2.24);
		vec3 change=offset(uv);
		vec3 dx=(offset(uv+vec2(.02,0.))-offset(uv-vec2(.02,0.)))/.0928;
		vec3 dz=(offset(uv+vec2(0.,.02))-offset(uv-vec2(0.,.02)))/.0896;
		NORMAL=normalize(NORMAL-vec3(dot(dx,NORMAL),0.,dot(dz,NORMAL)));
		VERTEX+=change;
	} else {
		vec3 p=VERTEX-center;
		float d=distance(VERTEX.xz,touch.xz);
		float pressure=dent*exp(-d*d*34.);
		p.y*=1.-compression-pressure;
		p.xz*=1.+.26*compression;
		mat2 pitch=mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)));
		mat2 spin=mat2(vec2(cos(yaw),sin(yaw)),vec2(-sin(yaw),cos(yaw)));
		p.yz=pitch*p.yz;
		p.xz=spin*p.xz;
		NORMAL.xz+=pressure*(touch.xz-VERTEX.xz)*6.;
		NORMAL.yz=pitch*NORMAL.yz;
		NORMAL.xz=spin*NORMAL.xz;
		VERTEX=center+p;
	}
}
void fragment(){
	ALBEDO=tint;
	ROUGHNESS=.91;
	SPECULAR=.17;
	NORMAL_MAP=texture(fabric,UV*1.6).rgb;
	NORMAL_MAP_DEPTH=.32;
}
