// Dynamic window sun/moon projection, sky ambient and warm ceiling light wash driven by laptop local time.
uniform float drawn = 0.;
uniform float slide_fraction = 0.;
uniform float day_hour = 14.;
uniform float sky_day = 1.;
uniform float dawn_mix = 0.;
uniform float sunset_mix = 0.;
uniform float sun_power = 1.;
uniform float roof_lamp = .28;
uniform vec3 sun_ray = vec3(-1., .91, -.28);
uniform vec3 sun_color = vec3(1., .842, .545);
uniform vec3 room_ambient = vec3(1., 1., 1.);
uniform vec3 window_glow = vec3(.95, .97, 1.);

float window_sun(vec3 p) {
    float travel = p.x + 2.30;
    if (travel < -.02) return 0.;
    float z = p.z - .12 + travel * sun_ray.z;
    float h = p.y + travel * sun_ray.y;
    float soft = .006 + max(travel, 0.) * .011;
    float frame = 1. - smoothstep(-soft, soft, max(abs(z) - .962, abs(h - 1.60) - .612));
    float bar = min(abs(z + 1.006 * slide_fraction), abs(z - .982 + 1.006 * slide_fraction));
    float pane = 1. - smoothstep(.988 - 1.006 * slide_fraction - soft, .988 - 1.006 * slide_fraction + soft, z);
    float divider = .83 * (1. - smoothstep(.0, .04 + soft, min(bar, abs(h - 1.925) * 1.6))) * pane;
    // At the curtain track, the ray is already below the top of the sash.
    float drop = clamp((2.47 - h + .127) / 2.438, 0., 1.);
    float width = .48 + .24 * pow(drop, 1.65) + .021 * sign(z + .039) * sin(3.14159 * drop);
    float gap = 1.385 + .023 * drop * drop - mix(width, 1.403, drawn);
    float fringe = 1. - smoothstep(gap - .036, gap + .052, abs(z + .039));
    float leaf = sin(p.x * 12. + p.z * 19.) + sin(p.z * 28. - p.x * 9.) + .42 * sin(36. * (p.x + p.z));
    float dapple = 1. - .38 * smoothstep(.22, .96, abs(z)) * smoothstep(.1, 1.5, leaf);
    return frame * (1. - divider) * (.066 + .934 * fringe) * dapple * (1. - .986 * drawn);
}

float point_lamp(vec3 p, vec3 n, vec3 src, float falloff) {
    vec3 delta = src - p;
    float d2 = dot(delta, delta);
    vec3 dir = delta * inversesqrt(max(d2, .008));
    float incidence = max(0.,dot(n,dir));
    float cone = .53+.47*smoothstep(-.42,.91,dir.y);
    return (.24+.76*incidence)*cone / (1.+falloff*d2);
}

vec3 roof_light_wash(vec3 p, vec3 n) {
    if (roof_lamp <= .001) return vec3(0.);
    // Central sakura-blossom chandelier plus four corner blossom lamps.
    float total = .78 * point_lamp(p, n, vec3(0., 2.55, .08), .25);
    total += .27 * point_lamp(p, n, vec3(-1.08, 2.66, -1.24), .42);
    total += .27 * point_lamp(p, n, vec3(1.08, 2.66, -1.24), .42);
    total += .27 * point_lamp(p, n, vec3(1.08, 2.66, 1.36), .42);
    total += .27 * point_lamp(p, n, vec3(-1.08, 2.66, 1.36), .42);
    float strength = roof_lamp * (1.-.53*sky_day);
    // Warm direct light plus diffuse cream light reflected by the ceiling.
    return (vec3(1.,.811,.574)*total + vec3(.116,.099,.073))*strength;
}

vec3 room_ambient_light(vec3 color, vec3 p, vec3 n) {
    float curtain_shade = drawn * (.24 + .76 * sky_day);
    vec3 ambient = room_ambient * mix(vec3(1.), vec3(.76, .732, .802), curtain_shade);
    vec3 to_win = vec3(-2.30, 1.60, .12) - p;
    float win_falloff = exp(-.24 * dot(to_win, to_win));
    float win_face = .35 + .65 * max(0., dot(n, normalize(to_win)));
    vec3 win_spill = window_glow * win_falloff * win_face * (1. - .86 * drawn) * mix(.24, .11, sky_day);
    return color * (ambient + roof_light_wash(p, n) + win_spill);
}

vec3 room_daylight(vec3 color, vec3 p, vec3 n) {
    float incidence = max(0., dot(n, normalize(sun_ray)));
    vec3 base = room_ambient_light(color, p, n);
    float direct = window_sun(p)*sun_power*incidence;
    if (p.y<.02 && direct>.001) {
        // Trace the incoming ray past the bed platform and the sofa.
        // Contact stays sharp, the shadow spreads beyond the footboard.
        float reach = .57/max(.05,sun_ray.y);
        vec2 bed = p.xz-vec2(-.915,-1.418);
        float x = clamp(bed.x,0.,reach);
        vec2 d = abs(bed+vec2(-x,x*sun_ray.z))-vec2(.765,1.06);
        direct *= smoothstep(-.035,.049+.031*x,max(d.x,d.y));
        float u = clamp(p.x+1.495,0.,.46/max(.05,sun_ray.y));
        d = abs(p.xz-vec2(-1.495,2.101)+vec2(-u,u*sun_ray.z))-vec2(.7894,.411);
        direct *= smoothstep(-.04,.055+.033*u,max(d.x,d.y));
    }
    vec3 lit = base+sun_color*direct*(.12+.39*color);
    // Roll the brightest highlights off before they lose their grain.
    vec3 excess = max(vec3(0.),lit-.866);
    return min(lit,vec3(.866))+.134*excess/(.134+excess);
}
