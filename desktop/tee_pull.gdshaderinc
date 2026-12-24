// Coordinates in metres, relative to the actor's turning frame. The fitted
// surface stays skinned throughout. CUSTOM0 preserves its original pattern.
uniform bool tee_transfer = false;
uniform bool tee_base = false;
uniform bool tee_shorts = false;
uniform bool tee_clear_seat = false;
uniform float tee_time;
uniform mat4 tee_frame;
uniform vec4 tee_grip;
uniform vec2 tee_lag;
uniform vec3 tee_head;
uniform vec3 tee_hip;
uniform vec3 tee_spine;
uniform vec3 tee_shoulder_0;
uniform vec3 tee_shoulder_1;
uniform vec3 tee_elbow_0;
uniform vec3 tee_elbow_1;
uniform vec3 tee_wrist_0;
uniform vec3 tee_wrist_1;
uniform vec3 tee_palm_0;
uniform vec3 tee_palm_1;
uniform bool tee_removed = false;
uniform bool tee_print = false;
uniform bool tee_loops = false;
uniform bool tee_onepiece = false;
uniform bool tee_zipped = false;
uniform float zip_fraction;
uniform float tee_sleeve = .241;
uniform float tee_bottom = .865;
uniform float tee_fold;
uniform vec4 tee_drop;
uniform float tee_flight;
uniform float tee_land;

float tee_at(float a, float b) {
    return smoothstep(a,b,tee_time);
}

vec3 held_bundle(float angle, float v) {
    float side = sin(angle);
    float ripple = sin(v*19.+angle*3.)*.010+sin(9.*angle+3.*v)*.007;
    vec3 grasp = mix(tee_palm_0,tee_palm_1,.5+.5*side);
    vec3 cloth = vec3((.022*v+ripple)*side,.042-.188*v+ripple,
                      -(.069+ripple)*cos(angle));
    cloth.y -= .026*(1.-abs(side));
    return grasp+cloth;
}

// The opened sweater slides along the back and is drawn past one hip.
// Keep the angular coordinate continuous at the spine while the open
// edges converge on the hand. Interpolating straight to it cuts the hip.
vec3 zip_arc(float angle, float v, float ripple) {
    float wind = 1.-smoothstep(6.04,6.93,tee_time+.08*v);
    float span = mix(.66,.115,wind);
    float turn = sign(angle)*(3.141593-abs(angle))*span+1.99*wind;
    vec3 arc = vec3(.307*sin(turn),1.087-.33*v,.204*cos(turn));
    arc += vec3(.014*sin(turn),.008,.013*cos(turn))*ripple;
    arc.y -= .047*wind*sin(3.14159*v);
    vec3 gathered = vec3(.186+.112*sin(angle),1.089-.314*v,-.257-.053*cos(angle));
    gathered.z += .011*ripple;
    return mix(gathered,arc,smoothstep(5.80,6.18,tee_time+.068*v));
}

// Keep folds outside a tapered arm segment in the same moving frame
// used by the hand IK. The wrist is narrower than the elbow.
vec3 clear_segment(vec3 p, vec3 start, vec3 end, vec2 radii) {
    vec3 line = end-start;
    float u = clamp(dot(p-start,line)/max(.00001,dot(line,line)),0.,1.);
    vec3 offset = p-(start+u*line);
    float d = max(.00001,length(offset));
    return p+offset*max(0.,mix(radii.x,radii.y,u)/d-1.);
}

