shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform bool fitted = false;
uniform int design = 0;
uniform vec3 dye = vec3(1.);
uniform vec2 grip_weight = vec2(0.);
uniform vec2 waist_drop = vec2(0.);
uniform vec2 cloth_lag = vec2(0.);
uniform vec3 window_tint = vec3(1.);
#include "res://fabric_finish.gdshaderinc"
uniform float phase;
uniform mat4 frame;
uniform mat4 packet;
uniform vec3 left_hand;
uniform vec3 right_hand;
uniform vec3 left_hip;
uniform vec3 right_hip;
uniform vec3 left_knee;
uniform vec3 right_knee;
uniform vec3 left_ankle;
uniform vec3 right_ankle;
uniform vec3 left_toe;
uniform vec3 right_toe;
uniform vec2 release_cuff;
uniform vec2 ankle_lift;
varying float shade;
varying vec3 draped;
varying vec3 fabric_rest;
varying float layer;

float at(float a, float b) {
    return smoothstep(a,b,phase);
}

// Prevent the interpolated sweep from cutting across a bent leg. The
// radius tapers from the thigh to the ankle. Use a separate axis per leg.
vec3 outside_limb(vec3 p,vec3 knee,vec3 end, float radius) {
    vec3 v = end-knee;
    float t = clamp(dot(p-knee,v)/max(.00001,dot(v,v)),0.,1.);
    vec3 d = p-(knee+t*v);
    float r = max(.00001,length(d));
    return p+d*max(0.,mix(.084,radius,t)/r-1.);
}

