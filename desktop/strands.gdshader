shader_type spatial;
render_mode cull_disabled, unshaded;
#include "res://hood_hair.gdshaderinc"
uniform sampler2D chestnut : source_color, filter_linear_mipmap;
uniform mat4 head;
uniform sampler2D sweater : filter_linear,repeat_disable;
uniform vec3 chest;
uniform vec3 neck;
uniform vec3 waist;
uniform vec2 sofa_back;
uniform vec3 rear;
uniform vec3 window_tint = vec3(1.);
uniform vec3 arm[6];
uniform sampler2D curves : filter_nearest,repeat_disable;
uniform sampler2D motion : filter_nearest,repeat_disable;
varying vec3 fibre;
varying float tone;
varying float height;

vec3 clear_capsule(vec3 p,vec3 a,vec3 b,float r){
	vec3 d=b-a;
	vec3 delta=p-a-d*clamp(dot(p-a,d)/max(.000001,dot(d,d)),0.,1.);
	float dist=length(delta);
	return p+delta*max(0.,r-dist)/max(.00001,dist);
}
// Continuous position and tangent at the dynamic samples. Each of the
// 25 curve points then resolves its own contacts against the moving body.
vec3 bend(vec3 a,vec3 b,vec3 va,vec3 vb,float f){
	float q=f*f;
	return mix(a,b,q*(3.-2.*f))+f*(1.-f)*((1.-f)*va-f*vb);
}
// Push toward the back of a sleeve so a strand cannot switch to its front.
float sleeve(vec3 p,vec3 a,vec3 b,float radius){
	vec3 along=b-a;
	vec3 projected_axis=along-rear*dot(along,rear);
	float k=clamp(dot(p-a,projected_axis)/max(.000001,dot(projected_axis,projected_axis)),0.,1.);
	vec3 diff=p-a-k*along;
	float z=dot(diff,rear);
	float r=length(diff-z*rear);
	return max(0.,sqrt(max(0.,radius*radius-r*r))-z)*(1.-smoothstep(radius-.008,radius+.015,r));
}
void vertex(){
	float t=COLOR.r;
	float id=floor(UV.x);
	ivec2 address=ivec2(int(id)%64,int(id)/64);
	vec3 mid=texelFetch(motion,address,0).xyz;
	vec3 lower=texelFetch(motion,address+ivec2(0,64),0).xyz;
	vec3 tip=texelFetch(motion,address+ivec2(0,128),0).xyz;
	vec3 m0=lower/3.;
	vec3 m1=(tip-mid)*.5;
	vec3 lag;
	if(t<.5){
		lag=bend(vec3(0.),mid,vec3(0.),m0*2.,2.*t);
	}else if(t<.75){
		lag=bend(mid,lower,m0,m1,4.*t-2.);
	}else{
		lag=bend(lower,tip,m1,tip-lower,4.*t-3.);
	}
	// Keep the ends sensitive to changes of curvature, with the amplitude
	// driven by acceleration differences rather than an idle wave.
	float phase=fract(id*.618034)*6.28318;
	lag+=sin(8.*t+phase)*t*t*.12*(tip-2.*lower+mid);
	vec3 root=vec3(0.,1.371563,.024711);
	vec3 local=VERTEX-root;
	vec3 p=(head*vec4(local,1.)).xyz;
	float w=COLOR.b<.25 ? smoothstep(.24,.87,t) : smoothstep(.025,.35,t);
	if(COLOR.b<.85){
		vec3 front=-head[2].xyz;
		lag-=front*min(0.,dot(lag,front))*.88;
	}else{
		int link=clamp(int(round(t*24.))-8,0,16);
		// Let the lengths hang from the neck instead of rigidly following head pitch.
		vec3 hanging=neck+vec3(local.x,local.y+.066,local.z+.024);
		p=mix(p,hanging,.82*smoothstep(.35,.84,t));
		p+=texelFetch(curves,ivec2(int(id)%56,link),0).xyz;
		lag*=vec3(.18,.1,.065);
	}
	p+=lag*w;
	// The lower sections hang under gravity when the neck pitches.
	vec3 rest_down=-head[1].xyz;
	vec3 down=vec3(0.,-1.,0.);
	float fall=max(0.,-local.y);
	p+=(down-rest_down)*fall*smoothstep(.4,.93,t)*(COLOR.b>.85 ? 0. : .52);
	vec3 scalp=(head*vec4(0.,.092,-.009,1.)).xyz;
	vec3 delta=(p-scalp)/vec3(.1,.111,.097);
	if(length(delta)<1.) p=scalp+normalize(delta)*vec3(.1,.111,.097);
	if(t>.38){
		p=clear_capsule(p,head[3].xyz+head[1].xyz*.025,scalp,.092);
		if(COLOR.b<.85){
		p=clear_capsule(p,waist,chest,.157);
		p=clear_capsule(p,chest,neck,.112);
		p=clear_capsule(p,arm[0],arm[3],.091);
		for(int j=0;j<6;j+=3){
			p=clear_capsule(p,arm[j],arm[j+1],.083);
			p=clear_capsule(p,arm[j+1],arm[j+2],.069);
			p=clear_capsule(p,arm[j+2],arm[j+2],.073);
		}
		}else{
			vec3 axis=normalize(neck-waist);
			vec3 lateral=normalize(cross(axis,rear));
			vec3 bottom=texelFetch(sweater,ivec2(4,0),0).xyz;
			vec3 top=texelFetch(sweater,ivec2(4,14),0).xyz;
			float v=dot(p-bottom,axis)/max(.2,dot(top-bottom,axis));
			float u=dot(p-mix(bottom,top,v),lateral);
			vec2 at=(vec2(clamp(u/.033+4.,0.,8.),clamp(v*14.,0.,14.))+.5)/vec2(9.,15.);
			vec3 cloth=textureLod(sweater,at,0.).xyz;
			float depth=dot(p-cloth,rear);
			float layer=fract(id*.75487766);
			float clearance=.0025+.036*layer*layer;
			float contact=smoothstep(.31,.5,t)*(1.-smoothstep(.78,1.37,v));
			float settle=clearance+(.022+.18*layer)*max(0.,depth-clearance);
			p+=rear*(settle-depth)*contact;
			// Recheck the arms after draping the ends along the back.
			for(int j=0;j<6;j+=3){
				float push=sleeve(p,arm[j],arm[j+1],.084);
				if(dot(arm[j+1]-chest,rear)>-.085){
					push=max(push,sleeve(p,arm[j+1],arm[j+2],.068));
				}
				p+=rear*min(push,.105)*contact;
			}
		}
	}
	if (hood_up) p=tuck_under_hood(p);
	if (sofa_back.y>0. && COLOR.b>.85) {
		vec3 at=(MODEL_MATRIX*vec4(p,1.)).xyz;
		float stop=sofa_back.x+.193*(at.y-.64)-.009*fract(id*.62);
		float slide=max(0.,at.z-stop)*(1.-smoothstep(.827,.876,at.y))*sofa_back.y;
		p+=inverse(mat3(MODEL_MATRIX))*vec3(0.,.12*slide,-slide);
	}
	vec3 tangent=normalize(mat3(head)*NORMAL+lag*w*.9);
	vec3 view=normalize((inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz-p);
	vec3 side=normalize(cross(tangent,view)+vec3(.000001));
	VERTEX=p+side*UV.y;
	NORMAL=normalize(cross(side,tangent));
	fibre=normalize(mat3(MODELVIEW_MATRIX)*tangent);
	tone=COLOR.g;
	height=t;
}
void fragment(){
	vec3 brown=texture(chestnut,vec2(tone,clamp(height*.85+.035*tone,.01,.99))).rgb;
	float glint=pow(max(0.,1.-abs(dot(normalize(fibre),normalize(VIEW+vec3(.24,.48,.13))))),9.);
	ALBEDO=(brown*(.76+.23*tone+.085*glint)+vec3(.16,.117,.095)*glint)*window_tint;
}
