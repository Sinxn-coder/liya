shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 dye : source_color;
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int part;
varying vec3 rest;

void vertex() {
    // Both the rig and the parked pair carry the same local coordinates.
    rest = vec3(abs(UV.x)-.079,UV.y,UV2.x);
}

void fragment() {
    vec3 n = normalize(NORMAL);
    if (dot(n,VIEW)<0.) n = -n;
    vec3 key = normalize(mat3(VIEW_MATRIX)*vec3(-.47,.91,.35));
    float light = smoothstep(-.65,.96,dot(n,key));
    float soft = pow(1.-clamp(dot(n,VIEW),0.,1.),2.6);
    vec3 fabric = OUTPUT_IS_SRGB ? dye : pow(max(dye,vec3(.0001)),vec3(1./2.2));
    vec3 ivory = vec3(1.,.978,.933);
    float fine = 1.-smoothstep(.00055,.0035,length(fwidth(rest)));
    float grain = texture(weave,(rest.xz+vec2(.25,.72)*rest.y)*8.).r;
    float threads = (grain-.36)*fine;
    float shine = .035;
    if (part==0) {
        // Strawberry gingham and a row of short running stitches on
        // either side of the padded band. Follow its arched edges.
        float arc = sqrt(max(0.,1.-pow(min(1.,abs(rest.x)/.043),2.)));
        float along = rest.z+.091-.003*arc;
        vec2 cloth = vec2(rest.x*(1.+.27*(1.-arc)),along);
        vec2 grid = cos(cloth*(6.283185/.017));
        vec2 checks = mix(vec2(.5),smoothstep(vec2(-.19),vec2(.19),grid),fine);
        fabric = mix(fabric,ivory,.19*(checks.x+checks.y));
        float seam = min(along,.053-along);
        float stitches = (1.-smoothstep(.0004,.0011,abs(seam-.005)))*smoothstep(-.6,.05,cos(cloth.x*930.));
        fabric = mix(fabric,ivory,.97*stitches*fine);
        float patch = length(vec2(rest.x,(rest.z+.062)*1.30));
        fabric *= (1.+.14*threads)*(.81+.19*smoothstep(.015,.027,patch));
    } else if (part==1) {
        // Softly quilted footbed with a narrow rolled border.
        vec2 q = sin(vec2(rest.z-rest.x,rest.z+rest.x)*163.);
        float quilt = smoothstep(.0,.22,abs(q.x*q.y));
        fabric *= .946+.054*quilt+.12*threads;
        fabric *= .87+.13*smoothstep(.0,.052,abs(rest.z+.064));
    } else if (part==4) {
        fabric *= .92+.045*cos(rest.z*1370.)*fine;
    } else if (part==5 || part==6) {
        shine = .16;
    } else if (part==7 || part==8) {
        shine = .008;
    }
    float gloss = pow(max(0.,dot(n,normalize(key+VIEW))),22.);
    vec3 color = fabric*mix(vec3(.83,.76,.80),vec3(1.,.99,.99),light);
    color += ivory*(shine*gloss+.067*soft);
    color *= .80+.20*smoothstep(-.014,.016,rest.y);
    ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color,vec3(0.)),vec3(2.2));
}
