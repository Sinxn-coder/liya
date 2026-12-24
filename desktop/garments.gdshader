shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://skin_tone.gdshaderinc"
#include "res://fabric_finish.gdshaderinc"

// 0 HangerBeech, 1 HangerChrome, 2 HoodieFleece, 3 HoodieRib, 4 HoodieCord,
// 5 HoodieChrome, 6 TeePrint, 7 TeeJersey, 8 TeeRib, 9 SailorJersey,
// 10 SailorNavy, 11 SailorTape, 12 SailorSatin, 13 SundressFloral,
// 14 SundressSatin, 15 LilacGingham, 16 LilacLace, 17 LilacPearl, 18 LilacSatin,
// 19 WeddingSatin, 20 WeddingLace, 21 WeddingTulle, 22 WeddingPearl,
// 23 SwimMain, 24 SwimTrim, 25 SwimCoral,
// 26 StrawberryPrint, 27 StrawberryLace, 28 StrawberryRed,
// 29 StarryVelvet, 30 StarryGold,
// 31 KnitCable, 32 KnitRib, 33 KnitBelt, 34 KnitBuckle, 35 ArmInsert,
// 36 SwimsuitRib, 37 SwimsuitTrim, 38 SwimsuitLining, 39 SwimsuitGold.
// 40 HoodiePrint, 41 HoodShell, 42 HoodLining, 43 HoodPink, 44 HoodDown.
// 45 RoseJersey, 46 RoseBand, 47 RoseBinding, 48 OriginalKnit.
uniform int finish;
uniform bool worn = false;
uniform vec3 window_tint = vec3(1.);
uniform bool covered_shoulders = false;
uniform vec3 satin_dye = vec3(.702,.604,.961);
uniform int satin_print = 0;
uniform vec2 shorts_edge = vec2(0.);
uniform vec4 top_motion; // local displacement in metres and twist in radians
uniform vec2 top_stride;
uniform sampler2D skirt : filter_linear, repeat_disable;
uniform bool has_skirt = false;
uniform float skirt_length = .94;
uniform bool rail_carry = false;
uniform mat4 rail_bind;
uniform float rail_length;
uniform vec3 rail_span;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 pos;
varying vec3 world_normal;
varying float fold_ao;
#include "res://tee_pull.gdshaderinc"
#include "res://lap_drape.gdshaderinc"

vec3 hold_rail_cut(vec3 vertex) {
    // The hook frame is measured on the Blender mesh. Move the same
    // shoulder seams with the palms, leaving the lower panels free.
    vec3 q = (rail_bind*vec4(vertex,1.)).xyz;
    float v = clamp(-q.y/max(.01,rail_length),0.,1.);
    float across = clamp(q.x/max(.01,rail_span.x),-1.,1.);
    vec3 middle = (tee_palm_1+tee_palm_0)*.5;
    vec3 tension = (tee_palm_1-tee_palm_0)*.5-rail_span;
    float loose = tee_at(1.96,2.86);
    float take_up = tee_at(4.67,5.26);
    vec3 p = middle+q+across*tension*(1.-smoothstep(.0,.66,v));
    float sag = 1.-across*across;
    p.y -= .042*sag*loose*(1.-v);
    p.xz += tee_lag*v*v;
    p.x *= 1.-.115*loose*smoothstep(.03,.96,v);
    p.z += .012*loose*sin(39.*q.x+v*2.)*v;
    // Extra cloth pools in the hands. Let a long hem rise earlier to
    // clear the floor and gather the two ends at slightly different rates.
    p.y += max(0.,.085-p.y)*smoothstep(.52,1.,v);
    float breadth = mix(rail_span.x,.234,smoothstep(.02,.42,v));
    float x = clamp(q.x/breadth,-1.,1.);
    float z = clamp(q.z/.054,-1.,1.);
    float angle = atan(x,-z+.00001);
    vec3 bundle = held_bundle(angle,v);
    return mix(p,bundle,take_up);
}

void vertex() {
    float pressure = 0.;
    if (worn && COLOR.b>0.) {
        vec3 cut = (lap_bind*vec4(VERTEX,1.)).xyz;
        float fall = COLOR.b;
        float twist = top_motion.w*fall;
        vec2 radial = normalize(VERTEX.xz);
        if (has_skirt) {
            vec4 panel = textureLod(skirt,UV2,0.);
            float hem = smoothstep(.72,1.,fall);
            float lace = (finish==16 || finish==20 || finish==24 || finish==27) ? hem : 0.;
            float ruffle = panel.w * (finish==21 ? 1.65 : .38 + lace*.22);
            twist = panel.x;
            VERTEX.xz += radial*(panel.y+ruffle);
            VERTEX.y += panel.z+ruffle*(.48+lace*.14);
            NORMAL.y += dot(NORMAL.xz,radial)*panel.y*1.62/skirt_length;
            NORMAL = normalize(NORMAL);
        } else {
            // Transfer the sweater's momentum to the loose part of a top.
            // Lift the leading side over a raised thigh. Folds open as the
            // hem rises, then relax as gravity pulls it back down.
            float knee = mix(top_stride.x,top_stride.y,smoothstep(-.35,.35,radial.x));
            float gather = knee*smoothstep(-.2,.85,-radial.y);
            float phase = 5.*atan(radial.y,radial.x)+1.6*fall+twist*4.;
            float ripple = sin(phase)*.16+sin(phase*2.+.52)*.07;
            float rise = top_motion.y*(1.+ripple)+.013*gather;
            float flare = max(0.,rise)*(.38+ripple)+.007*gather;
            VERTEX.y += fall*rise;
            VERTEX.xz += fall*(top_motion.xz+radial*flare);
            NORMAL.y += dot(NORMAL.xz,radial)*flare*6.*fall;
            NORMAL = normalize(NORMAL);
        }
        mat2 swing = mat2(vec2(cos(twist),-sin(twist)),vec2(sin(twist),cos(twist)));
        VERTEX.xz = swing*VERTEX.xz;
        NORMAL.xz = swing*NORMAL.xz;
        if (has_skirt && lap_pose!=vec4(0.)) {
            drape_seated(VERTEX,NORMAL,cut,skirt_length);
            pressure = press_cloth(VERTEX,NORMAL,cut.y);
        }
    }
    if (rail_carry) {
        VERTEX = hold_rail_cut(VERTEX);
    } else if (tee_transfer) {
        VERTEX = tee_position(VERTEX,CUSTOM0,UV,MODEL_MATRIX);
    } else if (tee_base) {
        // Preserve the existing straps and their shoulder contacts. Ease
        // the fabric inside the outer top only while the two overlap.
        float inside = tee_at(7.42,7.87)*smoothstep(1.01,1.12,VERTEX.y);
        if (COLOR.g<.5) VERTEX.xz *= 1.-.087*inside;
        // The unzipped front already exposes the neck, but both sleeve
        // caps still cover the outer shoulder. Ease the strap under the
        // cap until the shoulder has actually shrugged free.
        if (tee_zipped && (finish==35 || finish>=45)) {
            float cap = smoothstep(.048,.096,abs(VERTEX.x))*smoothstep(1.215,1.278,VERTEX.y);
            VERTEX.y -= .016*cap*tee_at(7.89,8.28);
        }
        if (finish>=45) VERTEX.xz *= 1.-.035*tee_at(8.32,8.94)*(1.-smoothstep(.93,.99,VERTEX.y));
    }
    pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    if ((has_skirt || tee_transfer || rail_carry) && pos.y<.036) {
        pos = pool_hem(pos,MODEL_MATRIX[3].xz);
        VERTEX = (inverse(MODEL_MATRIX)*vec4(pos,1.)).xyz;
    }
    world_normal = MODEL_NORMAL_MATRIX * NORMAL;
    fold_ao = COLOR.r-.125*pressure;
}

