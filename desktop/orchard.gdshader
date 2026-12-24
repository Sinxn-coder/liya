shader_type spatial;
uniform vec3 peel : source_color;
uniform int variety;
varying vec3 p;
float hash(vec3 sample_pos){
	sample_pos=fract(sample_pos*vec3(.1031,.11369,.13787));
	sample_pos+=dot(sample_pos,sample_pos.yzx+19.19);
	return fract((sample_pos.x+sample_pos.y)*sample_pos.z);
}
float grain(vec3 sample_pos){
	vec3 i=floor(sample_pos);
	vec3 f=fract(sample_pos);
	f=f*f*(3.-2.*f);
	vec3 e=vec3(1.,0.,0.);
	return mix(mix(mix(hash(i),hash(i+e.xyy),f.x),mix(hash(i+e.yxy),hash(i+e.xxy),f.x),f.y),
	mix(mix(hash(i+e.yyx),hash(i+e.xyx),f.x),mix(hash(i+e.yxx),hash(i+1.),f.x),f.y),f.z);
}

void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(8.58,.89,3.085);
}
void fragment(){
    float blush=grain(p*34.);
    float marks=grain(p*vec3(265.,46.,265.));
    float pores=grain(p*610.);
    float close=1.-smoothstep(.0007,.003,length(fwidth(p)));
    vec3 color=peel;
    if(variety==0){
        color=mix(vec3(.48,.045,.042),vec3(.95,.24,.055),smoothstep(.24,.94,blush*.65+marks*.35));
    }else if(variety==1){
        color=mix(vec3(.53,.63,.16),vec3(.94,.70,.25),blush);
    }else if(variety==2){
        color=mix(vec3(.9,.32,.025),vec3(1.,.64,.075),blush);
    }else{
        color=mix(vec3(.21,.08,.18),vec3(.53,.27,.42),blush);
    }
    float freckles=smoothstep(.77,.89,pores)*close;
    color=mix(color,peel,.16);
    color+=freckles*(variety==0?.23:(variety==3?-.045:-.19));
    float shade=smoothstep(-.025,.053,p.y);
    ALBEDO=color*(.56+.44*shade)*(.88+.17*marks+.11*close*(pores-.5));
    ROUGHNESS=(variety==0?.28:.44)+.12*marks+.11*pores;
    SPECULAR=variety==0?.48:.32;
    vec2 bump=vec2(dFdx(pores),dFdy(pores));
    NORMAL=normalize(NORMAL+vec3(bump*close*(variety==2?.52:.17),0.));
    vec3 reflection=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float sky=pow(max(dot(reflection,normalize(vec3(-.55,.72,-.4))),0.),variety==0?28.:12.);
    float bloom=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),2.);
    EMISSION=vec3(.92,.95,1.)*(sky*(variety==0?.24:.09)+bloom*(variety==3?.115:.037))*(.64+.5*pores);
}