void vertex() {
    shade = 1.;
    fabric_rest = CUSTOM0.xyz;
    layer = fitted ? 0. : CUSTOM0.w;
    if (layer>1.5) {
        // Enclose the gathered cuffs as the palms turn inwards. Each
        // return of the cotton has a curved edge, seam and contact shadow.
        float tuck = at(5.29,5.91);
        float park = at(5.78,5.89);
        vec3 roll = CUSTOM0.xyz;
        float free_edge = 1.-smoothstep(-.09,.08,roll.z);
        float slack = 1.-smoothstep(.008,.093,abs(roll.x));
        vec3 cupped = (left_hand+right_hand)*.5+vec3(0.,-.015,-.078);
        vec3 offset = roll;
        offset.x *= 1.+.34*(1.-at(5.39,5.85));
        offset.y -= .019*slack+.012*free_edge;
        offset.yz += cloth_lag*free_edge;
        float angle = .86*(1.-at(5.33,5.85));
        offset.yz = mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)))*offset.yz;
        vec3 carried = (frame*vec4(cupped+offset*tuck,1.)).xyz;
        vec3 landing = (inverse(MODEL_MATRIX)*packet*vec4(roll,1.)).xyz;
        VERTEX = mix(carried,landing,park);
        float ridge = abs(roll.y-.024*(layer-3.));
        float edge = smoothstep(.005,.013,ridge)*smoothstep(.052,.092,abs(roll.z));
        shade = .87+.048*(layer-2.)-.15*edge-.13*park*(1.-smoothstep(-.086,.064,roll.z));
    } else if (!fitted) {
        vec3 cut = CUSTOM0.xyz;
        // Both faces of a sewn edge take exactly the same path. The
        // waistband and first row of each leg have zero panel distance.
        float along = clamp(-UV.y-1.,0.,1.);
        float right = CUSTOM0.w;
        float side = right*2.-1.;
        float u = clamp((.955-cut.y)/.194,0.,1.);
        float a = atan(cut.x,-cut.z-.014+.00001);
        float fold = sin(14.*a+u*3.)+.38*cos(7.*a-u);
        float upper = 1.-smoothstep(.0,.42,along);
        float loosen = at(.68,1.28)*upper;
        float fold_in = at(5.20,5.85);
        vec3 pad = mix(left_hand,right_hand,right);
        vec3 hip = mix(left_hip,right_hip,right);
        vec3 leg = mix(left_knee,right_knee,right);
        vec3 ankle = mix(left_ankle,right_ankle,right);
        vec3 foot = mix(left_toe,right_toe,right);
        vec3 local = (inverse(frame)*vec4(VERTEX,1.)).xyz;
        float grip = mix(grip_weight.x,grip_weight.y,right);
        float over_toe = mix(ankle_lift.x,ankle_lift.y,right);
        float slipped = mix(release_cuff.x,release_cuff.y,right);
        float ribs = sin(16.*u+2.*a)+.43*sin(27.*u-3.*a);
        float crumple = sin(3.14159*u);
        float width = clamp(cut.x/.167,-1.,1.);
        float slack = 1.-width*width;
        vec3 mid = mix(left_hand,right_hand,.5+.5*width);
        vec3 radial = vec3(width,0.,clamp((cut.z+.014)/.119,-1.,1.));
        // The thumbs peel the waist over the thighs as she unloads
        // the cushion. Rotate the leg openings around the bent knees.
        vec3 released = local;
        released.x += .019*width*loosen;
        if (design>=6) {
            // With bent knees the elastic travels along the thigh. A
            // vertical translation would slice the fabric through it.
            released += (leg-hip)*.30*loosen;
        } else {
            released.y -= mix(waist_drop.x,waist_drop.y,right)*.56;
            released.z -= .071*loosen;
        }
        // The hem reaches the bend first. Rotate the cross section as
        // a unit so its front stays on the outside of the kneecap.
        float bend = at(1.71-.36*u,2.38-.28*u);
        float arc = 1.570796*bend;
        vec3 thigh = mid+vec3(.008*width,-.032*slack,-.158*u);
        thigh.yz += vec2(.005*fold,.004*ribs)*crumple;
        // Thread a separate cuff along each shin. The elastic follows
        // the fingers. Let the unsupported hem ease down over the heel.
        float reach = .184+.022*over_toe-.034*slipped;
        float height = pad.y-reach*u-.021*slack;
        float shin = clamp((leg.y-height)/max(.09,leg.y-ankle.y),0.,1.);
        vec3 centre = mix(leg,ankle,shin);
        float toe = over_toe*(1.-slipped);
        float compress = smoothstep(.83,1.,shin);
        centre.z -= .025*toe*compress;
        vec3 tube = vec3(centre.x+(cut.x-.086*side)*1.16,height,centre.z);
        tube.xz += radial.xz*(.005*ribs+.003*fold)*crumple;
        vec3 edge = mid+vec3(.0,-.021*slack,0.);
        // The back of the elastic rolls below the heel before the foot
        // comes free. Preserve the two supported points at the thumbs.
        float heel = smoothstep(-.7,.7,radial.z);
        float peel = over_toe*(1.-smoothstep(.36,.96,slipped));
        edge.y -= peel*slack*(.055+.122*heel);
        edge.z = mix(edge.z,centre.z-.017,peel*slack);
        tube = mix(edge,tube,smoothstep(.0,.68,u));
        vec3 around = mix(thigh,tube,bend);
        float depth = .112+.014*(1.-u)+.022*toe*compress;
        around.yz += vec2(-cos(arc),sin(arc))*radial.z*depth;
        // Limit stretching across the instep. A long forward step must
        // not pull the waistband along with the toe of the sock.
        float reach_z = mid.z-(.143+.129*u);
        around.z += peel*.89*max(0.,reach_z-around.z);
        if (design>=6) {
            // Gather fabric down the shin. The ankle remains in the cuff
            // until the heel lifts, then the opening travels over the toe.
            float down = smoothstep(.0,.49,along);
            float roll = smoothstep(.08,.94,over_toe);
            float end_y = ankle.y+.042;
            float y = mix(min(leg.y-.016,pad.y-.122),end_y,along);
            float f = clamp((leg.y-y)/max(.09,leg.y-ankle.y),0.,1.);
            vec3 axis = mix(leg,ankle,f);
            axis.y = y;
            // Sweep the opening from the shin onto the instep, turning
            // the front of the ring up as the leg extends forward.
            vec3 tip = foot+vec3(.008*side,-.012,-.098);
            float instep = smoothstep(.34,1.,along);
            vec3 heel = mix(leg,ankle,min(1.,.79+.52*along));
            vec3 over_foot = mix(heel,tip,instep);
            axis = mix(axis,over_foot,roll);
            float turn = roll*smoothstep(.23,.75,along)*1.38;
            float r = mix(.088,.061,along)+.014*roll;
            float wave = sin(30.*along+1.45*sin(UV.x)+side);
            r += (.003+.002*over_toe)*wave;
            vec3 sleeve = axis+vec3(side*sin(UV.x)*r,vec2(sin(turn),-cos(turn))*cos(UV.x)*(r+.009));
            around = mix(around,sleeve,down);
        }
        vec3 p = mix(released,around,at(1.03,1.67));
        vec3 free = mid+vec3(.006*fold,-.178*u-.027*slack,.112*radial.z+.006*ribs);
        free.y += .006*fold+.012*cos(a+u*4.)*u;
        free.yz += cloth_lag*u;
        if (design>=6) {
            // Slack gathers in folds below each palm as that foot clears.
            // Only the measured, bounded fabric lag is a displacement.
            float wave = sin(26.*along+side+1.2*cos(UV.x));
            // Swing the whole lower leg forward in an arc while the
            // heel comes clear. Rotate the cross section with that arc.
            float forward = clamp(pad.z-foot.z+.092,0.,.32)*over_toe;
            float swing = atan(forward,.221);
            vec3 drop = pad+vec3(-side*.090,-.137-.227*along*cos(swing),-.065-forward*along);
            drop.x += side*sin(UV.x)*(.067+.004*wave);
            drop.yz += vec2(sin(swing),-cos(swing))*cos(UV.x)*(.053+.005*wave);
            drop.yz += vec2(.003*wave,0.)+cloth_lag*along;
            free = mix(free,drop,smoothstep(.0,.30,along));
        }
        // Keep the cleared side in the hand while its neighbour is
        // still around the other leg. No independent fall or floor pose.
        p = mix(p,free,slipped);
        vec3 pin = pad+vec3(.002*width,-.035*u,.028*radial.z);
        float elastic = grip*(1.-smoothstep(.045,.36,u));
        if (design<6) {
            p = mix(p,pin,smoothstep(.12,.158,abs(cut.x))*elastic);
        }
        float support = at(1.06,1.40)*(1.-slipped)*smoothstep(.004,.045,abs(cut.x))*(1.-smoothstep(.12,.40,along));
        if (support>0.) {
            vec3 clear = outside_limb(p,leg,hip,.112);
            clear = mix(outside_limb(clear,leg,ankle,.055),clear,peel*compress);
            p = mix(p,clear,support);
        }
        if (design>=6 && over_toe>0.) {
            // Expand the instep around the moving sock, including the
            // fabric just above the leg join as the foot turns out.
            vec3 toe_tip = foot+vec3(.006*side,-.006,-.050);
            vec3 clear = outside_limb(p,ankle,toe_tip,.055);
            p = mix(p,clear,smoothstep(.08,.51,over_toe)*smoothstep(.12,.56,u));
        }
        if (design>=6) {
            p = mix(p,pin,smoothstep(.095,.132,abs(cut.x))*elastic);
        }
        vec3 cupped = (left_hand+right_hand)*.5+vec3(0.,-.015,-.078);
        cupped += vec3(.093*width,.024*radial.z-.016*slack,.145*(.5-u))*(1.-at(5.65,5.87));
        p = mix(p,cupped,fold_in);

        VERTEX = (frame*vec4(p,1.)).xyz;
        shade = 1.-loosen*(.044-.022*fold+.028*crumple*(1.-ribs));
    }
    draped = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float inside_edge(float sdf, float aa) {
    return 1.-smoothstep(-aa,aa,sdf);
}