float sq(float x) { return x * x; }
float shadow(float d, float width) { return exp(-max(d, 0.) / width); }

float painted(float dist) {
    float w = max(.00035, .65 * fwidth(dist));
    return 1. - smoothstep(-w, w, dist);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0., 1.);
    return length(pa - ba * h);
}

float sd_triangle(vec2 p, vec2 p0, vec2 p1, vec2 p2) {
    vec2 e0 = p1 - p0, e1 = p2 - p1, e2 = p0 - p2;
    vec2 v0 = p - p0, v1 = p - p1, v2 = p - p2;
    vec2 pq0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0., 1.);
    vec2 pq1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0., 1.);
    vec2 pq2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0., 1.);
    float s = sign(e0.x * e2.y - e0.y * e2.x);
    vec2 d = min(min(vec2(dot(pq0, pq0), s * (v0.x * e0.y - v0.y * e0.x)),
                     vec2(dot(pq1, pq1), s * (v1.x * e1.y - v1.y * e1.x))),
                     vec2(dot(pq2, pq2), s * (v2.x * e2.y - v2.y * e2.x)));
    return -sqrt(d.x) * sign(d.y);
}

// Orthonormal cotangent frame for micro-normal & procedural bump perturbation.
mat3 cotangent_frame(vec3 n, vec3 p, vec2 uv) {
    vec3 dp1 = dFdx(p);
    vec3 dp2 = dFdy(p);
    vec2 duv1 = dFdx(uv);
    vec2 duv2 = dFdy(uv);
    vec3 dp2perp = cross(dp2, n);
    vec3 dp1perp = cross(n, dp1);
    vec3 T = dp2perp * duv1.x + dp1perp * duv2.x;
    vec3 B = dp2perp * duv1.y + dp1perp * duv2.y;
    // Screen derivatives get smaller at close range and high resolution.
    // Keep the fine fabric normals at their authored strength up close.
    float area = max(dot(T, T), dot(B, B));
    float invmax = inversesqrt(finish>=13 && finish<=34 ? max(area,1e-20) : area+1e-8);
    return mat3(T * invmax, B * invmax, n);
}

vec3 perturb_height(vec3 n, vec3 p, float h, float strength) {
    vec3 dp1 = dFdx(p);
    vec3 dp2 = dFdy(p);
    vec3 r1 = cross(dp2, n);
    vec3 r2 = cross(n, dp1);
    float det = dot(dp1, r1);
    if (abs(det) < 1e-9) return n;
    vec3 surf_grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
    return normalize(abs(det) * n - strength * surf_grad);
}

vec3 kitten_print(vec3 ground, vec2 uv) {
    vec2 p = vec2(uv.x, -(uv.y - .265));
    if (abs(p.x) > .11 || abs(p.y) > .11) return ground;
    vec2 s = vec2(abs(p.x), p.y);
    vec3 ginger = vec3(.925, .605, .345);
    vec3 cream = vec3(.996, .945, .865);
    vec3 stripe_col = vec3(.75, .41, .19);
    vec3 blush = vec3(.97, .62, .67);
    vec3 ink = vec3(.24, .16, .13);

    float head = length(vec2(p.x / 1.16, p.y)) - .056;
    float ear = sd_triangle(s, vec2(.022, .034), vec2(.062, .082), vec2(.060, .016)) - .005;
    float inner_ear = sd_triangle(s, vec2(.031, .038), vec2(.055, .069), vec2(.054, .026)) - .002;
    float shape = min(head, ear);

    vec3 col = ground;
    col = mix(col, ginger, painted(shape));
    float muzzle = length(vec2(p.x / 1.25, p.y + .018)) - .028;
    col = mix(col, cream, painted(muzzle) * painted(head));
    float st_c = sd_segment(p, vec2(0., .054), vec2(0., .036)) - .0038;
    float st_s = sd_segment(s, vec2(.014, .052), vec2(.011, .038)) - .003;
    col = mix(col, stripe_col, max(painted(st_c), painted(st_s)) * painted(head));
    col = mix(col, blush, painted(inner_ear));
    float cheek = length(vec2((s.x - .033) / 1.3, s.y + .009)) - .0085;
    col = mix(col, blush, .72 * painted(cheek));
    vec2 ep = s - vec2(.022, .006);
    float eye_arc = abs(length(ep) - .0095) - .0022;
    float eye = painted(eye_arc) * smoothstep(-.001, .003, ep.y);
    col = mix(col, ink, eye);
    float nose = sd_triangle(p, vec2(-.006, -.005), vec2(.006, -.005), vec2(0., -.012)) - .001;
    col = mix(col, vec3(.93, .45, .52), painted(nose));
    vec2 mp = s - vec2(.0075, -.016);
    float mouth_arc = abs(length(mp) - .0075) - .0017;
    float mouth = painted(mouth_arc) * smoothstep(.002, -.002, mp.y);
    col = mix(col, ink, mouth);
    float w1 = sd_segment(s, vec2(.044, -.003), vec2(.072, .004)) - .0014;
    float w2 = sd_segment(s, vec2(.045, -.012), vec2(.073, -.014)) - .0014;
    col = mix(col, ink, max(painted(w1), painted(w2)));
    col = mix(col, ink, .65 * painted(abs(shape) - .0018));
    return col;
}

