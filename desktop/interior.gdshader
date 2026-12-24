shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://daylight.gdshaderinc"

// 9 enamel, 10 mount, 11 print, 12 landscape, 14 lamp, 15 washi,
// 16 blush petal shade, 17 frosted roof glow, 18 starry bulb glow
uniform int finish;
uniform int landscape : hint_enum("Bedroom","Garden","Coast") = 0;
uniform vec2 solar;
uniform vec2 lunar;
uniform float moonlight;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 world;
varying vec3 normal_world;
varying vec2 paper;

void vertex() {
    world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world = MODEL_NORMAL_MATRIX*NORMAL;
    paper = VERTEX.zy;
}

vec3 paint(vec2 uv) {
    vec3 ink = texture(picture,uv).rgb;
    return OUTPUT_IS_SRGB ? ink : pow(ink,vec3(.454545));
}

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float star_layer(vec2 uv, vec2 scale, float t) {
    vec2 g = uv * scale;
    vec2 id = floor(g);
    vec2 f = fract(g) - .5;
    float seed = hash21(id);
    if (seed < .86) return 0.;
    vec2 off = vec2(hash21(id + 17.3), hash21(id + 41.7)) - .5;
    float d = length(f - off * .62);
    float core = 1. - smoothstep(.018, .085, d);
    float twinkle = .55 + .45 * sin(t * (1.7 + 3.1 * fract(seed * 19.3)) + seed * 62.8);
    return core * twinkle * smoothstep(.86, .98, seed);
}

float ocean_glint(vec2 uv, float center_x, float t) {
    float spread = mix(.019,.073,smoothstep(.57,.69,uv.y));
    float line = (uv.x-center_x)/spread;
    float fine = hash21(floor(uv * vec2(133.,530.)));
    float wave = sin(uv.y*731.+t*1.43+sin(uv.x*47.+t*.76)*3.);
    float glint = smoothstep(.61,.96,fine+.13*wave);
    return exp(-line*line)*(.18+.72*glint+.10*wave);
}

// The maples shelter the pond. Tint the entire canopy with the local light,
// keeping the stone lantern visible as the garden falls into blue shade.
vec3 garden_view(vec2 uv, vec3 base) {
    vec3 leaf = base * mix(vec3(1.), vec3(1.05,.89,.86), dawn_mix);
    leaf = mix(leaf, base*vec3(1.05,.72,.56)+vec3(.05,.025,.07), sunset_mix);
    float dusk = smoothstep(.10,.94,1.-sky_day)*(1.-.30*sunset_mix);
    vec3 night = base*vec3(.24,.33,.55)+vec3(.014,.032,.074);
    vec2 lamp = (uv-vec2(.126,.518))*vec2(1.,.93);
    float warm = exp(-dot(lamp,lamp)*720.);
    float grille = (1.-smoothstep(.014,.019,max(abs(lamp.x),abs(lamp.y))))*smoothstep(.56,.92,base.r);
    night += vec3(1.,.61,.21)*(.35*warm+.61*grille);
    return mix(leaf,night,dusk);
}

