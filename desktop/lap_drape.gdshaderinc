// The dress shell, lace edging and apron share a centreline through the
// posed legs. All distances are in the skeleton's local metre scale.
uniform vec4 lap_pose; // seated blend, doorway gather, foam height, edge depth
uniform vec3 lap_legs[6]; // hips, knees, ankles in left/right pairs
uniform mat4 lap_bind;
uniform float reading_pose;
uniform float reading_tuck;
uniform vec4 hand_pads[24]; // palm and five tapered finger capsules per side

// Use the nearest pad, so overlapping fingers cannot stack displacements.
// The edge of the imprint gathers slightly before it fades into the drape.
float press_cloth(inout vec3 p, inout vec3 n, float y) {
    if (y > .972 || y < .38) return 0.;
    float gap = .021;
    vec3 toward = vec3(0.);
    for (int side=0; side<2; side++) {
        int base = side*12;
        vec3 offset = hand_pads[base].xyz-p;
        if (dot(offset,offset) > .039) continue;
        for (int i=0; i<12; i+=2) {
            vec4 a = hand_pads[base+i];
            vec4 b = hand_pads[base+i+1];
            vec3 axis = b.xyz-a.xyz;
            float u = clamp(dot(p-a.xyz,axis)/max(1e-8,dot(axis,axis)),0.,1.);
            vec4 centre = mix(a,b,u);
            vec3 diff = centre.xyz-p;
            float dist = length(diff)-centre.w;
            if (dist < gap) {
                gap = dist;
                toward = diff;
            }
        }
    }
    if (gap >= .017) return 0.;
    vec3 out_dir = normalize(mix(vec3(p.x,0.,p.z),vec3(0.,.2,-.035),lap_pose.x));
    float contact = 1.-smoothstep(-.011,.006,gap);
    float rim = smoothstep(-.003,.005,gap)*(1.-smoothstep(.005,.017,gap));
    float soft = 1.-smoothstep(.862,.972,y);
    float depth = mix(.013,.004,lap_pose.x)*soft*contact;
    p -= out_dir*(depth-.0014*soft*rim);
    vec3 slope = toward-out_dir*dot(toward,out_dir);
    n = normalize(n + slope*(13.*rim-32.*contact)*soft);
    return contact*soft;
}