vec3 ditsy_floral(vec3 ground, vec2 uv) {
    vec2 scale = vec2(.058, .062);
    vec2 cell = floor(uv / scale);
    vec2 local = (fract(uv / scale) - .5) * scale;
    float h = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
    float h2 = fract(sin(dot(cell, vec2(269.5, 183.3))) * 43758.5453);
    vec2 p = local - (vec2(h, h2) - .5) * .018;
    float angle = atan(p.y, p.x) + h * 6.2831;
    float r = length(p);
    float flower = painted(r - (.0088 + .0034 * cos(5. * angle)));
    float center = painted(r - .0032);
    vec2 lp = p - vec2(.009, -.008);
    float leaf = painted(length(vec2(lp.x * 1.4, lp.y * .75)) - .0045);
    vec3 petal_col = mix(vec3(.996, .972, .925), vec3(.995, .825, .865), step(.5, h));
    vec3 col = mix(ground, vec3(.44, .69, .53), leaf * (1. - flower));
    col = mix(col, petal_col, flower);
    col = mix(col, vec3(.98, .79, .32), center);
    return col;
}

vec3 lilac_gingham(vec2 uv) {
    float pitch = .016;
    vec2 p = uv * 3.14159265 / pitch;
    vec2 aa = clamp(fwidth(p) * .55, vec2(.02), vec2(1.));
    vec2 bands = smoothstep(-aa, aa, cos(p));
    float mix_val = (bands.x + bands.y) * .5;
    vec3 deep = vec3(.606, .447, .878);
    vec3 mid = vec3(.794, .672, .961);
    vec3 pale = vec3(.968, .950, .992);
    return mix(deep, mix(mid, pale, smoothstep(.25, .75, mix_val)), smoothstep(.0, .6, mix_val));
}

vec3 bunny_print(vec3 ground, vec2 uv) {
    // Centre the same illustration on the flat and fitted front panels.
    vec2 p = vec2(uv.x, (worn ? .257 : .263)-uv.y);
    if (abs(p.x)>.108 || abs(p.y)>.103) return ground;
    vec3 ink = vec3(.265,.184,.335);
    vec3 cream = vec3(1.,.986,.972);
    vec3 rose = vec3(1.,.575,.707);
    vec3 gold = vec3(1.,.805,.345);
    vec2 s = vec2(abs(p.x),p.y);
    vec2 spark = abs(s-vec2(.082,.022+.01*sign(p.x)));
    float twinkle = sqrt(spark.x)+sqrt(spark.y*.7);
    vec3 col = mix(ground,gold,painted((twinkle-.102)*.14));
    col = mix(col,cream,painted(length(s-vec2(.066,.052))-.0034));
    col = mix(col,cream,painted(length(s-vec2(.087,-.025))-.0045));
    float ear = sd_segment(s,vec2(.022,.031),vec2(.030,.071))-.0145;
    float head = length(vec2(p.x*.82,p.y-.003))-.049;
    float bunny = min(head,ear);
    col = mix(col,ink,painted(bunny-.003));
    col = mix(col,cream,painted(bunny));
    col = mix(col,rose,painted(max(ear+.007,.044-p.y)));
    float blush = length((s-vec2(.039,-.008))*vec2(.78,1.))-.007;
    col = mix(col,rose,painted(blush)*.85);
    float eye = length((s-vec2(.024,.005))*vec2(1.,.89))-.0063;
    col = mix(col,ink,painted(eye));
    col = mix(col,cream,painted(length(s-vec2(.022,.008))-.002));
    float smile = abs(length(s-vec2(.006,-.005))-.006)-.0018;
    col = mix(col,ink,painted(max(smile,p.y+.005)));
    col = mix(col,rose,painted(length(p-vec2(0.,-.004))-.003));
    // The bunny hugs a five-pointed, soft-cornered star.
    vec2 q = p+vec2(0.,.052);
    float a = mod(atan(q.x,q.y)+.628319,1.256637)-.628319;
    float star = dot(length(q)*vec2(sin(abs(a)),cos(a)),vec2(.846,.533))-.0175;
    col = mix(col,ink,painted(star-.007));
    col = mix(col,gold,painted(star-.004));
    col = mix(col,vec3(1.,.94,.69),painted(star+.002)*.65);
    float paw = sd_segment(s,vec2(.031,-.033),vec2(.036,-.034))-.011;
    col = mix(col,ink,painted(paw-.0026));
    col = mix(col,cream,painted(paw));
    return col;
}

#include "res://bridal_fabric.gdshaderinc"

vec3 strawberry_print(vec3 ground, vec2 uv) {
    vec2 scale = vec2(.064, .068);
    vec2 cell = floor(uv / scale);
    vec2 local = (fract(uv / scale) - .5) * scale;
    float h = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
    float h2 = fract(sin(dot(cell, vec2(269.5, 183.3))) * 43758.5453);
    vec2 p = local - (vec2(h, h2) - .5) * .018;
    if (h > .36) {
        vec2 bp = vec2(p.x / (1. + .22 * clamp(-p.y / .012, -1., 1.)), p.y);
        float berry = painted(length(bp * vec2(1.18, .92)) - .0095);
        vec2 cp = p - vec2(0., -.0085);
        float ca = atan(cp.y, cp.x);
        float cap = painted(length(cp) - (.0048 + .0024 * cos(5. * ca)));
        vec2 sp = (fract((p + .002) / .0042) - .5) * .0042;
        float seed = painted(length(sp) - .00075) * berry;
        vec3 col = mix(ground, vec3(.89, .19, .32), berry);
        col = mix(col, vec3(.99, .88, .55), seed * .85);
        col = mix(col, vec3(.31, .65, .38), cap);
        return col;
    } else {
        float r = length(p);
        float a = atan(p.y, p.x);
        float blossom = painted(r - (.0065 + .0024 * cos(5. * a)));
        float center = painted(r - .0024);
        vec3 col = mix(ground, vec3(1., .985, .965), blossom);
        return mix(col, vec3(.98, .81, .35), center);
    }
}

