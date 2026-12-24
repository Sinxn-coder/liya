// A broad reflection of the room light plus a softer fibre highlight at
// grazing angles. Inputs share one coordinate frame and use display RGB.
vec3 cloth_lustre(vec3 base_rgb, vec3 normal, vec3 eye, vec3 key, float polish) {
    vec3 half_dir = normalize(eye+key);
    float face = clamp(dot(normal,eye),0.,1.);
    float direct = smoothstep(-.36,.82,dot(normal,key));
    float highlight = clamp(dot(normal,half_dir),0.,1.);
    float lobe = pow(highlight,mix(9.,32.,polish));
    float rim = pow(1.-face,2.6)*(.28+.72*direct);
    float silk = (.065+.20*polish)*lobe + .20*rim;
    vec3 thread = mix(vec3(1.,.985,.995),base_rgb,.23);
    vec3 bounce = thread*(.38+.62*(1.-base_rgb))*silk;
    return min(vec3(1.),base_rgb+bounce);
}