vec3 sky_panorama(vec2 uv, vec3 base) {
    bool coast = landscape == 2;
    float luma = dot(base, vec3(.299, .587, .114));
    float pink = smoothstep(.03, .16, base.r - base.g) * smoothstep(.42, .72, base.r);
    float upper = coast ? 1.-smoothstep(.40,.48,uv.y) : 1.-smoothstep(.48,.595,uv.y);
    float is_sky = upper * smoothstep(.05, .24, base.b - base.r) * (1. - pink);
    float is_cloud = upper * smoothstep(.50, .86, luma) * (1. - .76 * is_sky) * (1. - pink);
    float is_sea = smoothstep(.58, .6, uv.y) * (1. - smoothstep(.645, .695, uv.y))
        * smoothstep(.05, .22, base.b - base.r) * (1. - pink);
    if (coast) {
        is_sea = smoothstep(.48,.49,uv.y)*(1.-smoothstep(.68,.81,uv.y))
            * smoothstep(.14,.41,base.b-base.r)*smoothstep(.25,.53,base.g);
    }
    float horizon = smoothstep(.06, .57, uv.y);
    float night = 1. - sky_day;
    float deep_night = smoothstep(.24, .92, night);

    vec3 out_col = base;

    // Dawn: pastel lavender zenith warming to rose-peach and pale morning gold.
    if (dawn_mix > .001) {
        vec3 d_sky = mix(vec3(.44, .53, .84), vec3(.97, .67, .74), smoothstep(.0, .62, horizon));
        d_sky = mix(d_sky, vec3(1., .86, .66), smoothstep(.56, 1., horizon));
        vec3 d_cloud = mix(vec3(.78, .66, .78), vec3(1., .87, .76), smoothstep(.52, .96, luma));
        vec3 d_sea = mix(vec3(.42, .56, .76), vec3(.98, .76, .68), smoothstep(.58, .94, luma));
        vec3 d_land = base * vec3(1.03, .90, .86);
        vec3 dawn_col = d_land;
        dawn_col = mix(dawn_col, d_sea, is_sea);
        dawn_col = mix(dawn_col, d_cloud, is_cloud);
        dawn_col = mix(dawn_col, d_sky, is_sky);
        vec2 sun_p = solar;
        float sd = length((uv - sun_p) * vec2(1.78, 1.));
        float sun_halo = (exp(-sd * 3.8) * .45 + exp(-sd * 14.) * .55) * (1. - pink) * upper;
        dawn_col += vec3(1., .74, .38)*sun_halo*.66;
        dawn_col += vec3(1., .84, .62) * ocean_glint(uv, sun_p.x, TIME) * is_sea * .84;
        out_col = mix(out_col, dawn_col, dawn_mix * .84);
    }

    // Golden hour & sunset: twilight violet zenith melting into coral-rose and glowing tangerine.
    if (sunset_mix > .001) {
        vec3 s_sky = mix(vec3(.25, .23, .52), vec3(.94, .43, .44), smoothstep(.0, .60, horizon));
        s_sky = mix(s_sky, vec3(1., .74, .34), smoothstep(.54, 1., horizon));
        vec3 s_cloud = mix(vec3(.56, .34, .50), vec3(1., .76, .48), smoothstep(.52, .95, luma));
        vec3 s_sea = mix(vec3(.34, .31, .52), vec3(1., .64, .34), smoothstep(.52, .92, luma));
        vec3 s_land = base * vec3(1.04, .71, .56) + vec3(.06, .015, .025);
        vec3 sun_col = s_land;
        sun_col = mix(sun_col, s_sea, is_sea);
        sun_col = mix(sun_col, s_cloud, is_cloud);
        sun_col = mix(sun_col, s_sky, is_sky);
        vec2 sun_p = solar;
        vec2 sd_v = (uv - sun_p) * vec2(1.78, 1.);
        float sd = length(sd_v);
        float glow = exp(-sd * 3.2) * .33 + exp(-sd * 10.) * .35;
        sun_col += vec3(1., .70, .33) * glow * (1. - pink) * upper;
        sun_col += vec3(1., .74, .36) * ocean_glint(uv, sun_p.x, TIME) * is_sea;
        out_col = mix(out_col, sun_col, sunset_mix * .90);
    }

    float sky_mask = clamp(is_sky+.52*is_cloud,0.,1.);
    float disk = length((uv-solar)*vec2(1.78,1.));
    float haze = exp(-disk*10.)*.49+exp(-disk*25.)*.47;
    out_col += vec3(1.,.76,.4)*haze*sky_mask*sky_day;
    out_col = mix(out_col,vec3(1.,.996,.941),(1.-smoothstep(.014,.017,disk))*sky_mask*clamp(sun_power,0.,1.));
    // Twilight into deep starry night.
    if (night > .001) {
        vec3 n_sky = mix(vec3(.032, .052, .148), vec3(.076, .122, .265), smoothstep(.0, .68, horizon));
        n_sky = mix(n_sky, vec3(.145, .185, .345), smoothstep(.66, 1., horizon));
        vec3 n_cloud = mix(vec3(.085, .12, .235), vec3(.19, .245, .40), smoothstep(.52, .96, luma));
        vec3 n_sea = mix(vec3(.04, .072, .165), vec3(.13, .195, .345), smoothstep(.56, .95, luma));
        vec3 n_land = base * vec3(.21, .26, .43);
        n_land = mix(n_land, base * vec3(.44, .42, .62), pink * .65);
        vec3 night_col = n_land;
        night_col = mix(night_col, n_sea, is_sea);
        night_col = mix(night_col, n_cloud, is_cloud);
        night_col = mix(night_col, n_sky, is_sky);

        // Luminous pastel crescent moon framed cleanly in the open night sky.
        vec2 moon_p = lunar;
        vec2 md = (uv - moon_p) * vec2(1.78, 1.);
        float mr = length(md);
        float halo = (exp(-mr * 3.1) * .20 + exp(-mr * 9.5) * .38) * (1. - pink) * upper;
        float disc = 1. - smoothstep(.019, .021, mr);
        float bite = 1. - smoothstep(.016, .018, length(md - vec2(.008,.004)));
        float crescent = clamp(disc - .94 * bite, 0., 1.) * sky_mask * moonlight;
        night_col += vec3(.62,.74,1.) * halo * moonlight * sky_mask;
        night_col = mix(night_col, vec3(1., .975, .88), crescent * deep_night);

        // Two layers of gently twinkling stars visible in clear sky patches.
        float stars = star_layer(uv, vec2(44., 26.), TIME) + .72 * star_layer(uv + vec2(.37, .19), vec2(82., 48.), TIME * .85);
        float sky_clear = is_sky * clamp(1. - disc, 0., 1.);
        night_col += mix(vec3(.84, .90, 1.), vec3(1., .94, .80), hash21(floor(uv * 44.))) * stars * sky_clear * deep_night * .95;

        // Horizontal shimmering silver moonlight path on the ocean beneath the moon.
        night_col += vec3(.72,.83,1.) * ocean_glint(uv,moon_p.x,TIME)*is_sea*moonlight*.83;

        if (coast) {
            // A lighthouse lens sweeps past the viewer every eight seconds.
            float radius = length((uv-vec2(.636,.412))*vec2(2.,1.));
            float beam = pow(.5+.5*cos(TIME*.785398),14.);
            float lens = 1.-smoothstep(.004,.009,radius);
            night_col += vec3(1.,.83,.49)*(.32+.68*beam)*(lens+.63*exp(-radius*37.));
        } else {
            // Warm cozy coastal town lights and glowing house windows after dusk.
            float town_band = smoothstep(.645, .675, uv.y) * (1. - smoothstep(.715, .755, uv.y));
            float speck = star_layer(uv * vec2(1., 1.4), vec2(120., 68.), TIME * .25);
            night_col += vec3(1., .80, .44) * speck * town_band * (1. - pink) * deep_night * .85;
            float house_band = smoothstep(.70, .75, uv.y) * (1. - smoothstep(.92, .97, uv.y));
            float win_pane = smoothstep(.32, .56, luma) * (1. - smoothstep(.74, .88, luma))
                * (1. - smoothstep(.06, .16, abs(base.r - base.b))) * (1. - pink);
            vec2 cell = uv*vec2(89.,53.);
            vec2 pane = abs(fract(cell)-.5);
            float lit_cell = step(.81,hash21(floor(cell)))*(1.-smoothstep(.2,.29,max(pane.x,pane.y)));
            night_col = mix(night_col, vec3(1.,.82,.48),win_pane*house_band*lit_cell*deep_night*.61);
        }

        // Keep sunset glow blending warmly through dusk before deep night takes over.
        float night_blend = smoothstep(.08, .92, night) * (1. - .35 * sunset_mix);
        out_col = mix(out_col, night_col, night_blend);
    }

    return out_col;
}

