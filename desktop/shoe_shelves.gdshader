shader_type spatial;
render_mode unshaded, cull_disabled;

uniform bool on_shelf = true;
uniform bool chappal = false;
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 point;
varying vec3 face;
varying vec3 tint;

void vertex() {
    point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    face = MODEL_NORMAL_MATRIX*NORMAL;
    tint = COLOR.rgb;
}

void fragment() {
    vec3 v = normalize(CAMERA_POSITION_WORLD-point);
    vec3 n = normalize(face);
    if(dot(n,v)<0.) n = -n;
    vec3 key = normalize(vec3(-.48,.93,.68));
    // Shoe-local height and cloth coordinates stay attached when the foot rolls.
    float seam = UV.y;
    float slide = chappal ? 1. : 0.;
    float rubber = 1.-smoothstep(.011,.024,seam);
    float gold = step(.5,UV.x);
    vec3 dye = pow(max(tint,vec3(.0001)),vec3(1./2.2));
    vec2 uv = UV2;
    float grain = sin(uv.x*2390.)*sin(uv.y*3270.);
    float fibers = texture(weave,uv*6.).r-.36;
    float fine = 1.-smoothstep(.0004,.0017,length(fwidth(uv)));
    float soft = max(0.,dot(n,key));
    float edge = pow(1.-max(0.,dot(n,v)),3.);
    float streak = pow(max(0.,dot(n,normalize(v+key))),mix(40.,14.,slide));
    vec3 light = vec3(.84,.792,.8)+vec3(.19,.217,.192)*soft+.059*n.y;
    float occlusion = .69+.31*smoothstep(.0,.033,seam);
    if (on_shelf) occlusion *= .74+.26*smoothstep(-2.33,-2.07,point.z);
    float cloth = (1.-rubber)*(1.-gold);
    float relief = cloth*(fibers*mix(.19,.42,slide)+.056*grain*fine);
    relief += rubber*fine*.064*sin(uv.y*1720.);
    vec3 coat = dye*light*(1.+relief);
    coat += (.17-.115*slide+.46*gold)*streak*(1.-rubber*.82);
    coat += vec3(1.,.82,.82)*edge*(.13+gold*.27);
    coat += gold*vec3(.25,.18,.06)*smoothstep(.28,.7,n.y);
    coat *= occlusion;
    ALBEDO = OUTPUT_IS_SRGB ? coat : pow(coat,vec3(2.2));
}
