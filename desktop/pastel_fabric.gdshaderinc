// Measurements are in metres on the unpressed upholstery or the flat cut.
uniform sampler2D bow_art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

const vec3 VANILLA = vec3(1.,.967,.888);
const vec3 BERRY = vec3(.85,.32,.52);

vec3 applique(vec3 ground, vec4 ink) {
    vec3 print_color = OUTPUT_IS_SRGB ? ink.rgb : pow(ink.rgb,vec3(.454545));
    return mix(ground,print_color,ink.a);
}

float painted(float dist) {
    float w = max(.0003,.58*fwidth(dist));
    return 1.-smoothstep(-w,w,dist);
}

float gingham(vec2 cut, float width) {
    vec2 p = cut*3.14159265/width;
    vec2 aa = clamp(fwidth(p)*.55,vec2(.02),vec2(1.));
    vec2 bands = smoothstep(-aa,aa,cos(p));
    return (bands.x+bands.y)*.5;
}

float confetti(vec2 cut) {
    vec2 point = cut/.093;
    vec2 a = (fract(point)-.5)*.093;
    vec2 b = (fract(point+.5)-.5)*.093;
    float dot_print = painted(length(a)-.0044);
    float spark = pow(abs(b.x)/.008,.6)+pow(abs(b.y)/.011,.6);
    return max(dot_print,painted(spark-1.));
}

// A scalloped edge with eyelet holes and a narrow line of stitching.
vec3 lace(vec3 ground, float across, float depth, float width) {
    float local = (fract(across/width)-.5)*width;
    vec2 edge = vec2(local,max(depth,0.));
    float scallop = painted(length(edge)-width*.515)*painted(-depth-.003);
    float eyelet = painted(length(vec2(local,depth-.29*width))-.081*width);
    float stripe = painted(abs(depth+.004)-.005);
    float stitch = painted(abs(depth+.014)-.0013);
    return mix(ground,VANILLA,max(max(scallop-eyelet,stripe),stitch*.92));
}

vec3 cel_fabric(vec3 ink, vec3 n, vec3 view, vec3 key_dir, float occlusion, float nap) {
    // Soft bands of cool shadow and warm light, with a fine plum silhouette.
    float light = .63*dot(n,key_dir)+.30*n.y+.07;
    float fill = smoothstep(-.26,.02,light);
    float sun = smoothstep(.36,.54,light);
    float bright = smoothstep(.76,.86,light);
    vec3 shade = mix(vec3(.742,.637,.788),vec3(.905,.817,.918),fill);
    shade = mix(shade,vec3(.993,.968,.997),sun)+vec3(.039,.029,.017)*bright;
    float facing = clamp(dot(n,view),0.,1.);
    float shine = smoothstep(.53,.83,1.-facing)*(.4+.6*sun);
    vec3 color = ink*(shade+nap)+vec3(.081,.069,.056)*shine;
    color *= mix(vec3(.45,.284,.48),vec3(1.),clamp(occlusion,0.,1.));
    float contour = 1.-smoothstep(.025,.165,facing);
    return mix(color,color*vec3(.63,.46,.65),contour*.83);
}
