shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://daylight.gdshaderinc"

uniform sampler2D textile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D embroidery : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float hem_lag;
uniform float airflow;
varying vec3 pos;
varying vec3 normal_world;
varying float billow;

void vertex() {
    // The rings and the full-length folds are animated by the same Blender shape keys.
    // Air enters through the left pane. Small eddies reach the other panel later.
    float side = sign(VERTEX.z-.12);
    float v = UV.y;
    float wave = 1.78*TIME-4.5*v+2.7*UV.x+side;
    float gust = .49+.29*sin(wave)+.16*sin(wave*1.62+3.1*UV.x)+.06*sin(3.1*wave);
    float release = smoothstep(.038,.98,v);
    float slack = release*mix(.37,1.,.5+.5*side)*slide_fraction;
    float overlap = drawn*smoothstep(.86,1.,UV.x);
    billow = (.009+.086*gust)*slack*(1.-overlap);
    VERTEX.x += billow;
    VERTEX.y += billow*billow*.48;
    VERTEX.z += side*hem_lag*UV.x*release*(.82+.18*sin(7.*UV.x+3.*v));
    VERTEX.z += .009*slack*sin(2.72*TIME-6.*v+side)*(1.-overlap);
    // Keep the brass pull accessible at the end of the sliding track.
    if (side<0.) {
        VERTEX.z -= .255*smoothstep(.47,.98,slide_fraction)*(1.-drawn)*smoothstep(.02,.30,v)*UV.x;
    }
    // The unit above the entrance blows along the room. The far panel
    // receives a weaker, delayed eddy, even with the sash closed.
    float fan = airflow*release*(1.-overlap)*mix(1.,.54,.5+.5*side);
    float flutter = sin(2.16*TIME-5.2*v+side*1.36)+.32*sin(4.03*TIME+UV.x*5.-4.*v);
    VERTEX.z += fan*(.020+.009*flutter);
    VERTEX.x += fan*(.012+.008*flutter);
    pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world = MODEL_NORMAL_MATRIX*NORMAL;
}

float stripe(float d, float width, float aa) {
    return 1.-smoothstep(width-aa,width+aa,abs(d));
}