void drape_seated(inout vec3 p, inout vec3 n, vec3 cut, float length_m) {
    float along = clamp((1.008-cut.y)/length_m,0.,1.);
    float hem = smoothstep(.0,.83,along);
    // Gather a wide skirt just enough to pass between the jambs.
    float clearance = max(0.,abs(p.x)-.203);
    p.x -= sign(p.x)*clearance*.82*lap_pose.y;
    if (cut.y>.996) return;

    float across = smoothstep(-.101,.101,cut.x);
    vec3 hip = mix(lap_legs[0],lap_legs[1],across);
    vec3 knee = mix(lap_legs[2],lap_legs[3],across);
    vec3 foot = mix(lap_legs[4],lap_legs[5],across);
    vec2 axis = normalize(knee.yz-hip.yz);
    vec2 shin = normalize(foot.yz-knee.yz);
    float thigh = length(knee.yz-hip.yz);
    float angle = atan(-axis.y,-axis.x);
    float front = clamp(-cut.z/max(.01,length(cut.xz)),-1.,1.);
    float side = 1.-abs(front);
    float wrap = smoothstep(.23,1.23,angle);
    float amount = lap_pose.x*smoothstep(.021,.144,1.008-cut.y);
    // Allow the outside of the bent joint to use more cloth. The inner
    // edge gathers behind the knee, with the long panels hanging down.
    float short_hem = 1.-smoothstep(.37,.45,length_m);
    float gather = short_hem*smoothstep(.025,.215,.98-cut.y);
    float run = .854-cut.y+mix(.083+.068*front,.165+.041*front,gather)*wrap;
    float bend = smoothstep(thigh-.069,thigh+.057,run);
    float over = max(0.,run-thigh);
    vec2 extension = mix(axis,shin,bend);
    vec2 dir = normalize(extension);
    vec2 centre = hip.yz + axis*min(run,thigh) + shin*over;
    vec2 top = vec2(-dir.y,dir.x);
    float ripple = (length(cut.xz)-length(p.xz))*.16;
    float fold = (.004+.008*hem)*sin(15.*atan(cut.z,cut.x)+5.*along);
    float edge = smoothstep(.0,.25,over);
    // In the seated rig the thigh surface is 72 mm above the bone,
    // tapering to 52 mm at the kneecap. Flatten folds at contact and
    // let them open again below each knee, independently of its height.
    float u = run/thigh;
    float support = smoothstep(.03,.36,u)*(1.-smoothstep(.01,.15,over));
    float radius = mix(.114,.086,smoothstep(-.018,.37,u));
    radius -= .015*smoothstep(.48,.93,u);
    radius += .014*side+edge*.045;
    radius += (fold+clamp(-ripple,-.008,.008))*mix(1.,.29,support);
    if (finish==21 || finish==27 || finish==20 || finish==24) radius += .005;
    float crown = sign(front)*sqrt(abs(front));
    vec3 target = vec3(cut.x,centre+top*(crown*radius));
    // Keep the side seams apart around the knees. A short gathered
    // ruffle unrolls as the leg bends, retaining the trim at the hem.
    target.x += .017*gather*sign(cut.x)*side;
    target.x += mix(hip.x,knee.x,smoothstep(.0,thigh,run))-(across-.5)*.154;
    target.x *= 1.+.088*(1.-hem)-.11*hem*(1.-edge);
    target.y -= .015*side*hem;
    target.y -= .018*hem*smoothstep(.075,.21,over)*smoothstep(.06,.46,front);
    // Keep the rear return above the cushion until it passes the edge.
    float on_seat = smoothstep(lap_pose.w-.052,lap_pose.w+.035,target.z);
    float seat_y = lap_pose.z-.047*(1.-smoothstep(.115,.206,abs(target.x)));
    target.y += max(0.,seat_y-target.y)*on_seat;
    // Ease the train around the slippers. The free edge hangs down
    // under gravity even when the shins angle forward in a recline.
    float toe = smoothstep(.35,.83,front)*smoothstep(.65,.88,length_m);
    float toe_line = mix(knee.z-.073,foot.z-.204,clamp(over/.40,0.,1.));
    target.z -= max(0.,target.z-toe_line)*toe*smoothstep(.0,.16,over);
    target.y -= .105*abs(shin.y)*smoothstep(.24,.56,over);
    p = mix(p,target,amount);
    // During the stride each shin has a different pitch. Move the
    // approaching panel ahead of its knee without lifting the far side.
    float forward = smoothstep(-.02,.62,front);
    float at_knee = clamp((hip.y-p.y)/max(.021,hip.y-knee.y),0.,1.);
    vec3 leg = mix(hip,knee,at_knee);
    float below = clamp((knee.y-p.y)/max(.02,knee.y-foot.y),0.,1.);
    leg = mix(leg,foot,below);
    float lift = max(0.,p.z-leg.z+.094);
    p.z -= lift*forward*smoothstep(.04,.20,1.008-cut.y)*(1.-lap_pose.x);
    vec2 normal = vec2(-n.y*dir.x+n.z*dir.y,-n.y*dir.y-n.z*dir.x);
    n.yz = mix(n.yz,normal,amount);
    n = normalize(n);
    // Follow the full hip and knee lines through the roll. The seated
    // projection onto YZ would cut through the thighs as they turn.
    if (reading_pose>0.) {
        float back = smoothstep(-.55,.56,-front);
        vec3 root = .5*(lap_legs[0]+lap_legs[1]);
        vec3 fold_line = .5*(lap_legs[2]+lap_legs[3]);
        vec3 leg_axis = normalize(fold_line-root);
        vec3 lateral = lap_legs[3]-lap_legs[2]+lap_legs[1]-lap_legs[0];
        vec3 rear = normalize(cross(leg_axis,lateral));
        lateral = cross(rear,leg_axis);
        // Fold the rear panels short of the bent calves.
        float span = length(fold_line-root);
        float limit = span+mix(.034,-.062,back);
        // Keep the back and side panels over the thighs when the knees
        // separate. The edge still follows each garment's own hem.
        float cover = smoothstep(.09,.29,.854-cut.y);
        float spacing = length(lap_legs[3]-lap_legs[2]);
        float ease = clamp(.5*spacing-.071,0.,.044);
        float short_cut = 1.-smoothstep(.36,.55,length_m);
        run = .854-cut.y+.039*front+cover*(.032+.03*back);
        run += short_cut*hem*hem*(.065+.049*(1.-reading_tuck));
        float excess = max(0.,run-limit+.075);
        float gather_run = run-excess*excess/(excess+.075);
        float bunch = smoothstep(.0,.24,excess);
        float wave = sin(50.*run+4.*atan(cut.z,cut.x));
        float edge_y = gather_run+.006*bunch*wave;
        vec3 line = root+edge_y*leg_axis;
        float width = .18+.026*hem+.007*bunch*wave+ease*cover;
        float seam = cut.x/max(.01,length(cut.xz));
        float spread = sign(seam)*pow(abs(seam),.81)*width;
        float roundness = sqrt(max(0.,1.-pow(abs(seam),4.)));
        float ridge = .138-.044*smoothstep(.01,.30,run)+.022*hem;
        // Fold the last few centimetres down against the calves. Soften
        // the high points of the pleats where they turn back on themselves.
        float return_edge = smoothstep(.69,1.,along)*reading_tuck;
        ridge += fold*.48+.006*wave*bunch+.012*bunch;
        ridge -= .039*return_edge;
        spread *= 1.-.05*return_edge;
        float clearance_high = .115-.019*reading_tuck;
        float height = mix(-clearance_high,roundness*ridge-.022*side,back);
        height += .006*hem*sin(16.*atan(cut.z,cut.x)+5.*run);
        vec3 prone = line+lateral*spread+rear*height;
        // While her legs hang over the front, let the front panels
        // round the kneecaps. Draw them back as the calves come up.
        float wrap_length = max(0.,run-span+.075);
        float roll = smoothstep(.0,.21,wrap_length)*(1.-reading_tuck)*(1.-back);
        vec3 shin_axis = normalize(lap_legs[4]+lap_legs[5]-2.*fold_line);
        vec3 cuff = fold_line+lateral*spread+leg_axis*(.104+.008*wave);
        cuff += shin_axis*min(.208,wrap_length*.62);
        prone = mix(prone,cuff,roll);
        float turn = reading_pose*smoothstep(.023,.157,1.008-cut.y);
        p = mix(p,prone,turn);
        n = normalize(mix(n,lateral*seam-rear*front-.09*leg_axis,turn));
    }
}