vec3 starry_print(vec3 ground, vec2 uv, out float gold_mask) {
    vec2 scale = vec2(.072, .076);
    vec2 cell = floor(uv / scale);
    vec2 local = (fract(uv / scale) - .5) * scale;
    float h = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
    float h2 = fract(sin(dot(cell, vec2(269.5, 183.3))) * 43758.5453);
    vec2 p = local - (vec2(h, h2) - .5) * .026;
    vec3 gold = vec3(.98, .84, .44);
    gold_mask = 0.;
    if (h > .72) {
        float outer = length(p) - .0085;
        float cut = length(p - vec2(.0042, -.0022)) - .0074;
        gold_mask = painted(max(outer, -cut));
        return mix(ground, gold, gold_mask);
    } else if (h > .22) {
        vec2 q = abs(p);
        gold_mask = painted(pow(q.x / .0085, .55) + pow(q.y / .0085, .55) - 1.) * .95;
        return mix(ground, gold, gold_mask);
    } else {
        gold_mask = painted(length(p) - .0024) * .85;
        return mix(ground, vec3(.99, .92, .68), gold_mask);
    }
}

float cable_knit_height(vec2 uv) {
    float col_x = fract(uv.x / .034);
    float wave = sin(uv.y * 210. + (col_x > .5 ? 1.57 : 0.));
    float braid = .5 + .5 * cos((col_x - .5 + .14 * wave) * 25.13);
    float stitch = .5 + .5 * sin(uv.y * 420. + abs(col_x - .5) * 40.);
    return .65 * braid + .35 * stitch;
}

// Keep the print attached to each panel and filter distant repeats in the mirror.
vec3 satin_pattern(vec2 coord) {
    vec2 cell = coord / .036;
    float visible = 1.-smoothstep(.075,.28,length(fwidth(cell)));
    float alternate = mod(floor(cell.y),2.);
    cell.x += .5*alternate;
    vec2 d = fract(cell)-.5;
    float a = atan(d.y,d.x+.000001)+.28*alternate;
    float r = length(d);
    float ink;
    float gold = 0.;
    if (satin_print<=1) {
        float lobes = satin_print==0 ? 7. : 5.;
        ink = painted(r-.123-.033*cos(a*lobes));
        gold = painted(r-.044);
    } else if (satin_print==2) {
        vec2 heart = vec2(abs(d.x),d.y);
        ink = painted(sd_segment(heart,vec2(.073,-.054),vec2(.0,.063))-.079);
    } else if (satin_print==3) {
        vec2 leaf = vec2(abs(d.x)-.071,d.y-.032);
        ink = painted(length(vec2(leaf.x+leaf.y,1.9*(leaf.x-leaf.y)))-.115);
        ink = max(ink,painted(length(d*vec2(1.65,1.)+vec2(0.,.086))-.074));
    } else if (satin_print==4) {
        ink = painted(abs(r-.135)-.018);
        ink = max(ink,painted(length(d+vec2(.056,.055))-.029));
    } else if (satin_print==5) {
        ink = painted(r-.117-.044*cos(a*5.));
    } else {
        ink = painted(max(r-.15,.136-length(d-vec2(.076,-.047))));
        gold = painted(length(d-vec2(.135,-.001))-.035);
    }
    float dots = painted(length(abs(d)-vec2(.26,.24))-.021);
    vec3 dye = mix(satin_dye,vec3(1.,.974,.986),max(ink,.80*dots)*visible);
    return mix(dye,vec3(1.,.816,.437),gold*visible);
}

float ggx_spec(vec3 n, vec3 v, vec3 l, float rough) {
    vec3 h = normalize(v + l);
    float ndh = max(0., dot(n, h));
    float a2 = sq(sq(max(rough, .08)));
    float denom = sq(sq(ndh) * (a2 - 1.) + 1.);
    return a2 / max(3.14159 * denom, .001);
}