void fragment() {
    vec3 n = normalize(normal_world);
    if(n.x<0.) n = -n;
    vec3 eye = normalize(CAMERA_POSITION_WORLD-pos);
    float z = pos.z-.12;
    float side = sign(z);
    // Metres in the *uncut* linen. Density stays stable as the gathers open.
    vec2 cloth = UV*vec2(1.75,2.438);
    vec2 grain = cloth/.69;
    float linen = texture(textile,grain).r;
    if(!OUTPUT_IS_SRGB) linen = pow(linen,.454545);
    float roughness = texture(roughness_map,grain).r;
    vec2 thread = texture(weave,grain).rg*2.-1.;
    vec3 warp = normalize(cross(vec3(0.,1.,0.),n))*side;
    vec3 bump = normalize(n+.74*(warp*thread.x+vec3(0.,-thread.y,0.)));

    // Slubs run farther along the yarn than across the weave.
    vec2 irregular = texture(textile,cloth*vec2(.75,2.95)).rg;
    float yarn = texture(textile,cloth*vec2(4.38,.268)).r;
    if(!OUTPUT_IS_SRGB) {
        irregular = pow(irregular,vec2(.454545));
        yarn = pow(yarn,.454545);
    }
    float slub = .24*(yarn-.65)+.25*(irregular.x-.65);
    // A pale embroidered garland on the lower return with a matching narrow ribbon above.
    float hem = 2.438-cloth.y;
    float edge = min(cloth.x,1.75-cloth.x);
    float ah = max(.00025,.57*fwidth(hem));
    float aw = max(.00025,.57*fwidth(edge));
    float band = (cloth.y<1. ? cloth.y-.081 : hem-.158);
    float width = cloth.y<1. ? .064 : .124;
    vec2 trim = vec2(cloth.x/(4.*width),.5+band/width);
    vec4 silk = texture(embroidery,trim);
    if(!OUTPUT_IS_SRGB) silk.rgb = pow(silk.rgb,vec3(.454545));
    float petals = silk.a*stripe(band,.5*width,ah);
    // Subtle relief from the raised satin stitches, with a finer shadow beneath.
    vec2 thread_step = vec2(.00026,.0011)/width;
    float lift = texture(embroidery,trim+thread_step).a-texture(embroidery,trim-thread_step).a;
    float relief = lift*stripe(band,.48*width,ah);
    float floss = cos(3740.*(cloth.x+.32*cloth.y))*(1.-smoothstep(.00032,.00085,max(aw,ah)));
    float gold = stripe(abs(band)-.553*width,.0023,ah);
    float braid = stripe(abs(band)-.62*width,.0009,ah);
    float seam = min(abs(hem-.051),abs(cloth.y-.034));
    float seam_line = stripe(seam,.0017,ah)+stripe(edge-.023,.0014,aw);
    float thread_line = stripe(seam,.00066,ah)*(.64+.36*cos(1120.*cloth.x));
    float border = max(stripe(edge-.014,.0034,aw),stripe(hem-.014,.0031,ah));
    float lining = max(1.-smoothstep(.022,.024,edge),max(1.-smoothstep(.05,.052,hem),1.-smoothstep(.033,.035,cloth.y)));

    // Sheer transmission is strongest in front of open sky and softer behind the muntins.
    float backing = (1.-smoothstep(.92,1.135,abs(z)))*smoothstep(.83,1.03,pos.y)*(1.-smoothstep(2.18,2.385,pos.y));
    float bar = min(abs(z+1.006*slide_fraction),abs(z-.982+1.006*slide_fraction));
    float transom = abs(pos.y-1.925);
    float pane = 1.-smoothstep(.905-1.006*slide_fraction,1.075-1.006*slide_fraction,z);
    float shade = 1.-pane*.36*exp(-min(bar,transom*1.38)*14.);
    float lining_loss = 1.-.36*lining-.28*petals-.13*gold;
    float sky = backing*shade*lining_loss;
    float front = pos.x+2.161-billow-.048*exp(-pow(abs(UV.y-.656)/.095,2.));
    float ridge = smoothstep(-.054+.024*drawn,.056-.021*drawn,front);
    float open_face = abs(bump.x);
    float facing = dot(bump,normalize(vec3(.46,.31,-.84*side)));
    float soft = .68+.236*ridge+.093*open_face+.081*facing;
    float shade_fold = 1.-.182*(1.-ridge)*(1.-ridge);
    float fiber = .79*(linen-.65)+.145*(roughness-.55)+slub;
    float rim = pow(1.-clamp(abs(dot(eye,bump)),.0,1.),3.);
    vec3 rose = mix(vec3(.941,.637,.675),vec3(.768,.455,.58),.21+.56*UV.y);
    vec3 dye = mix(rose,vec3(.666,.374,.476),.084*lining);
    dye = mix(dye,silk.rgb,petals);
    dye = mix(dye,vec3(1.,.857,.648),clamp(gold+.83*braid+.94*border,0.,1.));
    dye *= 1.-.18*seam_line+.215*thread_line;
    vec3 color = dye*(soft+fiber)*shade_fold;
    color += vec3(.119,.084,.064)*(relief+.72*petals*floss);
    color += vec3(.976,.803,.802)*(.049+.094*rim)*(1.-.45*roughness);
    color = room_ambient_light(color, pos, bump);
    vec3 sheer_tint = mix(window_glow * .62, sun_color * 1.05, clamp(sky_day * .65 + max(sunset_mix, dawn_mix) * .85, 0., 1.));
    color += sheer_tint*sky*(.072+.145*open_face+.048*ridge)*(0.35 + 0.65 * max(sky_day, max(sunset_mix, dawn_mix)));
    color += vec3(.043,.025,.079)*(1.-ridge);
    color *= 1.-.37*exp(-pos.y/.132)-.169*exp(-abs(pos.y-2.478)/.044);
    color *= 1.-.121*drawn*(1.-backing)*sky_day;
    color = clamp(color,vec3(.015),vec3(1.));
    ALBEDO = OUTPUT_IS_SRGB ? color : pow(color,vec3(2.2));
}