// World heights of the oak boards, brass threshold and petal rug.
// Leave a small margin along their edges for triangles spanning a step.
float hem_support(vec2 xz) {
    float sill = .007*(1.-smoothstep(.15,.23,abs(xz.x-2.39)));
    vec2 rug = (xz-vec2(3.90,-1.02))/vec2(1.138,.765);
    return .003+max(sill,.015*(1.-smoothstep(1.09,1.16,length(rug))));
}

// Resolve contact last, after skinning, moving folds and pose blending.
// Redirect excess length outwards, preserving low ridges along the train.
vec3 pool_hem(vec3 world, vec2 centre) {
    vec2 delta = world.xz-centre;
    vec2 outward = delta/max(.001,length(delta));
    float floor_y = hem_support(world.xz);
    float press = max(0.,floor_y+.016-world.y);
    float angle = atan(delta.y,delta.x+.000001);
    float fold = .5+.5*sin(16.*angle+8.*length(delta));
    float spread = .115*press/(.115+press);
    world.xz += outward*spread*(.68+.26*fold);
    // A rounded bend eases into support instead of snapping flat.
    floor_y = hem_support(world.xz);
    float gap = world.y-floor_y;
    float bend = max(.0,.016-abs(gap));
    world.y = floor_y+max(.0,gap)+bend*bend/.064+.006*fold*smoothstep(.0,.04,press);
    return world;
}
