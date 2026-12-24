shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 drape[24];
uniform vec3 hip_left;
uniform vec3 hip_right;
uniform vec3 axis_left = vec3(0.,1.,0.);
uniform vec3 axis_right = vec3(0.,1.,0.);
uniform vec3 across_left = vec3(1.,0.,0.);
uniform vec3 across_right = vec3(1.,0.,0.);
varying float crease;
varying float outer_seam;

void vertex(){
    float x = (COLOR.a-.5)*.4;
    float side = smoothstep(-.025,.025,x);
    float y = UV2.y;
    float anchor = 1.-smoothstep(.708,.827,y);
    float angle = atan(UV2.x, x-(x<0.?-.085:.085));
    float slot = mod(angle*12./6.2831853+12.,12.);
    int a = int(floor(slot));
    int b = (a+1)%12;
    vec4 left = mix(drape[a],drape[b],fract(slot));
    vec4 right = mix(drape[12+a],drape[12+b],fract(slot));
    vec4 spring = mix(left,right,side);
    vec3 axis = mix(axis_left,axis_right,side);
    vec3 across = mix(across_left,across_right,side);
    vec3 radial = across*cos(angle)+cross(across,axis)*sin(angle);
    float wave = sin(angle*7.+y*39.+spring.y*93.);
    float fold = sin(145.*y+angle*2.+spring.y*153.);
    float loose = anchor*smoothstep(.002,.046,abs(x));
    VERTEX += loose*(radial*(spring.x+.0016*wave+.0011*fold)+axis*spring.y);
    // Project the lower fabric out of each moving thigh after deformation.
    vec3 origin = mix(hip_left,hip_right,side);
    vec3 relative = VERTEX-origin;
    float depth = dot(relative,-axis);
    vec3 delta = relative+axis*depth;
    float envelope = mix(.086,.071,smoothstep(.065,.171,depth));
    float separation = max(0.,envelope-length(delta));
    float rim = (1.-smoothstep(.75,.834,y))*smoothstep(.001,.022,abs(x));
    VERTEX += delta/max(.0001,length(delta))*min(separation,.027)*rim;
    NORMAL = normalize(NORMAL+loose*(axis*(.085*fold+spring.w)-cross(radial,axis)*spring.z));
    crease = loose*(.032*wave+.035*fold+spring.x*1.4);
    outer_seam = smoothstep(.103,.145,abs(x));
}

float band(float p, float center, float width){
    float aa = max(fwidth(p)*.62,.00025);
    return 1.0-smoothstep(width-aa,width+aa,abs(p-center));
}

void fragment(){
    vec4 tex = texture(paint,UV);
    // UV2 is in bind-space metres. All stitching follows the skinned mesh.
    float y = UV2.y;
    float panel = abs(UV2.x);
    float hem = band(y,.709,.0058);
    float seam = band(panel,.003,.0027)*outer_seam;
    float topstitch = band(y,.718,.00063)+band(y,.722,.00055);
    float detail = 1.0-smoothstep(.0015,.005,fwidth(y));
    float stitches = topstitch*(.58+.42*sin(UV.x*1270.))*detail;
    float edge = pow(1.0-clamp(dot(VIEW,NORMAL),0.,1.),3.);
    vec3 n = texture(weave,UV*7.).rgb;
    vec3 base = vec3(.98,.98,.98)*(.94+.06*tex.rgb)*(1.+crease);
    base *= .94+.06*smoothstep(.71,.75,y);
    base = mix(base,vec3(.87,.87,.88),.75*max(hem,seam));
    base *= 1.-.23*stitches;
    base *= 1.-.17*band(y,.716,.001);
    base += edge*.048;
    float weight = 1.-smoothstep(.9,.96,y);
    ALBEDO = mix(tex.rgb,base,weight)*COLOR.rgb;
    ROUGHNESS = .86;
    SPECULAR = .22;
    NORMAL_MAP = n;
    NORMAL_MAP_DEPTH = .18*weight;
}
