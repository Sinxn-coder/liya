shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform int finish;
uniform vec3 tint : source_color;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 object_pos;
varying vec3 world;
varying vec3 n;
float hash(vec2 p){
    vec3 f=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
    f+=dot(f,f.yzx+33.33);
    return fract((f.x+f.y)*f.z);
}
float noise2(vec2 p){
    vec2 i=floor(p),f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex(){
    object_pos=VERTEX;
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    n=abs(NORMAL);
}
void fragment(){
    vec2 p=n.y>max(n.x,n.z)?object_pos.xz:(n.x>n.z?object_pos.zy:object_pos.xy);
    float grain=noise2(p*520.)-.5;
    float cloud=noise2(p*16.)-.5;
    vec3 refl=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float rim=pow(1.-abs(dot(VIEW,NORMAL)),3.);
    float light=smoothstep(.58,.79,refl.y)+.48*smoothstep(.8,.93,abs(refl.x));
    float frame=.5+.5*cos(18.*refl.x+refl.z*8.);
    vec3 dye=tint*(1.+.066*grain+.036*cloud);
    float gloss=.035;
    ROUGHNESS=.32;
    if(finish==1){
        float brush=noise2(p*vec2(20.,1470.))-.5;
        dye=tint*(.84+.24*brush);
        METALLIC=.69;
        ROUGHNESS=.28+.12*brush;
        gloss=.30;
    } else if(finish==2){
        vec2 vein=p*3.7;
        float flow=noise2(vein*.74)+.22*noise2(vein*1.9)+.044*noise2(vein*8.);
        float stripe=abs(sin(vein.y*.86+vein.x*.56+flow*4.));
        dye*=.99+.1*cloud+.1*grain-.13*exp(-stripe*12.)-.22*exp(-stripe*110.);
        // Soft contact shading beneath the appliances.
        float shade=0.;
        shade+=exp(-pow(length((world.xz-vec2(6.86,-3.2))/vec2(.26,.28)),4.));
        shade+=exp(-pow(length((world.xz-vec2(9.34,-3.167))/vec2(.605,.43)),4.));
        shade+=exp(-pow(length((world.xz-vec2(10.32,-3.26))/.126),2.));
        shade+=exp(-pow(length((world.xz-vec2(10.30,-2.88))/.089),2.));
        dye*=1.-.42*shade;
        ROUGHNESS=.37;
    } else if(finish==3){
        dye=tint*texture(wood,p*1.25).rgb*1.54;
        ROUGHNESS=.56;
        gloss=.008;
    } else if(finish==4){
        float tile=hash(floor(vec2((p.x-6.204)/.22,(p.y-1.)/.111)));
        dye*=.8+.18*tile+.046*cloud;
        ROUGHNESS=.27;
    } else if(finish==5){
        dye*=.85+.23*cloud+.19*grain;
        ROUGHNESS=.58;
        gloss=.009;
    } else if(finish==6){
        gloss=.08;
        ROUGHNESS=.18;
    }
    float cavity=smoothstep(.0,.052,abs(world.y-1.));
    if(finish!=2 && world.z< -2.58){dye*=.72+.28*cavity;}
    ALBEDO=dye;
    EMISSION=gloss*(light*(.36+.61*frame)+.4*rim)*vec3(.86,.92,1.);
    SPECULAR=.32;
}