#include "res://pants.gdshaderinc"

vec3 print_cotton(vec2 p) {
    vec3 cream = vec3(1.,.982,.944);
    vec3 ink = dye;
    vec2 repeat_uv = p/.052;
    repeat_uv.x += .5*mod(floor(repeat_uv.y),2.);
    vec2 q = fract(repeat_uv)-.5;
    float aa = clamp(length(fwidth(p))/.06,.008,.24);
    float r = length(q);
    float a = atan(q.y,q.x+.000001);
    if (design==1) {
        // Woven strawberry gingham with scattered little sewn hearts.
        vec2 gingham = smoothstep(vec2(-aa),vec2(aa),cos(p*241.66));
        ink = mix(dye,cream,.22*(gingham.x+gingham.y));
        vec2 heart = vec2(abs(q.x),q.y);
        heart.y -= .69*sqrt(heart.x+.002)-.117;
        ink = mix(ink,vec3(.87,.25,.42),inside_edge(length(heart)-.139,aa));
    } else if (design==2) {
        float stripe = smoothstep(-aa,aa,cos((p.y+.009*sin(29.*p.x))*226.));
        ink = mix(dye,cream,.48*stripe);
        ink = mix(ink,cream,inside_edge(r-.075,aa));
    } else if (design==3) {
        ink = mix(ink,cream,inside_edge(r-(.156+.047*cos(5.*a)),aa));
        ink = mix(ink,vec3(1.,.71,.23),inside_edge(r-.062,aa));
    } else if (design==4) {
        vec2 loop = vec2(abs(q.x)-.112,q.y);
        float bow = length(loop*vec2(1.,1.15))-.108-.37*loop.x;
        float tails = max(abs(abs(q.x)+.54*q.y)-.032,abs(q.y+.115)-.088);
        ink = mix(ink,cream,inside_edge(min(bow,tails),aa));
        ink = mix(ink,vec3(.94,.48,.68),inside_edge(r-.057,aa));
    } else if (design==5) {
        float sparkle = .047+.151*pow(abs(cos(2.*a)),8.);
        ink = mix(ink,vec3(1.,.89,.58),inside_edge(r-sparkle,aa));
        ink = mix(ink,cream,inside_edge(length(q-vec2(.275,.23))-.032,aa));
    }
    float edge = max(.0007,fwidth(p.y)*.6);
    float trim = inside_edge(abs(p.y-.781)-.004,edge);
    float thread = inside_edge(abs(p.y-.791)-.00085,edge);
    ink = mix(ink,dye*.84,1.-smoothstep(.776,.785,p.y));
    return mix(ink,cream,.87*trim+.65*thread);
}

