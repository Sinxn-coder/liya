shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D sheen : source_color, filter_linear_mipmap_anisotropic, hint_default_black;
uniform vec3 reflection : source_color = vec3(1.);
uniform bool locks = false;
#include "res://hood_hair.gdshaderinc"
#include "res://skin_tone.gdshaderinc"
uniform bool hair = false;
uniform bool face = false;
uniform bool skin = false;
uniform bool swimwear = false;
uniform bool under_shorts = false;
uniform vec2 pants_cover = vec2(0.);
uniform float skirt_cover = 0.;
uniform float cheek_support = 0.;
uniform vec3 window_tint = vec3(1.);
varying vec3 key_direction;
varying vec3 skin_light;
varying float body_y;

void vertex(){
    if (hood_up && locks) {
        VERTEX = tuck_under_hood(VERTEX);
    }
    body_y = VERTEX.y;
    key_direction = normalize(mat3(MODELVIEW_MATRIX)*vec3(.52,.47,-.72));
    skin_light = normalize(mat3(VIEW_MATRIX)*vec3(-.86,1.,.42));
}


void fragment(){
    if (UV2.y>pants_cover.x && UV2.y<pants_cover.y && abs(UV2.x)<.193) discard;
    // The centre seam stays covered. Leave both leg openings untouched.
    if (under_shorts && abs(UV2.x)<.068 && UV2.y>.791 && UV2.y<.918) discard;
    // Bound to the original body, independent of camera and hip rotation.
    // Stop above the shortest part of the hem and below the waistband.
    if (skirt_cover>0. && abs(UV2.x)<.193 && UV2.y>skirt_cover && UV2.y<.967) discard;
    vec4 pixel = texture(paint,UV);
    if(pixel.a < .47) discard;
    vec3 color = pixel.rgb;
    if(skin){
        if(swimwear && !face && body_y > .66 && body_y < 1.04) {
            float luma = dot(color, vec3(.299, .587, .114));
            float dark = 1. - smoothstep(.55, .89, luma);
            color = mix(color, texture(paint, vec2(.81, .65)).rgb, dark);
        }
        float coverage = smoothstep(.57,.87,color.g);
        if (face) coverage *= .54;
        if (!face) {
            // Socks share this material but use cool, nearly neutral texels.
            // Keep their weave and the painted nail and finger details.
            float warm = smoothstep(.018,.068,color.r-color.b);
            coverage *= warm;
            color = mix(color,liya_skin_base(),.32*warm);
            color *= mix(vec3(1.),COLOR.rgb,mix(.49,.22,warm));
        }
        color = liya_skin_finish(color,NORMAL,VIEW,skin_light,coverage);
        // Soft contact and edge shading on the hand against the cheek.
        // Bind coordinates distinguish fingers from the adjacent shoulder.
        if (cheek_support>0. && !face && UV2.x<-.41) {
            float edge = 1.-smoothstep(.08,.57,abs(dot(NORMAL,VIEW)));
            float touch = smoothstep(.41,.58,-UV2.x)*cheek_support;
            color *= 1.-vec3(.072,.154,.158)*touch*(.25+.75*edge);
        }
    }else if(hair){
        float light = dot(normalize(NORMAL),key_direction);
        vec3 gloss = texture(sheen,UV).rgb;
        if(locks){
            color *= vec3(.98,1.,1.045);
            color += gloss*vec3(.079,.338,.427);
        }else{
            color += gloss*reflection;
        }
        color *= .971+.029*smoothstep(-.52,.43,light);
    }
    ALBEDO = color*window_tint;
}
