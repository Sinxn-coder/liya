shader_type spatial;
render_mode unshaded, cull_disabled;

// Two rows of stitching along the folded cotton edge. Coordinates follow
// the band around the body so the stitches stay put as the pelvis turns.
void fragment() {
    float a = UV.x;
    float y = UV.y;
    float pixel = max(.0002,fwidth(y));
    float seam = min(abs(y-.004),abs(y-.030));
    float thread = 1.-smoothstep(.0003,.0006+pixel,seam);
    float stitches = .64+.36*sin(a*173.)*(1.-smoothstep(.008,.028,fwidth(a)));
    float side = smoothstep(.0,.8,abs(sin(a)));
    float roll = smoothstep(.032,.036,y);
    float ridge = exp(-pow(abs(y-.033)*720.,2.));
    float tone = .998-.059*side-.104*thread*stitches-.138*roll+.035*ridge;
    float front = abs(a-3.14159265);
    float centre = 3.14159265-front;
    float seam_line = 1.-smoothstep(.002,.009+fwidth(a),centre);
    vec2 button = vec2(centre*.114,y-.017);
    float radius = length(button);
    tone -= .085*seam_line;
    tone -= .22*(1.-smoothstep(.004,.0058+pixel,radius));
    tone += .15*(1.-smoothstep(.002,.004+pixel,radius));
    vec3 white = vec3(.995,.991,1.)*tone;
    ALBEDO = OUTPUT_IS_SRGB ? white : pow(white,vec3(2.2));
}