// A printed landscape on the slider. Keep both the pigment and the lattice
// shadows in the leaf's coordinates as the panel travels into the wall.
vec3 washi(vec2 p) {
    vec2 uv = vec2(p.x/.52+.5,(p.y-.3365)/1.117+.5);
    vec3 sky = mix(vec3(1.,.949,.82),vec3(.979,.757,.76),smoothstep(.31,1.,uv.y));
    float sun = length((uv-vec2(.506,.612))*vec2(.52,1.117));
    sky = mix(sky,vec3(1.,.979,.812),1.-smoothstep(.061,.064,sun));
    for(int i=0;i<3;i++) {
        float d = float(i);
        float a = 6.5*uv.x+2.3*d;
        float ridge = .396-.108*d+.07*sin(a)+.025*sin(2.1*a)+.009*sin(5.4*a);
        float ink = 1.-smoothstep(ridge-.002,ridge+.002,uv.y);
        vec3 tint = mix(vec3(.917,.703,.721),vec3(.596,.405,.533),.5*d);
        sky = mix(sky,tint,ink*exp(-3.4*max(0.,ridge-uv.y)));
    }
    float posts = abs(abs(p.x)-.088);
    float bars = abs(mod(p.y-.3365+.11875,.2375)-.11875);
    float rim = min(.26-abs(p.x),.5585-abs(p.y-.3365));
    return sky*(1.-.15*exp(-min(posts,bars)/.011)-.24*exp(-max(0.,rim)/.018));
}

