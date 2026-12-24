shader_type spatial;
uniform bool pond = false;
uniform sampler2D patches : repeat_enable, filter_linear_mipmap;
float noise2(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	vec4 n=dot(i,vec2(1.,73.))+vec4(0.,1.,73.,74.);
	vec4 r=fract(sin(n)*43758.54);
	return mix(mix(r.x,r.y,f.x),mix(r.z,r.w,f.x),f.y);
}
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=world.xz;
	if (pond){
		float a=noise2(p*vec2(3.,13.)+TIME*.43);
		float b=noise2(p*vec2(7.,12.)-TIME*.36);
		NORMAL=normalize(NORMAL+vec3(a-.5,b-.5,0.)*.14);
		ALBEDO=mix(vec3(.013,.046,.045),vec3(.061,.154,.133),a*b);
		ROUGHNESS=.097;
		METALLIC=.38;
	} else {
		float patch=texture(patches,p/13.).r;
		float moss=patch*.49+noise2(p*9.)*.27+noise2(p*61.)*.24;
		ALBEDO=mix(vec3(.026,.048,.022),vec3(.29,.31,.082),smoothstep(.18,.87,moss));
		float bank=abs(length((p-vec2(4.,-8.))/vec2(2.53,1.84))-1.);
		float wet=1.-smoothstep(.01,.18+.16*patch,bank);
		ALBEDO*=1.-.38*wet;
		ROUGHNESS=.96-.27*wet;
	}
}
