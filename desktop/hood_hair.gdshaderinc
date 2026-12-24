uniform bool hood_up = false;
uniform mat4 to_rest_head;

vec3 tuck_under_hood(vec3 vertex) {
    // Fold the long ends under at the nape in the moving head's frame.
    // This leaves the bangs and the original animated hair rig intact.
    vec3 local = (to_rest_head*vec4(vertex,1.)).xyz;
    vec3 p = local;
    float nape = 1.282+.054*smoothstep(.016,.145,abs(p.x));
    float d = p.y-nape;
    float turn = 1.-smoothstep(1.23,1.38,p.y);
    float taper = 1.-smoothstep(1.33,1.439,p.y);
    p.y = nape+.5*(d+sqrt(d*d+.00018))+.18*max(0.,-d);
    p.x *= 1.-.19*taper;
    p.z = mix(p.z,clamp(p.z+.057,.024,.109),turn);
    // Keep every lock inside the hood even on a quick change of direction.
    vec2 centre = vec2(0.,.024);
    vec2 limit = mix(vec2(.076,.084),vec2(.125,.136),smoothstep(1.295,1.445,p.y));
    p.z = mix(max(.037,p.z),p.z,smoothstep(1.307,1.359,p.y));
    vec2 radial = (p.xz-centre)/limit;
    p.xz = centre+(p.xz-centre)/max(1.,length(radial));
    return vertex + transpose(mat3(to_rest_head))*(p-local);
}
