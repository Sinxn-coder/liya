// Coordinates follow the cut pieces in metres, including during the
// transfer from the hanger. Fade individual yarns at their sampling limit.
float thread_wave(float phase) {
    return cos(phase)*(1.-smoothstep(1.,3.14,fwidth(phase)));
}

float tulle_net(vec2 uv) {
    vec2 bias = vec2(uv.x+.73*uv.y,uv.x-.73*uv.y);
    float a = thread_wave(1611.*bias.x);
    float b = thread_wave(1611.*bias.y);
    return .5+.21*(a+b)+.08*a*b;
}

float bridal_lace_mask(vec2 uv) {
    // The same six-petal motif on the bodice, sleeve tops and hem.
    // Embroidered petals sit on a lighter ground of connecting threads.
    float pixel = max(length(dFdx(uv)),length(dFdy(uv)));
    vec2 cell = (fract(uv/.042)-.5)*.042;
    float r = length(cell);
    float a = atan(cell.y,cell.x+.000001);
    float edge = r-(.011+.0042*cos(6.*a));
    float outline = painted(abs(edge)-.0011);
    float vein = painted(abs(sin(3.*a))*r-.00058);
    float petal = painted(edge)*smoothstep(.003,.007,r);
    float core = max(painted(r-.00265),painted(abs(r-.00465)-.00083));
    float mesh = abs(cell.x)+abs(cell.y)-.021;
    float bridge = painted(abs(mesh+.0012*cos(6.*a))-.00082);
    float stitch = .32+.12*thread_wave(3450.*r);
    float flower = max(max(core,outline),petal*(stitch+.28*vein));
    float embroidery = max(flower,.52*bridge)+.10*tulle_net(uv);
    float binding = abs(uv.y-1.261);
    float cord = painted(abs(binding-.0026)-.00085);
    float stitch_line = painted(binding-.0013)*(.68+.32*thread_wave(1396.*uv.x));
    return max(mix(embroidery,.32,smoothstep(.006,.017,pixel)),max(cord,stitch_line));
}

float satin_gathers(vec2 uv) {
    // Fine creases fan out from the waistband and relax down the skirt.
    float drop = max(0.,uv.y-.39);
    float panel = smoothstep(.39,.425,uv.y);
    float u = uv.x*6.283185/.90;
    float seams = 52.*u+1.9*sin(9.*u+5.*drop)+2.4*drop;
    float gathers = thread_wave(seams)+.31*thread_wave(2.*seams+.4);
    float bias = thread_wave(11.*u+62.*drop+1.4*sin(8.*u+8.*drop));
    return panel*(gathers*exp(-3.3*drop)+.52*bias);
}

vec3 ivory_finish(vec3 base, vec3 n, vec3 view, vec3 key, vec3 across,
                  float relief, float nap, float yarn, float ao, vec2 uv) {
    // Satin reflects in broad bands along the warp. Lace and net scatter
    // light across the raised yarn, leaving the lining visible in the gaps.
    vec3 h = normalize(view+key);
    float warp = dot(across,h)*inversesqrt(max(dot(across,across),1e-8));
    float glint = exp(-13.*warp*warp)*pow(max(0.,dot(n,h)),4.);
    float grazing = pow(1.-clamp(dot(n,view),0.,1.),2.);
    float fold = 1.-clamp(ao,0.,1.);
    float value = .12*(nap-.18)-.07*fold;
    if (finish==19) {
        value += .094*glint+.025*grazing-.032+.016*relief+.27*yarn;
        // The overhanging tulle casts a narrow scalloped shadow on satin.
        float edge = .705-.013*cos(22.*uv.x*6.283185/.90);
        if (worn) value -= .064*exp(-abs(uv.y-edge)/.014);
    } else if (finish==20) {
        value += .13*(relief-.40)+.023*grazing+.52*yarn;
    } else {
        value += .115*(relief-.5)+.032*grazing-.028+.52*yarn;
    }
    vec3 silk = base+vec3(1.,.99,.97)*value;
    // Roll bright glints off smoothly so the weave survives the lights.
    vec3 high = max(silk-.939,vec3(0.));
    return silk-high+high/(1.+high*16.4);
}