void fragment() {
    vec3 p = pos;
    // ArmInsert contains independent arm, shoulder and waist panels.
    // UV.y is distance along the arm (green) or 1.398 - bind height.
    // Keep the forearms and waist intact as the arms bend and turn.
    if (covered_shoulders && finish==35) {
        if (COLOR.g>.5 ? UV.y<.19 : UV.y<.25) discard;
    }
    if (tee_base && tee_zipped && finish==35 && COLOR.g>.5 && UV.y<.19 && tee_time>=8.20) discard;
    // Apply the moving cover to the cabinet set only, in bind space.
    // A crouch, reflection or camera change cannot move the boundary.
    if (shorts_edge.x>0. && UV2.y>0.) {
        float edge = mix(shorts_edge.x,shorts_edge.y,smoothstep(-.028,.028,UV2.x));
        if (finish>=45 && finish<=47 && UV2.y<=edge) discard;
    }
    // The temporary set is only present during a grounded change. Its
    // two pieces sit on opposite sides of the waist at 1.12 m. Suppress
    // covered satin (including binding and elastic) independently, keeping
    // shoulder, waist and arm inserts intact. The reverse take uses the
    // same markers when lifting off the previous garment.
    if (tee_base && finish>=45 && finish<=47) {
        bool briefs = UV2.y<1.;
        if (briefs && (tee_shorts || tee_time>=(tee_onepiece ? 8.30 : 9.36))) discard;
        if (!briefs && tee_time>=(tee_zipped ? 9.69 : (tee_onepiece ? 9.24 : 8.19))) discard;
    }
    vec3 geom_n = normalize(world_normal) * (FRONT_FACING ? 1. : -1.);
    if (tee_transfer || rail_carry) {
        vec3 area = cross(dFdx(p),dFdy(p));
        vec3 face_n = area*inversesqrt(max(dot(area,area),1e-18));
        if (dot(face_n,CAMERA_POSITION_WORLD-p)<0.) face_n *= -1.;
        geom_n = normalize(mix(face_n,geom_n,tee_at(8.35,9.44)));
    }
    vec3 view = normalize(CAMERA_POSITION_WORLD - p);

    // Sample real CC0 micro-weave / wood normal map and diffuse grain.
    bool bridal = finish>=19 && finish<=21;
    float uv_scale = (finish == 0) ? 1.4 : (finish == 31 || finish == 32) ? 5.2 : 4.2;
    vec2 fabric_uv = UV * uv_scale;
    // The fitted pattern maps .90 UV units around the whole skirt.
    // Increase repeat counts in the flared panels without skewing seams.
    if (bridal && worn) {
        if (finish==21) fabric_uv.x *= 1.55;
        if (finish==20 && UV.y>1.) fabric_uv.x *= 2.8;
        if (finish==19) fabric_uv.x *= 2.05;
    }
    vec3 tex = texture(pigment, fabric_uv).rgb;
    if (!OUTPUT_IS_SRGB) tex = pow(tex, vec3(.454545));
    float nap = dot(tex, vec3(.27, .58, .15)) - .48;
    // Keep the original dye. The difference between two scales of the
    // linen map contributes yarn texture without its blue pigment.
    float yarn = 0.;
    if (bridal || finish==13) {
        vec3 thread = texture(pigment,fabric_uv*vec2(.19,.14)).rgb;
        if (!OUTPUT_IS_SRGB) thread = pow(thread, vec3(.454545));
        yarn = dot(thread-tex,vec3(.27,.58,.15));
    }

    vec3 n_map = texture(normal_tex, fabric_uv).xyz * 2. - 1.;
    float normal_strength = (finish == 1 || finish == 5 || finish == 17 || finish == 22 || finish == 34 || finish == 35 || finish == 39) ? .0 :
                            (finish == 12 || finish == 14 || finish == 18 || finish == 19 || finish == 25 || finish == 30) ? .16 :
                            (finish == 23 || finish == 36 || finish == 37 || finish>=45) ? .08 : (finish == 0) ? .32 : .40;
    mat3 tbn = cotangent_frame(geom_n, p, fabric_uv);
    vec3 n = normalize(mix(geom_n, tbn * n_map, normal_strength));

    // Procedural tactile height-to-normal bump mapping (gentle, realistic micro-relief).
    float proc_h = 0.;
    float bump_k = 0.;
    if (finish == 3 || finish == 8 || finish == 32) {
        proc_h = .5 + .5 * cos(UV.x * 520.);
        bump_k = .0008;
    } else if (finish == 36 || finish == 46) {
        // Fade the fine ribs before individual yarns become subpixel.
        float phase = UV.x * 1650.;
        float detail = 1. - smoothstep(1.15, 3.14, fwidth(phase));
        proc_h = .5 + .5 * cos(phase) * detail;
        bump_k = .00016;
    } else if (finish == 4) {
        proc_h = .5 + .5 * cos(UV.y * 650. + UV.x * 180.);
        bump_k = .0007;
    } else if (finish == 10) {
        proc_h = .5 + .5 * sin((UV.x + UV.y) * 620.);
        bump_k = .0005;
    } else if (finish == 16 || finish == 27) {
        proc_h = 1. - painted(length((fract(UV / .012) - .5) * .012) - .0022);
        bump_k = .0006;
    } else if (finish == 19 && worn) {
        proc_h = satin_gathers(UV);
        bump_k = .00095;
    } else if (finish == 20) {
        vec2 lace_uv = UV;
        if (worn && UV.y>1.) lace_uv.x *= 2.8;
        proc_h = bridal_lace_mask(lace_uv);
        bump_k = .00095;
    } else if (finish == 21) {
        proc_h = tulle_net(fabric_uv/uv_scale);
        bump_k = .00032;
    } else if (finish == 31) {
        proc_h = cable_knit_height(UV);
        bump_k = .0013;
    }
    if (bump_k > 0.) {
        n = normalize(mix(n, perturb_height(n, p, proc_h, bump_k), .45));
    }

    // Material parameters: base albedo, roughness, metallic, plush Charlie sheen, silk spec strength.
    vec3 albedo = vec3(.92);
    float rough = .72;
    float sheen_k = .22;
    vec3 sheen_col = vec3(1., .97, .98);
    float spec_k = .08;
    float sss_k = .12;
    bool is_metal = false;
    vec3 metal_tint = vec3(.88);

    if (finish == 0) {
        albedo = vec3(.845, .685, .510) + vec3(.42, .37, .29) * nap;
        rough = .42; spec_k = .22; sheen_k = .04; sss_k = .0;
    } else if (finish == 1 || finish == 5) {
        is_metal = true; metal_tint = finish==5 ? vec3(.99,.78,.51) : vec3(.87,.89,.92); rough = .16;
    } else if (finish==48) {
        albedo = vec3(.984,.529,.678);
        rough = .76; spec_k = .095; sheen_k = .14;
    } else if (finish>=45 && finish<=47) {
        vec3 ribbon = satin_dye*vec3(.79,.75,.85);
        if (finish==45) {
            albedo = satin_pattern(UV);
            if (worn) {
                // Follow the two side seams into the solid elastic bands.
                float y = 1.398-UV.y;
                float side_seam = abs(abs(UV.x)-.225);
                float elastic = (1.-smoothstep(.039,.060,side_seam))*step(y,.909);
                albedo = mix(albedo,ribbon,elastic);
                float seam = painted(abs(side_seam-.012)-.00085);
                albedo *= 1.-.14*seam*smoothstep(1.11,1.13,y);
            }
        } else if (finish==46) {
            albedo = ribbon*(.96+.08*proc_h);
        } else {
            albedo = mix(vec3(1.,.976,.95),satin_dye,.12);
        }
        albedo *= 1.+.08*nap;
        rough = .48; sheen_k = .33; spec_k = .098; sss_k = .06;
        sheen_col = mix(vec3(1.),satin_dye,.35);
    } else if (finish==2 || (finish>=40 && finish<=44)) {
        albedo = vec3(.582,.657,.994);
        if (finish==40) albedo = bunny_print(albedo,UV);
        if (finish==41 && !FRONT_FACING) albedo = vec3(.787,.727,.812);
        if (finish==42) albedo = vec3(.995,.962,.927);
        if (finish==43) albedo = vec3(1.,.669,.785);
        albedo *= 1. + .16*nap;
        rough = .88; sheen_k = .38; sheen_col = vec3(.84,.89,1.); spec_k = .03; sss_k = .12;
    } else if (finish == 3) {
        albedo = vec3(.454,.516,.863) * (.93 + .13 * proc_h + .11 * nap);
        rough = .86; sheen_k = .36; sheen_col = vec3(.82,.86,1.); spec_k = .03; sss_k = .15;
    } else if (finish == 4) {
        albedo = vec3(.985, .955, .925) * (.94 + .08 * proc_h);
        rough = .80; sheen_k = .24; spec_k = .05;
    } else if (finish == 6) {
        albedo = kitten_print(vec3(.978, .946, .888) * (1. + .14 * nap), UV);
        rough = .78; sheen_k = .22; spec_k = .05; sss_k = .16;
    } else if (finish == 7) {
        albedo = vec3(.978, .946, .888) * (1. + .14 * nap);
        rough = .78; sheen_k = .22; spec_k = .05; sss_k = .16;
    } else if (finish == 8) {
        albedo = vec3(.945, .902, .832) * (.93 + .10 * proc_h + .10 * nap);
        rough = .82; sheen_k = .24; spec_k = .04;
    } else if (finish == 9) {
        albedo = vec3(.985, .978, .966) * (1. + .10 * nap);
        rough = .72; sheen_k = .20; spec_k = .07; sss_k = .18;
    } else if (finish == 10) {
        albedo = vec3(.148, .215, .436) * (.92 + .12 * proc_h + .14 * nap);
        rough = .68; sheen_k = .22; sheen_col = vec3(.42, .52, .78); spec_k = .10; sss_k = .04;
    } else if (finish == 11) {
        albedo = vec3(.992, .986, .978) * (1. + .06 * nap);
        rough = .62; sheen_k = .16; spec_k = .12;
    } else if (finish == 12) {
        albedo = vec3(.82, .165, .265) * (1. + .06 * nap);
        rough = .26; sheen_k = .28; sheen_col = vec3(1., .48, .55); spec_k = .42; sss_k = .10;
    } else if (finish == 13) {
        albedo = ditsy_floral(vec3(.510, .884, .757), UV) * (1. + .12 * nap + .54*yarn);
        rough = .74; sheen_k = .22; spec_k = .07; sss_k = .18;
    } else if (finish == 14) {
        albedo = vec3(.988, .960, .898) * (1. + .05 * nap);
        rough = .26; sheen_k = .24; sheen_col = vec3(1., .98, .92); spec_k = .36; sss_k = .14;
    } else if (finish == 15) {
        albedo = lilac_gingham(UV) * (1. + .12 * nap);
        rough = .74; sheen_k = .24; sheen_col = vec3(.95, .90, 1.); spec_k = .06; sss_k = .16;
    } else if (finish == 16 || finish == 27) {
        albedo = vec3(.990, .976, .950) * (.86 + .16 * proc_h + .08 * nap);
        rough = .72; sheen_k = .26; spec_k = .08; sss_k = .22;
    } else if (finish == 17 || finish == 22) {
        albedo = vec3(.992, .962, .942);
        rough = .16; sheen_k = .18; sheen_col = vec3(1., .94, .98); spec_k = .65; sss_k = .12;
    } else if (finish == 18) {
        albedo = vec3(.695, .545, .875) * (1. + .06 * nap);
        rough = .28; sheen_k = .28; sheen_col = vec3(.92, .84, 1.); spec_k = .38; sss_k = .12;
    } else if (finish == 19) {
        // Couture bridal duchesse satin: warm luminous silk with rich specular sheen.
        albedo = vec3(.985, .965, .928) * (1. + .04 * nap);
        rough = .25; sheen_k = .26; sheen_col = vec3(1., .98, .95); spec_k = .42; sss_k = .20;
    } else if (finish == 20) {
        // Chantilly floral bridal lace: embossed filigree over warm champagne ivory.
        albedo = mix(vec3(.962, .936, .898), vec3(1., .992, .978), proc_h) * (1. + .07 * nap);
        rough = .56; sheen_k = .32; sheen_col = vec3(1., .985, .965); spec_k = .18; sss_k = .26;
    } else if (finish == 21) {
        // Airy pleated bridal tulle with pearlescent translucent rim glow.
        albedo = vec3(.982, .964, .938) * (.96 + .08 * proc_h);
        rough = .48; sheen_k = .46; sheen_col = vec3(1., .99, .975); spec_k = .22; sss_k = .32;
    } else if (finish == 23) {
        float stripe = smoothstep(.65, .88, .5 + .5 * cos(UV.y * 340.));
        albedo = mix(vec3(.381, .757, .971), vec3(.756, .919, .996), stripe * .51);
        rough = .52; sheen_k = .22; sheen_col = vec3(.84, .95, 1.); spec_k = .11; sss_k = .12;
    } else if (finish == 24) {
        albedo = vec3(.994, .990, .985) * (1. + .04 * nap);
        rough = .42; sheen_k = .18; spec_k = .20;
    } else if (finish == 25) {
        albedo = vec3(.975, .495, .580);
        rough = .28; sheen_k = .26; sheen_col = vec3(1., .76, .80); spec_k = .36;
    } else if (finish == 26) {
        albedo = strawberry_print(vec3(.995, .711, .808), UV) * (1. + .12 * nap);
        rough = .74; sheen_k = .24; spec_k = .07; sss_k = .16;
    } else if (finish == 28) {
        albedo = vec3(.80, .185, .305) * (1. + .14 * nap);
        rough = .76; sheen_k = .48; sheen_col = vec3(1., .46, .58); spec_k = .08; sss_k = .08;
    } else if (finish == 29) {
        float gmask = 0.;
        vec3 base = vec3(.139, .182, .427) * (1. + .18 * nap);
        albedo = starry_print(base, UV, gmask);
        rough = mix(.82, .22, gmask);
        sheen_k = mix(.54, .18, gmask);
        sheen_col = mix(vec3(.42, .48, .88), vec3(1., .90, .58), gmask);
        spec_k = mix(.06, .58, gmask);
        sss_k = .03;
    } else if (finish == 30) {
        albedo = vec3(.935, .785, .455);
        rough = .22; sheen_k = .24; sheen_col = vec3(1., .92, .68); spec_k = .55;
    } else if (finish == 31) {
        albedo = vec3(.958, .789, .576) * (.84 + .22 * proc_h + .14 * nap);
        rough = .90; sheen_k = .44; sheen_col = vec3(1., .93, .82); spec_k = .03; sss_k = .14;
    } else if (finish == 32) {
        albedo = vec3(.904, .734, .534) * (.88 + .16 * proc_h + .12 * nap);
        rough = .88; sheen_k = .40; sheen_col = vec3(1., .92, .80); spec_k = .03; sss_k = .12;
    } else if (finish == 33) {
        albedo = vec3(.545, .320, .185) * (1. + .12 * nap);
        rough = .34; sheen_k = .08; spec_k = .32; sss_k = .0;
    } else if (finish == 34) {
        is_metal = true; metal_tint = vec3(.95, .72, .42); rough = .22;
    } else if (finish == 36) {
        albedo = vec3(.946, .308, .427) * (.956 + .078 * proc_h + .085 * nap);
        if (worn) {
            // Curved side inserts with flatlock seams, in cloth coordinates.
            float y = 1.398 - UV.y;
            float u = abs(UV.x);
            float seam = abs(u-.225) - .036 - .018*smoothstep(.96,1.21,y);
            float insert = 1.-smoothstep(-.002,.002,seam);
            float topstitch = painted(abs(abs(seam)-.002)-.00064);
            float seam_end = smoothstep(.822,.881,y);
            albedo *= mix(vec3(1.),vec3(.89,.79,.87),insert*seam_end);
            albedo += vec3(.085,.088,.082)*topstitch*seam_end;
        }
        rough = .55; sheen_k = .21; sheen_col = vec3(1., .74, .80); spec_k = .09; sss_k = .14;
    } else if (finish == 37) {
        // Elasticized swim binding & thin adjustable straps with soft satin-spandex sheen.
        albedo = vec3(.975, .608, .629) * (1. + .045 * nap);
        rough = .46; sheen_k = .22; sheen_col = vec3(1., .78, .84); spec_k = .14; sss_k = .10;
    } else if (finish == 38) {
        // Soft matte blush-cream breathable inner swimwear lining.
        albedo = vec3(.955, .865, .818) * (1. + .08 * nap);
        rough = .82; sheen_k = .14; spec_k = .04; sss_k = .10;
    } else if (finish == 39) {
        // Polished 18k gold swimsuit O-rings & cord tips.
        is_metal = true; metal_tint = vec3(.98, .79, .45); rough = .14;
    }

    // Room geometry factors for realistic wardrobe recess shading.
    float side = abs(p.z + .86);
    float depth = 1.74 - side;
    float end_dist = .485 - abs(mod(p.x - 3.545, .97) - .485);
    // The sofa is at the same Z as the cupboard backs in the adjoining
    // room. Only apply cabinet lights and shadows within the actual bays.
    float cabinet = smoothstep(2.68,3.10,p.x);
    float recess = cabinet*(1. - smoothstep(.39, .592, depth));

    // 1. Overhead wardrobe LED strip directly above the hanger rail (sculpts every pleat & braid!).
    float rail_z = (p.z < -.86) ? (-2.26) : (.54);
    vec3 strip_pos = vec3(p.x, 2.005, rail_z + (p.z < -.86 ? .16 : -.16));
    vec3 l_strip = normalize(strip_pos - p);
    float strip_falloff = smoothstep(0., .04, 2.011 - p.y) * exp(-max(0., 2.011 - p.y) * 1.45);
    float strip_mask = (.70 + .30 * smoothstep(.02, .22, end_dist)) * (.25*cabinet + .75 * recess);
    vec3 strip_col = vec3(.95, .78, .52) * .72 * strip_falloff * strip_mask;

    // 2. Main ceiling key light in the dressing room.
    // Move from cabinet light to the mirror light with the garment.
    float outside = rail_carry ? tee_at(1.96,2.91) : (worn ? 1. : 0.);
    vec3 l_key = normalize(mix(vec3(4.03,2.71,-.86),vec3(2.45,2.57,-.1),outside)-p);
    vec3 key_col = vec3(1., .96, .93) * .68;

    // 3. Mirror sconces & arch halo fill.
    vec3 l_mirror = normalize(vec3(5.385, 1.58, -.96) - p);
    vec2 lamp = vec2(abs(p.z + .96) - .81, abs(p.y - 1.58) - .263);
    float bulbs = exp(-9. * (dot(lamp, lamp) + sq(p.x - 5.385)));
    float arch = length(vec2(p.z + .96, max(0., p.y - 1.705))) - .548;
    float halo = shadow(abs(arch), .083) * shadow(5.49 - p.x, .11);
    vec3 mirror_col = vec3(.98, .76, .54) * (.20 + .42 * (bulbs + halo));

    // Ambient hemisphere bounce (warm ceiling cream vs oak/floor warm bounce).
    vec3 hemi = mix(vec3(.64, .54, .53), vec3(.84, .79, .78), .5 + .5 * n.y);

    // Fold ambient occlusion (rich warm shadow valleys + back-wall contact shadow + hollow interior).
    float ao = mix(.42, 1., clamp(fold_ao, 0., 1.));
    if (has_skirt) ao *= 1.-.24*(1.-smoothstep(.002,.046,p.y));
    ao *= 1. - recess * (.08 + .20 * shadow(depth - .06, .10));
    if (!FRONT_FACING && !worn) ao *= mix(.54,1.,outside);

    float ndv = clamp(dot(n, view), 0., 1.);
    float fresnel = pow(1. - ndv, 3.0);
    float charlie = pow(1. - ndv, 2.2);

    vec3 result;
    if (is_metal) {
        vec3 r = reflect(-view, n);
        float glow = exp(-sq((r.y - .42) / .20)) + .55 * exp(-sq((r.y + .30) / .08));
        float env = .52 + .26 * r.y + .54 * glow + .36 * fresnel;
        float spec = ggx_spec(n, view, l_key, rough) * .45 + ggx_spec(n, view, l_strip, rough) * .55;
        result = metal_tint * (env + spec) * max(ao, .42) + vec3(.04);
    } else {
        // Diffuse + gentle cloth wrap subsurface scatter + colored multi-scatter in shadow folds.
        float d_key = max(0., (dot(n, l_key) + sss_k) / (1. + sss_k));
        float d_strip = max(0., (dot(n, l_strip) + sss_k) / (1. + sss_k));
        float d_mir = max(0., (dot(n, l_mirror) + .2) / 1.2);

        vec3 shadow_tint = mix(pow(max(albedo, vec3(.01)), vec3(1.20)), albedo, clamp(ao, 0., 1.));
        vec3 diffuse = shadow_tint * (hemi * .66 + key_col * d_key + strip_col * d_strip + mirror_col * d_mir);

        // Specular (silk/satin/swimwear-spandex/leather/pearls) + grazing Charlie fiber sheen.
        float s_key = ggx_spec(n, view, l_key, rough) * max(0., dot(n, l_key));
        float s_strip = ggx_spec(n, view, l_strip, rough) * max(0., dot(n, l_strip));
        vec3 spec = spec_k * (key_col * s_key + strip_col * s_strip) * mix(vec3(1.), albedo, .30);
        vec3 sheen = sheen_col * sheen_k * charlie * (.35 + .45 * d_key + .40 * d_strip);
        if (finish>=45 && finish<=47) {
            // Broad satin reflection stretched along the warp of the fabric.
            vec3 half_dir = normalize(view+l_key);
            float warp = dot(half_dir,tbn[0]);
            float silk = exp(-12.*warp*warp)*pow(max(0.,dot(n,half_dir)),6.);
            sheen += sheen_col*silk*(.11+.10*d_key);
        }

        result = (diffuse + spec + sheen) * max(ao, .28);
    }

    // Soft shoulder rolloff so bright ivory satin & lace never blow out to flat white.
    if (!is_metal) {
        result = mix(result,albedo*vec3(1.,.983,.982)*ao,.49*outside);
    }
    result = result / (vec3(1.) + result * .18) * 1.16;
    // Neutral bounce on white fabric retains lace relief and the colored
    // print. Keep the darker satin, ribbons, kitten and metal untouched.
    bool white = finish==4 || finish==9 || finish==11 || finish==14 ||
                 finish==16 || finish==17 || (finish>=19 && finish<=22) ||
                 finish==24 || finish==27;
    bool jersey = finish>=6 && finish<=8;
    if (white || jersey) {
        float diffuse = clamp(dot(n,l_key)*.5+.5,0.,1.);
        float relief = clamp(dot(albedo,vec3(.3,.57,.13))-.96,-.14,.055);
        float tone = .882+.082*diffuse+.032*fresnel+.68*relief;
        tone -= .45*(1.-ao);
        vec3 pearl = vec3(1.,.997,1.)*tone;
        if (bridal) pearl = ivory_finish(pearl,n,view,l_key,tbn[0],proc_h,nap,yarn,ao,UV);
        pearl += min(vec3(.042),max(vec3(.0),result-.91)*.25);
        float coverage = jersey ? smoothstep(.71,.84,min(albedo.r,min(albedo.g,albedo.b))) : 1.;
        if (jersey) pearl *= vec3(1.,.984,.96);
        result = mix(result,pearl,mix(.84,.925,outside)*coverage);
    }
    // Preserve printed ink, ivory embroidery and hardware. Use the broad
    // cloth normal for the highlight so fine woven threads stay legible.
    if (finish>=2 && !is_metal && finish!=35 && (finish<45 || finish==48)) {
        float polish = clamp((.94-rough)*1.17,.21,.92);
        vec3 fibre = normalize(mix(geom_n,n,.35));
        float luminance = dot(result,vec3(.27,.58,.15));
        float paper = smoothstep(.79,.94,min(albedo.r,min(albedo.g,albedo.b)));
        result = mix(vec3(luminance),result,1.+.065*(1.-paper));
        result *= 1.-.035*paper;
        vec3 lustre = cloth_lustre(result,fibre,view,l_key,polish);
        result = mix(result,lustre,clamp(ao,0.,1.));
    }
    result = clamp(result, vec3(.012), vec3(1.));
    if (finish==35) {
        vec3 skin_light = normalize(mat3(VIEW_MATRIX)*vec3(-.86,1.,.42));
        vec3 tone = liya_skin_finish(liya_skin_base(),NORMAL,VIEW,skin_light,1.);
        // Only the recessed vertices of the shoulder and waist carry tint.
        vec3 blush = UV.y>.27 ? vec3(.833,.515,.446) : vec3(1.,.685,.752);
        if (!OUTPUT_IS_SRGB) blush = pow((blush + .055) / 1.055,vec3(2.4));
        float tint = .39*clamp((1.-fold_ao)/.12,0.,1.);
        ALBEDO = mix(tone,blush,tint);
    } else {
        ALBEDO = OUTPUT_IS_SRGB ? result : pow(result, vec3(2.2));
    }
    // Let the mirror lighting fade as the wearer crosses the doorway.
    // Adapt ivory whites under a lit ceiling, retaining true low light.
    vec3 tint = mix(window_tint,vec3(1.),smoothstep(1.88,2.94,p.x));
    float light = dot(tint,vec3(.27,.58,.15));
    if (bridal || finish==22) {
        tint = mix(tint,vec3(1.),.78*smoothstep(.38,.85,light));
    } else if (has_skirt) {
        tint = mix(tint,vec3(light),.65*smoothstep(.38,.85,light));
    }
    ALBEDO *= tint;
}