void fragment() {
    bool pants = design>=6;
    // The shorts texture cuts out its last two centimetres for a rolled
    // hem. Full-length fabric needs that strip solid all the way to the
    // joined leg edge. Preserve the painted cutout above the waist.
    vec4 pixel = layer>1.5 ? vec4(.994,.983,.966,1.) : (pants && UV2.y<.90 ? vec4(1.) : texture(paint,UV));
    if (pixel.a<.47) discard;
    if (pants) {
        vec3 base = dye*.95+vec3(.027,.022,.028);
        if (design==6) base=mix(base,vec3(.996,.89,.905),.13);
        else if (design==7) base=mix(base,vec3(.91,.975,1.),.15);
        else base=mix(base,vec3(1.,.974,1.),.12);
        vec3 fabric = pants_print(design,base,UV,UV2,fabric_rest,layer>1.5);
        vec3 n = normalize(NORMAL)*(FRONT_FACING ? 1. : -1.);
        vec3 key = normalize(mat3(VIEW_MATRIX)*vec3(-.78,.83,.41));
        float soft = smoothstep(-.64,.91,dot(n,key));
        fabric *= .94+.075*soft;
        fabric = cloth_lustre(fabric,n,VIEW,key,design==7 ? .27 : .37);
        vec3 tint = mix(window_tint,vec3(dot(window_tint,vec3(.27,.58,.15))),.77);
        ALBEDO = (OUTPUT_IS_SRGB ? fabric : pow(max(fabric,vec3(0.)),vec3(2.2)))*shade*tint;
    } else {
    // Neutral cotton, with the original hem, stitching and painted folds.
    vec3 pigment = OUTPUT_IS_SRGB ? pixel.rgb : pow(max(pixel.rgb,vec3(0.)),vec3(.454545));
    float grey = dot(pigment,vec3(.27,.58,.15));
    // Preserve the side gusset and embroidery as tonal cotton across prints.
    grey = max(grey,.76+.15*grey);
    vec3 n = normalize(NORMAL)*(FRONT_FACING ? 1. : -1.);
    if (!fitted) {
        vec3 area = cross(dFdx(draped),dFdy(draped));
        vec3 actual = mat3(VIEW_MATRIX)*(area*inversesqrt(max(1e-16,dot(area,area))));
        n = mix(n,actual*sign(dot(actual,VIEW)),at(.67,1.58));
    }
    vec3 key = normalize(mat3(VIEW_MATRIX)*vec3(-.78,.83,.41));
    float soft = smoothstep(-.64,.91,dot(n,key));
    float value = (.955+.036*soft)*mix(grey,1.,.22+.28*smoothstep(.55,.95,grey));
    vec3 white = vec3(value)*mix(vec3(.984,.985,1.),vec3(1.),soft);
    if (!fitted) {
        white *= mix(1.,.88+.12*soft,at(.71,1.55));
    }
    if (design>0) {
        white *= print_cotton(UV2);
    }
    white = cloth_lustre(white,n,VIEW,key,.43);
    vec3 tint = mix(window_tint,vec3(dot(window_tint,vec3(.27,.58,.15))),.77);
    ALBEDO = (OUTPUT_IS_SRGB ? white : pow(white,vec3(2.2)))*shade*tint;
    }
}
