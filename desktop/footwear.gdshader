shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform vec3 dye : source_color;
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int finish;
varying vec3 rest;
float hash(vec3 p){
	p=fract(p*vec3(.1031,.11369,.13787));
	p+=dot(p,p.yzx+19.19);
	return fract((p.x+p.y)*p.z);
}
float grain(vec3 p){
	vec3 i=floor(p);
	vec3 f=fract(p);
	f=f*f*(3.-2.*f);
	vec3 e=vec3(1.,0.,0.);
	return mix(mix(mix(hash(i),hash(i+e.xyy),f.x),mix(hash(i+e.yxy),hash(i+e.xxy),f.x),f.y),
	mix(mix(hash(i+e.yyx),hash(i+e.xyx),f.x),mix(hash(i+e.yxx),hash(i+1.),f.x),f.y),f.z);
}
void vertex(){
	rest=vec3(UV,UV2.x);
}
void fragment(){
	vec3 p=rest;
	vec2 uv=(p.xz+vec2(.62,.85)*p.y)*9.;
	float linen=texture(weave,uv).r;
	float leather=grain(p*440.)-.5;
	float pores=grain(p*1030.)-.5;
	float fine=1.-smoothstep(.0006,.003,length(fwidth(p)));
	float h=p.y;
	float rubber=1.-smoothstep(-.0085,-.007,h);
	float ribs=sin((p.z+abs(abs(p.x)-.079)*.45)*720.);
	float tread=smoothstep(.32,.56,ribs)*rubber;
	float rim=1.-smoothstep(.0003,.0011,abs(h+.005));
	float textile=finish==1 ? 1. : 0.;
	float relief=mix(.4*leather+.17*pores,linen-.35,textile);
	float shade=1.+.09*leather+fine*(.09*pores+.24*relief-.18*tread-.23*rim);
	shade*=.82+.18*smoothstep(.001,.029,h);
	ALBEDO=dye*shade;
	ROUGHNESS=mix(.43+.14*leather,.85,textile);
	SPECULAR=.31;
	if(h<.001){
		ROUGHNESS=.83;
		SPECULAR=.16;
	}
	vec3 n=normalize(NORMAL);
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 a=cross(dy,n),b=cross(n,dx);
	float det=dot(dx,a);
	float bump=(relief-.57*tread-.33*rim)*.00039;
	vec3 grad=(a*dFdx(bump)+b*dFdy(bump))*sign(det)/max(abs(det),.00000001);
	NORMAL=normalize(n-grad*fine);
}