vec3 clear_body(vec3 p, bool sleeve, float right) {
    // Use separate rib, waist and hip envelopes. Fade at the neckline
    // and return to the exact sewn pattern after the hem is drawn down.
    float t = clamp((p.y-tee_hip.y)/max(.01,tee_spine.y-tee_hip.y),0.,1.);
    vec2 centre = mix(tee_hip.xz,tee_spine.xz,t);
    float ribs = smoothstep(.26,.88,t);
    float hips = 1.-smoothstep(.0,.41,t);
    centre.y -= .014+.025*ribs;
    vec2 size = vec2(.122,.119)+vec2(.058,.023)*hips+vec2(.049,.045)*ribs;
    vec2 r = p.xz-centre;
    float height = smoothstep(-.29,-.087,p.y-tee_hip.y)*(1.-smoothstep(-.03,.092,p.y-tee_spine.y));
    p.xz += r*max(0.,1./max(.001,length(r/size))-1.)*height;
    if (sleeve) {
        vec3 shoulder = mix(tee_shoulder_0,tee_shoulder_1,right);
        vec3 elbow = mix(tee_elbow_0,tee_elbow_1,right);
        vec3 wrist = mix(tee_wrist_0,tee_wrist_1,right);
        p = clear_segment(p,shoulder,elbow,vec2(.046,.039));
        p = clear_segment(p,elbow,wrist,vec2(.039,.028));
    }
    return p;
}

