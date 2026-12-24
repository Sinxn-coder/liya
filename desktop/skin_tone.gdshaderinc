// Light tone sampled from Free3's face and hand textures (#faebde).
vec3 liya_skin_base() {
    vec3 tone = vec3(250.,235.,222.) / 255.;
    return OUTPUT_IS_SRGB ? tone : pow((tone + .055) / 1.055, vec3(2.4));
}

// Preserve the pale painted base. Light from the room and a wide window
// adds a moving highlight without a stepped shadow across the skin.
vec3 liya_skin_finish(vec3 pigment, vec3 normal, vec3 view, vec3 key, float coverage) {
    vec3 n = normalize(normal);
    vec3 v = normalize(view);
    if (dot(n,v)<0.) n = -n;
    vec3 half_dir = normalize(v + key);
    float light = smoothstep(-.58, .93, dot(n,key));
    float gloss = pow(max(dot(n,half_dir),0.), 24.);
    // A tall window has a brighter centre and a broad, soft reflection.
    float window = max(dot(n,normalize(v+vec3(-.40,.065,.20))),0.);
    float glint = .16*pow(window,9.) + .52*pow(window,56.);
    float rim = pow(1.-clamp(dot(n,v),0.,1.), 2.);
    float shine = .036 + .14*light + .32*gloss + glint + .16*rim;
    return mix(pigment, vec3(1.), coverage * min(shine,.84));
}