void fragment() {
    vec3 p = world;
    vec3 n = normalize(normal_world);
    vec3 v = normalize(CAMERA_POSITION_WORLD-p);
    float z = p.z-.12;
    float daylight = exp(-.23*dot(p-vec3(-2.30,1.7,.12),p-vec3(-2.30,1.7,.12)));
    vec3 color;
    if (finish==12) {
        // Project the painting behind the opening. Ease into its edges on steep sight lines.
        if(landscape == 0 && CAMERA_POSITION_WORLD.x < -2.47) {
            discard;
        }
        vec2 angle = vec2(atan(v.z,v.x),asin(clamp(v.y,-1.,1.)));
        vec2 delta = angle*vec2(.156,.235)+vec2(-z*.337,(1.60-p.y)*.544)+vec2(0.,.072);
        bool fixed_pane = landscape != 0;
        bool north = landscape == 2;
        if (fixed_pane) {
            // Undo the Blender UV insets. Fit square art to the circle and
            // a 2:1 painting to 4.2 x 2.044 m glass, with room to look around.
            vec2 crop = north ? vec2(1.,2.*2.044/4.2/.82) : 1./vec2(.62,.92);
            float yaw = north ? atan(-v.x,v.z) : angle.x;
            delta = (UV-.5)*crop*.90+vec2(yaw*.09,angle.y*.13);
        }
        vec2 excess = max(vec2(.0),abs(delta)-.396);
        vec2 uv = .5+sign(delta)*(min(vec2(.396),abs(delta))+.10*(1.-exp(-10.*excess)));
        vec2 clamped = clamp(uv,vec2(.003),vec2(.997));
        vec3 pigment = paint(clamped);
        color = landscape == 1 ? garden_view(clamped,pigment) : sky_panorama(clamped,pigment);
        // A few wind-blown petals drift between the distant houses and the glass.
        vec2 drift = uv*vec2(4.,2.)-vec2(.094,.145)*TIME;
        drift.x += .21*sin(6.*uv.y+TIME);
        float seed = fract(sin(dot(floor(drift),vec2(81.21,69.72)))*1234.68);
        vec2 petal = fract(drift)-vec2(.2+.6*seed,.5);
        petal.x += sin(5.*seed+TIME*2.1)*petal.y;
        float fall = length(petal*vec2(.60+.5*abs(cos(TIME+seed*12.)),1.6));
        vec3 petal_col = mix(vec3(.58,.58,.82), vec3(1.,.82,.893), sky_day);
        petal_col = mix(petal_col, vec3(1.,.74,.62), max(sunset_mix, dawn_mix) * .65);
        color = mix(color,petal_col,.91*(1.-smoothstep(.008,.016,fall)));
        // The moving sash rides on the interior track.
        float glass = step(z,.01)+step(abs(z-.503+slide_fraction*1.006),.502);
        float band = abs(z+.371*p.y+.20*v.z-.026);
        if (fixed_pane) {
            glass = 1.;
            band = abs((north ? p.x-.78 : p.z+3.75)+.371*(p.y-1.50));
        }
        float glare = 1.-smoothstep(.0,.071,abs(band-.702));
        float haze = (.046+.118*pow(1.-abs(north ? v.z : v.x),3.)+.073*glare)*glass;
        vec3 pane_tint = mix(mix(vec3(.52,.64,.88), vec3(1.,.85,.66), roof_lamp * .75), vec3(.95,.975,1.), sky_day);
        pane_tint = mix(pane_tint, vec3(1.,.78,.60), sunset_mix * .6);
        color = mix(color,pane_tint,haze * mix(.65, 1., sky_day));
    } else if (finish==15) {
        float reveal = .40-abs(p.z+1.30);
        color = washi(paper)*(1.-.32*exp(-max(0.,reveal)/.036));
        color = room_daylight(color, p, n);
    } else if (finish==14) {
        // Bedside fairy garland bulbs brighten into warm golden pearls as evening falls.
        vec3 lit = mix(vec3(1.,.776,.388),vec3(1.,1.,.902),smoothstep(.12,.74,abs(dot(n,v))));
        vec3 soft_off = vec3(.92,.85,.74) * (room_ambient + .16);
        color = mix(soft_off,lit,smoothstep(.0,.62,roof_lamp));
    } else if (finish==16) {
        // Sculpted pastel sakura-blush ceiling flower petals with warm inner translucency.
        float fresnel = pow(1. - clamp(abs(dot(n, v)), 0., 1.), 2.2);
        float under = smoothstep(-.4, .6, -n.y);
        vec3 blush = mix(vec3(.985, .745, .825), vec3(1., .865, .90), .35 + .35 * fresnel);
        vec2 delta = p.xz-vec2(0.,.08);
        bool main_shade = length(delta)<.44;
        if (!main_shade) delta = p.xz-vec2(sign(p.x)*1.08,p.z<0. ? -1.24 : 1.36);
        float radius = length(delta)/(main_shade ? .31 : .132);
        float thickness = .72+.24*smoothstep(.27,1.,radius)+.06*fresnel;
        vec3 lit_petal = room_ambient_light(blush*thickness,p,n);
        // Warm translucent inner glow radiating from the frosted dome nestled inside.
        vec3 warm_backlit = vec3(1.,.782,.735)*(.71+.18*under+.101*fresnel);
        float scatter = (1.-smoothstep(.17,1.10,radius))*.62;
        color = mix(lit_petal, warm_backlit+.22*scatter,roof_lamp*(.42+scatter*.73));
        color += vec3(.145,.056,.031)*roof_lamp*fresnel;
    } else if (finish==17) {
        // Frosted milk-glass ceiling chandelier dome, corner blossom globes and pearl drops.
        float facing = smoothstep(.08, .82, abs(dot(n, v)));
        vec3 off_glass = room_ambient_light(vec3(.96, .93, .89) * (.86 + .14 * facing), p, n);
        float lip = smoothstep(.0,.79,abs(n.y));
        vec3 glow_glass = mix(vec3(.965,.715,.447),vec3(1.,.978,.871),.54*facing+.46*lip);
        float glow_mix = smoothstep(0.,.34,roof_lamp)*(.42+.58*roof_lamp);
        color = mix(off_glass, glow_glass, glow_mix);
    } else if (finish==18) {
        // Cute dangling 5-point star charms and twinkling ceiling fairy dewdrop bulbs.
        float facing = smoothstep(.04, .74, abs(dot(n, v)));
        float seed = fract(sin(dot(floor(p * 14.), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
        float twinkle = .90 + .10 * sin(TIME * (2.1 + 2.6 * seed) + seed * 43.2);
        vec3 off_star = room_ambient_light(vec3(.98, .90, .72) * (.82 + .18 * facing), p, n);
        vec3 lit_star = mix(vec3(1., .76, .34), vec3(1., .985, .82), facing) * twinkle;
        float glow_mix = smoothstep(0., .08, roof_lamp) * (.62 + .38 * roof_lamp);
        color = mix(off_star, lit_star, glow_mix);
    } else if (finish==11 || finish==10) {
        color = finish==10 ? vec3(1.,.969,.913) : paint(UV);
        float edge = max(abs(fract(2.*UV.x)-.5),abs(fract(2.*UV.y)-.5));
        color *= .947+.071*daylight;
        if(finish==11) {
            float rim = pow(1.-abs(dot(v,n)),3.);
            color = mix(color,vec3(.931,.975,1.),.018+.173*rim);
            color *= 1.-.095*smoothstep(.473,.496,edge);
        }
        color = room_daylight(color, p, n);
    } else {
        float d_med = length(p.xz - vec2(0., .08));
        if (p.y > 2.60 && d_med < .40) {
            // Luminous cream porcelain medallion & upper chandelier petals on the ceiling.
            float soft_n = .88 + .10 * clamp(-n.y, 0., 1.);
            color = room_ambient_light(vec3(.996, .972, .936) * soft_n, p, n);
            color += vec3(1., .84, .58) * exp(-d_med * d_med / .14) * .28 * roof_lamp;
        } else {
            float key = max(0.,dot(n,normalize(vec3(-.425,.815,.351))));
            color = vec3(.99,.939,.87)*(.746+.171*key+.133*daylight);
            color *= 1.-.143*exp(-p.y/.18)-.09*exp(-abs(p.y-2.76)/.045);
            color = room_daylight(color, p, n);
        }
    }
    color = clamp(color,vec3(.018),vec3(1.));
    ALBEDO = OUTPUT_IS_SRGB ? color : pow(color,vec3(2.2));
}