vec3 tee_position(vec3 fitted, vec4 cut, vec2 uv, mat4 model) {
    bool arm = cut.w>.5;
    bool collar = !arm && finish==8 && !tee_removed;
    float s = cut.x<0. ? -1. : 1.;
    float right = step(0.,cut.x);
    float v = clamp((1.307-cut.y)/(1.307-tee_bottom),0.,1.);
    float a = uv.x*6.2831853/(collar ? .51 : .90);
    if (!tee_print || tee_removed) {
        // Collars, straps, knit cuffs and skirt panels have separate UV
        // islands. Use their sewn position to keep the seams together.
        a = atan(cut.x,-cut.z+.021*(1.-v)-.014*v+.00001);
    }
    float gather = tee_at(4.73,5.67);
    float up = tee_at(6.11,7.06);
    float over = tee_at(6.95,7.37);
    float lower = tee_at(7.32,8.20);
    float pull = smoothstep(8.46,9.19,tee_time-.22*smoothstep(-.12,.12,cut.x));
    // A short asymmetric tug at the waist travels down both sides of
    // the skirt together. A long train should not open like a slit.
    float skirt_weight = 1.-smoothstep(.79,1.,cut.y);
    if (tee_bottom<.80 && !tee_onepiece) {
        float wave = smoothstep(8.49,9.45,tee_time-.043*sin(a)-.049*v);
        pull = mix(pull,wave,skirt_weight);
    }
    float settle = tee_at(9.23,9.57);
    vec3 c = tee_grip.xyz;
    c.y += .051;
    c = mix(c,vec3(0.,1.325,-.321),gather);
    c = mix(c,vec3(0.,1.892,-.362),up);
    c = mix(c,vec3(tee_head.x,1.903,tee_head.z),over);
    c = mix(c,vec3(0.,1.484,.003),lower);
    float open = tee_at(6.87,7.28)*(1.-tee_at(7.74,8.13));
    float ripple = sin(7.*a+v*2.7)+.42*sin(13.*a-2.*v+.8);
    vec3 p;
    float bind;
    if (arm) {
        // Carry the sleeve by its shoulder, then thread the cuff along
        // the corresponding wrist, elbow and upper arm.
        float u = clamp((abs(cut.x)-.067)/(tee_sleeve-.067),0.,1.);
        float long_arm = smoothstep(.26,.5,tee_sleeve);
        float thread = smoothstep(5.13,5.89,tee_time-mix(.48,.64,long_arm)*right);
        vec3 elbow = mix(tee_elbow_0,tee_elbow_1,right);
        vec3 wrist = mix(tee_wrist_0,tee_wrist_1,right);
        vec3 root = c+vec3(s*tee_grip.w*(.85+.28*up),-.038,0.);
        vec3 hanging = root+vec3(s*(.039-.083*long_arm)*u,-u*mix(.120,.065,gather)-.223*long_arm*u,.051*long_arm*u);
        vec3 cuff = mix(wrist,elbow,mix(mix(.21,.63,up),.025,long_arm));
        // Feed the long cuff around a bent elbow. Round off the corner
        // over a few centimetres so the inner seam compresses smoothly.
        float bend = long_arm*smoothstep(5.89,6.61,tee_time-.24*right);
        float crease = smoothstep(.43,.68,u);
        vec3 upper = mix(root,elbow,u/.56);
        vec3 lower_arm = mix(elbow,cuff,(u-.56)/.44);
        vec3 axis = normalize(mix(wrist-elbow,elbow-root,bend*(1.-crease))+vec3(0.,.00001,0.));
        vec3 lateral = normalize(cross(axis,vec3(s,.001,0.)));
        vec3 crosswise = cross(lateral,axis);
        vec3 band = (cut.y-1.2595)*s*crosswise+(cut.z-.024)*lateral;
        vec3 seam = mix(mix(root,cuff,u),mix(upper,lower_arm,crease),bend);
        float elbow_fold = sin(76.*u+cut.z*38.)*exp(-82.*(u-.56)*(u-.56));
        vec3 tube = seam+band*(mix(.79,1.12,u)+.071*elbow_fold*bend);
        hanging += vec3(s*(cut.y-1.2595)*.67,0.,(cut.z-.024)*.52);
        p = mix(hanging,tube,thread);
        bind = smoothstep(7.27,8.07,tee_time-.08*right);
    } else {
        float skirt_drop = clamp(.86-tee_bottom,0.,.82);
        float drop = mix(.49+skirt_drop,.179+.08*skirt_drop,gather)-.069*up;
        float spread = smoothstep(0.,.094,v);
        float radius = mix(.065,tee_grip.w*1.14,spread);
        float depth = mix(.035,.081,gather);
        float flare = smoothstep(.0,.6,skirt_drop)*smoothstep(.29,1.,v);
        radius += .096*flare*(1.-gather);
        depth += .032*flare*(1.-gather);
        if (tee_loops) {
            float loop = 1.-smoothstep(.05,.16,1.307-cut.y);
            radius = mix(radius,tee_grip.w,loop*(1.-gather));
        }
        radius = mix(radius,mix(.176,.220,spread),open);
        depth = mix(depth,mix(.186,.214,spread),open);
        float turn = mix(.005,.010,gather)*ripple*sin(3.14159*v);
        float sweep = 20.*v+1.7*sin(a*3.+v*1.2)+.53*cos(7.*a+tee_time);
        float folds = (.006*sin(sweep)+.003*cos(1.54*sweep+3.*a))*gather;
        float lip = collar ? .002 : 0.;
        p = c+vec3((radius+turn+lip+folds)*sin(a),-drop*v,
            -(depth+turn+lip+folds)*cos(a));
        p.y += (.007*ripple-.017*cos(a))*(1.-v)*(.7+.3*gather);
        p.y -= .028*gather*(1.-up)*(1.-abs(sin(a)))*(.3+.7*v);
        p.y += .037*up*(1.-lower)*max(0.,-cos(a));
        p.y -= (1.-abs(sin(a)))*.024*(1.-spread)*(1.-open);
        p.xz += tee_lag*v*v*(1.-gather);
        // Let the hem clear the crown before the neck opening passes down.
        // The shoulders seat first. The rolled body then unfurls to the waist.
        float buckle = smoothstep(.12,.92,clamp((1.307-cut.y)/.442,0.,1.));
        bind = mix(tee_at(7.99,8.22),pull,buckle);
        vec3 under = (inverse(tee_frame)*vec4(fitted,1.)).xyz;
        vec3 gathered = under;
        float bunch = smoothstep(.22,.70,(1.307-cut.y)/.442)*(1.-pull);
        float shift = max(0.,1.227-under.y)*.73*(1.-pull);
        gathered.y += shift;
        // Follow the bent spine as the gathered hem slides across the
        // ribs. The front panel must clear the underlayer at its new height.
        vec2 radial = vec2(sin(a),-cos(a));
        gathered.xz += radial*(.018+.008*sin(sweep)+.004*ripple)*bunch;
        gathered.z -= shift*.17;
        gathered.z -= .046*max(0.,cos(a))*smoothstep(.16,.58,v)*(1.-tee_at(7.93,8.29));
        if (tee_bottom<.8) {
            gathered.xz = mix(gathered.xz,vec2(.211,.185)*radial+vec2(0.,-.034),skirt_weight*(1.-pull));
            gathered.y += skirt_weight*(1.-pull)*(.95-cut.y)*.21;
            // Gather the skirt below the waist first. A longer skirt has
            // more folds to lift before the bodice can clear the shoulders.
            gathered.y += .016*skirt_weight*sin(9.*a+v*7.)*(1.-pull);
            gathered.z -= .031*max(0.,cos(a))*(1.-pull)*smoothstep(.07,.20,v);
        }
        gathered.y += .010*ripple*bunch;
        p = mix(p,gathered,lower);
        // As the head turns, the front and rear neck edges must stay
        // on opposite sides. Lift the rear edge over the crown first,
        // then hold the opening out to the sides until below the chin.
        float head_band = smoothstep(-.132,-.062,p.y-tee_head.y)*(1.-smoothstep(.176,.249,p.y-tee_head.y));
        if (tee_time>6.25 && tee_time<8.20) {
            vec2 axis = vec2(sin(a),-cos(a));
            vec2 offset = p.xz-tee_head.xz;
            if (over<.50) {
                float front = 1.-smoothstep(.10,.18,abs(offset.x));
                p.z = min(p.z,tee_head.z-(.191+.026*v)*front*head_band);
            } else {
                vec2 safe = vec2(.163,.206)*axis*(1.+.15*v);
                float clearance = dot(offset,axis);
                p.xz += axis*max(0.,length(safe)*head_band-clearance);
            }
        }
        p.y -= .015*buckle*sin(3.14159*smoothstep(9.02,9.49,tee_time-.12*right));
    }
    // A one-piece suit goes on feet first. Keep the waist and shoulder
    // seams separate so the lower half seats before the straps come up.
    if (tee_onepiece && tee_time>4.73) {
        float down = tee_at(4.73,5.78);
        float step_in = tee_at(5.82,7.21);
        float rise = tee_at(7.18,8.30);
        float straps = smoothstep(8.13,9.19,tee_time-.17*right);
        vec3 under = (inverse(tee_frame)*vec4(fitted,1.)).xyz;
        vec3 low = vec3(.157*sin(a),.656-.456*v,-.375-.086*cos(a));
        low.z += .35*step_in;
        low.y += .032*sin(9.*a)*v+.027*sin(9.*tee_time)*(1.-rise);
        float upper = smoothstep(.88,1.28,cut.y);
        vec3 rolled = under;
        rolled.y -= .31*upper;
        rolled.z -= .087*upper;
        p = mix(p,mix(low,rolled,rise),down);
        bind = mix(rise,straps,upper);
    }
    if (!tee_removed && tee_time<5.98) {
        // The held and fitted cuts share the same gathered position.
        float angle = arm ? s*1.57 : a;
        p = mix(held_bundle(angle,v),p,tee_at(5.26,5.98));
    }
    vec3 local = mix((tee_frame*vec4(p,1.)).xyz,fitted,max(settle,bind));
    if (!arm) {
        // Stitch the two grasp points to the constrained finger pads.
        // Tension falls off across the neighbouring stitches, so a tug on
        // one seam leaves the other half of the hem free to hang.
        float tug = tee_time-.22*right;
        float pinch = (tee_removed ? tee_at(7.18,7.55) : smoothstep(8.34,8.68,tug))
            *(1.-smoothstep(9.32,9.64,tug));
        float edge = tee_bottom<.8 ? 1.-smoothstep(.014,.132,abs(cut.y-.91)) : smoothstep(.67,.998,v);
        float grip = pinch*edge*smoothstep(.77,1.,dot(vec2(sin(a),cos(a)),vec2(s*.923,.385)));
        if (tee_removed) {
            // A dress is caught at hip level instead of reaching down to
            // the skirt's bottom edge. Keep that pinch through the lift.
            float hip = 1.-smoothstep(.015,.156,abs(cut.y-.89));
            float lift_grip = tee_at(5.01,5.65)*(1.-smoothstep(9.29,9.62,tug));
            float near = smoothstep(.71,.996,dot(vec2(sin(a),cos(a)),vec2(s*.966,.26)));
            grip = max(grip*(tee_bottom<.8 ? .1 : 1.),near*hip*lift_grip);
        }
        vec3 pad = mix(tee_palm_0,tee_palm_1,right);
        if (tee_onepiece) {
            grip = smoothstep(1.216,1.298,cut.y)*tee_at(4.73,5.78)*(1.-smoothstep(9.08,9.43,tug));
        }
        local = mix(local,(tee_frame*vec4(pad,1.)).xyz,grip*.92);
        if (!tee_removed && !tee_onepiece && tee_time>8.94) {
            // The tug travels from hip to hem. Adjacent panels sample the
            // same wave so lace, lining and stitching remain sewn together.
            float length_factor = clamp((.90-tee_bottom)*1.25,.0,1.);
            float wave_time = max(0.,tee_time-8.94-.17*right-.21*v);
            float wave = sin((17.-5.*length_factor)*wave_time)*exp(-4.1*wave_time);
            float moving = smoothstep(.56,.99,v)*(1.-tee_at(10.02,10.44));
            float kick = (.008+.023*length_factor)*wave*moving;
            vec3 flutter = vec3(sin(a),.56+.21*cos(6.*a),-cos(a))*kick;
            local += mat3(tee_frame)*flutter;
        }
    }
    if (finish==-1) {
        // The pink knit opens down the front. Release the two panels
        // above the moving slider, then let one shoulder slip at a time.
        float tape = mix(.843,1.281,zip_fraction);
        float opening = smoothstep(tape-.002,tape+.135,cut.y)*(1.-tee_at(9.44,9.69));
        opening = max(opening,1.-tee_at(7.94,8.43));
        float front = 1.-smoothstep(.0,1.62,abs(a));
        float loose = 1.-tee_at(7.29,8.27);
        float slipping = 1.-smoothstep(6.47,7.34,tee_time-.51*(1.-smoothstep(-.12,.12,cut.x)));
        vec3 panel = (inverse(tee_frame)*vec4(fitted,1.)).xyz;
        vec3 pad = mix(tee_palm_0,tee_palm_1,right);
        vec3 wrist = mix(tee_wrist_0,tee_wrist_1,right);
        vec3 elbow = mix(tee_elbow_0,tee_elbow_1,right);
        float weight = 1.-tee_at(5.29,5.96);
        if (!arm) {
            float peel = opening*front;
            float width = mix(.045+.062*(1.-v),.192,loose);
            panel.x += s*width*peel;
            panel.z -= peel*(.016+.009*sin(22.*v+2.*a));
            panel.y -= loose*(.083+.064*front);
            // The back slides down behind the shoulders and follows the
            // second sleeve around the outside of the right elbow.
            panel = mix(panel,zip_arc(a,v,ripple),loose*.52+slipping*.48);
            float grasp = smoothstep(.58,1.,abs(sin(a)))*(1.-smoothstep(.01,.29,v));
            float catch_time = 1.-smoothstep(5.96,6.37,tee_time-.18*right);
            panel = mix(panel,pad,grasp*catch_time);
        } else {
            float u = clamp((abs(cut.x)-.119)/max(.09,tee_sleeve-.119),0.,1.);
            float time = tee_time-.51*(1.-right);
            float freed = 1.-smoothstep(6.13,6.72,time);
            vec3 axis = normalize(wrist-elbow+vec3(0.,.00001,0.));
            vec3 back = normalize(cross(axis,vec3(1.,.0001,0.)));
            vec3 band = (cut.y-1.2595)*s*cross(back,axis)+(cut.z-.024)*back;
            vec3 tube = mix(elbow,mix(wrist,pad,freed),smoothstep(.12,.97,u));
            tube += band*(1.04+.069*sin(44.*u));
            vec3 seam = zip_arc(s*1.47,.09,ripple);
            tube = mix(seam,tube,smoothstep(.00,.41,u));
            panel = mix(panel,tube,slipping);
            // The empty sleeve hangs from its shoulder. The other cuff
            // stays in the second hand as the arms come back together.
            vec3 end = mix(zip_arc(s*1.06,.92,ripple),pad,right);
            vec3 hanging = mix(seam,end,u);
            hanging.y += -.143*sin(3.14159*u)+.48*(cut.y-1.2595);
            hanging.z += .77*(cut.z-.024);
            hanging.x += s*.033*sin(5.2*u)+.51*(cut.y-1.2595);
            panel = mix(panel,hanging,freed);
        }
        vec3 bundle = held_bundle(arm ? s*1.57 : a,v);
        panel = mix(panel,bundle,weight);
        vec2 delta = (panel.xz+vec2(.0,.015))/vec2(.211,.184);
        float clearance = tee_at(5.33,5.77)*(1.-tee_at(7.41,8.13));
        panel.xz += vec2(.211,.184)*delta*max(0.,1./max(.001,length(delta))-1.)*clearance;
        local = (tee_frame*vec4(panel,1.)).xyz;
    }
    if (tee_time>5.28 && tee_time<9.44) {
        float guard = tee_at(5.28,5.81)*(1.-tee_at(8.07,9.44));
        if (finish==-1) guard *= 1.-tee_at(7.68,8.35);
        if (tee_onepiece) guard *= 1.-tee_at(7.85,8.31);
        vec3 point = (inverse(tee_frame)*vec4(local,1.)).xyz;
        local += mat3(tee_frame)*(clear_body(point,arm,right)-point)*guard;
    }
    if (tee_removed && tee_fold>0.) {
        // Bring the sides together at the two fingers. A long skirt has
        // more fabric between the pinches than a tee or a thin strap.
        float u = clamp((abs(cut.x)-.067)/(tee_sleeve-.067),0.,1.);
        float along = arm ? u : v;
        float train = clamp((.86-tee_bottom)*1.51,0.,1.);
        float sleeve = smoothstep(.26,.50,tee_sleeve);
        float side = arm ? s*(1.-(.86+.79*sleeve)*u) : sin(a);
        float crease = .009*sin(5.*a+4.*along)+.008*sin(22.*along-2.*a);
        float sag = 1.-side*side;
        float depth = arm ? -.054+(cut.z-.024)*.52 : -.050*cos(a);
        float weight = along*(.23+.11*train);
        vec3 bundle = vec3(side*(.032*along+crease),-weight-.033*sag+crease,
            depth+crease+.034*sin(4.5*along));
        if (arm) bundle.y += .48*(cut.y-1.2595);
        vec3 grasp = mix(tee_palm_0,tee_palm_1,.5+.5*side);
        vec3 held = (tee_frame*vec4(grasp+bundle,1.)).xyz;
        // The folded neck and hem reach the cushion at different times.
        // Lay the fabric down in shallow alternating folds, with the cuffs
        // on top. Fix the resting shape in room space as LIYA walks away.
        float phase = along*(9.75+train*9.7)+1.2*side+.49*sin(4.*a);
        float roll = sin(phase);
        float width = .142+.046*along+.042*train*along+crease;
        float spring = (1.-smoothstep(.22,.52,tee_land))*exp(-6.*tee_land);
        float wave = sin(tee_land*28.-4.7*along+.9*side)*spring;
        float lengthwise = .319+.129*train;
        vec3 rest = vec3(width*side+.016*sin(5.4*along),
            -depth*(1.-.48*tee_drop.w)+crease+.016*roll+.009*train,
            .049+(.51-along)*lengthwise+.026*cos(phase)+.021*side);
        if (arm) {
            rest.z += .055*(cut.y-1.2595)+.037*s*sin(3.14159*u);
            rest.y += .018+.021*abs(sin(4.7*u))+.011*s;
        }
        rest.y += .017*wave*along;
        rest.xz += vec2(side,.4)*(.013*wave+.017*roll)*along;
        // Velvet is crowned at y=.465. Only fabric past the piping can
        // hang freely down the rounded edge.
        float edge = smoothstep(.248,.342,length(rest.xz));
        rest.y = max(-.046+.002*roll,rest.y)-.084*edge*edge;
        if (tee_clear_seat) {
            rest.z = .121+.38*rest.z;
            rest.x *= .81;
            rest.y -= .01;
        }
        vec3 landed = (inverse(model)*vec4(tee_drop.xyz+rest,1.)).xyz;
        local = mix(local,mix(held,landed,tee_flight),tee_fold);
    }
    return local;
}
