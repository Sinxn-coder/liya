shader_type spatial;
render_mode unshaded, cull_disabled;

// 0 RoseGold, 1 Lacquer, 2 PowderPan, 3 LipBullet, 4 Bristle,
// 5 CrystalGlass, 6 VanityMirror, 7 QuiltedLeather, 8 Marble, 9 SpongeVelvet
uniform int finish = 0;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 pos;
varying vec3 normal_world;
varying vec3 tangent_world;
varying vec3 binormal_world;
varying vec4 vcol;

void vertex() {
    pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    tangent_world = normalize(mat3(MODEL_MATRIX) * TANGENT);
    binormal_world = normalize(mat3(MODEL_MATRIX) * BINORMAL);
    vcol = COLOR;
}

float sq(float x) { return x * x; }

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3. - 2. * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1., 0.));
    float c = hash21(i + vec2(0., 1.));
    float d = hash21(i + vec2(1., 1.));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float s = 0.;
    float amp = .5;
    for (int i = 0; i < 4; i++) {
        s += amp * vnoise(p);
        p = p * 2.07 + vec2(13.1, 7.7);
        amp *= .5;
    }
    return s;
}

void fragment() {
    vec3 p = pos;
    vec3 n = normalize(normal_world);
    vec3 v = normalize(CAMERA_POSITION_WORLD - p);
    if (dot(n, v) < 0.) n = -n;

    // Decode linear vertex colour to display sRGB working space.
    vec3 base = pow(clamp(vcol.rgb, vec3(.0005), vec3(1.)), vec3(.454545));
    float mode = clamp(vcol.a, 0., 1.);

    // Boutique dressing-room lighting: overhead chandelier + recessed warm LED shelf strip + mirror sconces.
    float aisle_dir = p.z > -.86 ? -1. : 1.;
    vec3 l_shelf = normalize(vec3(-.12, .78, aisle_dir * .62));
    vec3 l_room = normalize(vec3(4.03, 2.71, -.86) - p);
    vec3 l_sconce = normalize(vec3(5.38, 1.62, -.96) - p);

    float ndl = max(0., dot(n, l_shelf));
    float ndr = max(0., dot(n, l_room));
    float nds = max(0., dot(n, l_sconce));
    vec3 h_shelf = normalize(l_shelf + v);
    vec3 h_room = normalize(l_room + v);
    float fresnel = pow(1. - clamp(dot(n, v), 0., 1.), 3.);

    // Soft shelf contact grounding near each wardrobe shelf deck (0.4365, 0.7515, 1.0665, 1.3815, 1.6965, 2.0275).
    float deck = min(
        min(abs(p.y - .4365), min(abs(p.y - .7515), abs(p.y - 1.0665))),
        min(abs(p.y - 1.3815), min(abs(p.y - 1.6965), abs(p.y - 2.0275)))
    );
    float contact_ao = 1. - .22 * exp(-deck / .007) * (1. - max(0., n.y));
    vec3 diffuse_light = (vec3(.56, .53, .54)
        + vec3(.41, .37, .32) * ndl
        + vec3(.21, .21, .22) * ndr
        + vec3(.13, .10, .08) * nds) * contact_ao;

    vec3 tex = texture(grain, UV * 3.5).rgb;
    if (!OUTPUT_IS_SRGB) tex = pow(tex, vec3(.454545));
    float grain_val = dot(tex, vec3(.299, .587, .114));
    vec2 rg = texture(relief, UV * 3.5).xy * 2. - 1.;

    vec3 result = base * diffuse_light;

    if (finish == 0) {
        // Polished & brushed rose-gold / champagne-gold / chrome cosmetic hardware.
        vec3 r = reflect(-v, n);
        float band1 = exp(-sq((r.y - .38) / .16));
        float band2 = .68 * exp(-sq((r.y + .28) / .09));
        float side_band = .45 * exp(-sq((r.z * aisle_dir - .42) / .22));
        float spec = pow(max(0., dot(n, h_shelf)), 54.) + .55 * pow(max(0., dot(n, h_room)), 32.);
        float metal = .48 + .22 * r.y + .62 * (band1 + band2 + side_band) + .42 * fresnel;
        result = base * metal + vec3(1., .96, .90) * (.48 * spec + .14 * band1);
    } else if (finish == 1) {
        // High-gloss luxury cosmetic lacquer (piano-black, sakura-blush, porcelain-ivory).
        float clearcoat = pow(max(0., dot(n, h_shelf)), 68.) + .45 * pow(max(0., dot(n, h_room)), 40.);
        vec3 r = reflect(-v, n);
        float strip_refl = exp(-sq((r.y - .44) / .12)) * (.12 + .22 * fresnel);
        result = base * (.88 + .16 * (grain_val - .62) * .18) * diffuse_light;
        result += vec3(1., .97, .95) * (.42 * clearcoat + strip_refl + .11 * fresnel);
    } else if (finish == 2) {
        // Pressed cosmetic powder pans: matte velvet, foil glitter, embossed rose blush, starburst highlighter.
        vec2 c = UV * 2. - 1.;
        float rad = length(c);
        float ang = atan(c.y, c.x);
        vec3 n_pan = normalize(n + .24 * (tangent_world * rg.x + binormal_world * rg.y));
        float relief_shade = 1.;

        if (mode >= .55 && mode < .80) {
            // 3D-embossed couture rose-petal blush relief!
            float petals = .5 + .5 * cos(5. * ang + 10.5 * rad - 1.4 * sin(3. * ang));
            float rings = .5 + .5 * cos(22. * rad + 1.8 * petals);
            float emboss = (1. - smoothstep(.75, .96, rad)) * (.55 * petals + .45 * rings);
            float gx = cos(ang) * sin(22. * rad) * .35;
            float gy = sin(ang) * sin(22. * rad) * .35;
            n_pan = normalize(n_pan + tangent_world * gx + binormal_world * gy);
            relief_shade = .90 + .20 * emboss;
        } else if (mode >= .80) {
            // 3D-embossed 16-ray starburst champagne pearl highlighter!
            float rays = .5 + .5 * cos(16. * ang);
            float diamond = 1. - smoothstep(.16, .22, rad);
            float emboss = (1. - smoothstep(.78, .96, rad)) * mix(rays, 1., diamond);
            float g = sin(16. * ang) * .28 * smoothstep(.12, .45, rad);
            n_pan = normalize(n_pan + tangent_world * (-sin(ang) * g) + binormal_world * (cos(ang) * g));
            relief_shade = .92 + .18 * emboss;
        }

        float wrap = .52 + .48 * max(0., dot(n_pan, l_shelf));
        float pan_rim = 1. - .16 * smoothstep(.78, .97, rad);
        vec3 powder = base * (1. + .22 * (grain_val - .64)) * relief_shade * pan_rim;
        result = powder * (vec3(.56, .52, .53) + vec3(.58, .53, .48) * wrap);

        if ((mode >= .25 && mode < .55) || mode >= .80) {
            // Multi-angle micro-glitter foil shimmer & pearl sheen!
            float satin = pow(max(0., dot(n_pan, h_shelf)), 18.);
            vec2 cell = floor(UV * 96.);
            float rnd = hash21(cell);
            vec3 flake_n = normalize(n_pan + .55 * (tangent_world * (hash21(cell + 7.1) - .5) + binormal_world * (hash21(cell + 19.3) - .5)));
            float sparkle = pow(max(0., dot(flake_n, h_shelf)), 42.) * step(.62, rnd);
            result += mix(base, vec3(1., .97, .90), .68) * (.30 * satin + .68 * sparkle);
        }
    } else if (finish == 3) {
        // Carved wax-satin lipstick bullet & rich liquid lip-gloss pigment.
        vec3 n_wax = normalize(n + .08 * (tangent_world * rg.x + binormal_world * rg.y));
        float wax_wrap = .46 + .54 * max(0., dot(n_wax, l_shelf));
        float satin_lobe = pow(max(0., dot(n_wax, h_shelf)), 16.);
        float moist_lobe = pow(max(0., dot(n_wax, h_shelf)), 62.);
        result = base * (vec3(.48, .42, .45) + vec3(.66, .60, .56) * wax_wrap);
        result += mix(base, vec3(1., .95, .94), .75) * (.22 * satin_lobe + .38 * moist_lobe + .12 * fresnel);
    } else if (finish == 4) {
        // Ultra-realistic two-tone fluffy makeup brush bristles & mascara spoolie fibers.
        // glTF flips V (1.0 = ferrule root, 0.0 = outer feathered tip).
        float tip_t = 1. - UV.y;
        float strand = sin(UV.x * 190.) * .6 + sin(UV.x * 420. + tip_t * 22.) * .4;
        vec3 n_hair = normalize(n + .28 * tangent_world * strand);
        float base_luma = dot(base, vec3(.299, .587, .114));
        vec3 hair_col;
        if (base_luma < .16) {
            // Jet-black mascara wand spoolie bristles
            hair_col = vec3(.08, .07, .08) * (.85 + .30 * strand);
        } else {
            // Luxury two-tone synthetic taklon: espresso root -> warm taupe -> creamy-ivory dipped tip + blush kiss!
            vec3 root_col = vec3(.21, .13, .10);
            vec3 mid_col = vec3(.46, .31, .24);
            vec3 ivory_tip = vec3(.98, .95, .91);
            hair_col = mix(root_col, mid_col, smoothstep(.08, .52, tip_t));
            hair_col = mix(hair_col, ivory_tip, smoothstep(.54, .80, tip_t));
            hair_col = mix(hair_col, base, .45 * smoothstep(.78, .99, tip_t));
            hair_col *= .91 + .14 * strand;
        }
        float aniso = pow(clamp(1. - abs(dot(binormal_world, h_shelf)), 0., 1.), 14.);
        float wrap = .50 + .50 * max(0., dot(n_hair, l_shelf));
        result = hair_col * (vec3(.56, .52, .52) + vec3(.54, .50, .46) * wrap) * contact_ao;
        result += vec3(1., .96, .91) * (.16 * aniso + .14 * fresnel);
    } else if (finish == 5) {
        // Luxury cosmetic glass: frosted foundation bottles, crystal parfum flacons, nail polish & lip gloss vials.
        float h_uv = 1. - UV.y; // 0 at bottle bottom, 1 at bottle neck
        vec3 r = reflect(-v, n);
        float glass_spec = pow(max(0., dot(n, h_shelf)), 88.) + .55 * pow(max(0., dot(n, h_room)), 48.);
        float vert_strip = exp(-sq((r.z * aisle_dir - .36) / .13)) * .34;
        float ndv = clamp(dot(n, v), 0., 1.);

        if (mode > .55) {
            // Velvet acid-etched frosted glass holding foundation / luxury face cream.
            float frost = .94 + .10 * (grain_val - .62);
            vec3 rich_tone = pow(base, vec3(1.15));
            vec3 subsurface = rich_tone * (.64 + .38 * ndl + .20 * ndr) * frost * contact_ao;
            vec3 frosted_rim = mix(rich_tone, vec3(1., .97, .95), .58) * (.24 * fresnel + .22 * pow(max(0., dot(n, h_shelf)), 24.));
            result = subsurface + frosted_rim + vec3(1., .98, .95) * .16 * glass_spec;
        } else if (mode < .12) {
            // Pure crystal-clear glass stopper, acrylic lipstick stand & apothecary glass.
            vec3 crystal = mix(vec3(.85, .89, .94), vec3(.98, .95, .93), .5 + .5 * r.y);
            float edge_dark = 1. - .28 * smoothstep(.42, .95, 1. - ndv);
            result = crystal * base * edge_dark * (.80 + .22 * ndl) * contact_ao;
            result += vec3(1., .98, .96) * (.54 * glass_spec + vert_strip + .28 * fresnel);
        } else {
            // Thick clear luxury glass wall suspending rich liquid/gloss/parfum/enamel inside!
            float wall_border = smoothstep(.42, .13, ndv); // thick outer glass wall silhouette
            float base_glass = 1. - smoothstep(.07, .12, h_uv); // heavy clear crystal glass base
            float neck_space = smoothstep(.78, .83, h_uv); // clear glass shoulder above fill line
            float meniscus = exp(-sq((h_uv - .79) / .015)) * (1. - wall_border);
            float is_glass = clamp(max(wall_border, max(base_glass, neck_space)), 0., 1.);

            vec3 jewel = pow(base, vec3(1.30));
            vec3 liquid = jewel * (.58 + .46 * ndl + .26 * ndv) * contact_ao;
            liquid += mix(jewel, vec3(1., .94, .86), .45) * .20 * pow(ndv, 3.);
            liquid *= 1. - .32 * meniscus;

            vec3 clear_wall = mix(vec3(.84, .88, .93), jewel * .42 + vec3(.54), .48) * (.78 + .24 * ndl) * contact_ao;
            result = mix(liquid, clear_wall, is_glass * .74);
            result += vec3(1., .98, .96) * (.60 * glass_spec + vert_strip + .24 * fresnel + .18 * meniscus);
        }
    } else if (finish == 6) {
        // Silvered compact mirrors, tabletop vanity mirror & mirrored tray base.
        vec3 r = reflect(-v, n);
        vec3 env_col = mix(vec3(.86, .75, .79), vec3(.96, .91, .88), smoothstep(-.35, .55, r.y));
        float glint_band = exp(-sq((r.x * .7 + r.y * .7 - .18) / .14)) * .18;
        env_col += vec3(1., .95, .88) * glint_band;
        vec2 edge_uv = abs(UV - .5) * 2.;
        float bevel_dark = 1. - .26 * smoothstep(.82, .99, max(edge_uv.x, edge_uv.y));
        float sheen = pow(max(0., dot(n, h_shelf)), 80.);
        result = env_col * bevel_dark + vec3(1.) * .26 * sheen;
    } else if (finish == 7) {
        // Diamond-quilted calfskin makeup train case (mode > 0.6) or plush velvet pouch (mode <= 0.6).
        if (mode > .6) {
            vec2 q = (UV + vec2(.13, .07)) * 4.5;
            vec2 d = vec2(q.x + q.y, q.x - q.y);
            vec2 cell = abs(fract(d) - .5) * 2.;
            float seam = min(cell.x, cell.y);
            float puff = smoothstep(.0, .38, seam);
            float gx = (fract(d.x) - .5) + (fract(d.y) - .5);
            float gy = (fract(d.x) - .5) - (fract(d.y) - .5);
            vec3 n_quilt = normalize(n + .32 * (1. - puff) * (tangent_world * gx + binormal_world * gy)
                + .14 * (tangent_world * rg.x + binormal_world * rg.y));
            float stitch_line = (1. - smoothstep(.02, .055, abs(seam - .045)))
                * smoothstep(.1, .7, abs(sin((d.x + d.y) * 28.)));
            float lit = .52 + .48 * max(0., dot(n_quilt, l_shelf));
            float leather_spec = pow(max(0., dot(n_quilt, h_shelf)), 22.);
            vec3 leather = base * (.82 + .22 * puff + .10 * (grain_val - .62));
            leather = mix(leather, mix(base, vec3(1., .96, .92), .65), .55 * stitch_line);
            result = leather * (vec3(.54, .50, .52) + vec3(.56, .51, .47) * lit) + vec3(1., .95, .92) * .15 * leather_spec;
        } else {
            vec3 n_vel = normalize(n + .30 * (tangent_world * rg.x + binormal_world * rg.y));
            float grazing = pow(1. - clamp(dot(n_vel, v), 0., 1.), 2.1);
            float lit = .50 + .50 * max(0., dot(n_vel, l_shelf));
            result = base * (1. + .24 * (grain_val - .63)) * (vec3(.52, .48, .50) + vec3(.54, .50, .46) * lit);
            result += mix(base, vec3(1., .92, .95), .55) * .34 * grazing;
        }
    } else if (finish == 8) {
        // Polished Italian Carrara white-and-rose-veined marble trays & glazed porcelain cups.
        vec2 mp = p.xz * 11. + p.y * 5.;
        float warp = fbm(mp * 1.4);
        float v1 = 1. - smoothstep(.0, .085, abs(sin(mp.x * 2.2 + mp.y * 1.7 + 4.2 * warp)));
        float v2 = 1. - smoothstep(.0, .045, abs(cos(mp.x * 4.1 - mp.y * 3.3 + 5.5 * warp)));
        vec3 stone = base;
        stone = mix(stone, vec3(.84, .81, .83), .26 * v1);
        stone = mix(stone, vec3(.88, .73, .71), .22 * v2);
        float polish = pow(max(0., dot(n, h_shelf)), 56.) + .4 * pow(max(0., dot(n, h_room)), 34.);
        result = stone * diffuse_light + vec3(1., .98, .95) * (.32 * polish + .09 * fresnel);
    } else {
        // Plush micro-porous beauty-blender sponges, cushion compact cores, cotton rounds & velvet puffs.
        vec3 n_sp = normalize(n + .36 * (tangent_world * rg.x + binormal_world * rg.y));
        float wrap = .58 + .42 * max(0., dot(n_sp, l_shelf));
        float fuzz = pow(1. - clamp(dot(n_sp, v), 0., 1.), 2.4);
        result = base * (1. + .26 * (grain_val - .64)) * (vec3(.56, .52, .53) + vec3(.52, .48, .45) * wrap);
        result += mix(base, vec3(1., .96, .94), .65) * .22 * fuzz;
    }

    result = clamp(result, vec3(.014), vec3(1.));
    ALBEDO = OUTPUT_IS_SRGB ? result : pow(result, vec3(2.2));
}
