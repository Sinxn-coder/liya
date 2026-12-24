shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int part;
uniform vec3 plum : source_color = vec3(0.26,0.15,0.23);
uniform vec3 accent : source_color = vec3(0.21,0.48,0.48);
uniform vec3 gold : source_color = vec3(0.98,0.70,0.39);

void fragment(){
    vec4 pixel = texture(paint,UV);
    if(pixel.a<0.27) discard;
    vec3 c = pixel.rgb;
    float lightness = dot(c,vec3(.26,.62,.12));
    float edge = pow(1.0-clamp(dot(VIEW,NORMAL),0.,1.),3.);
    float gloss = 0.28;
    float rough = 0.68;
    if(part==1){
        // Deep base with a warm gradient at the ends and a narrow silk sheen.
        float glint = smoothstep(0.08,0.83,lightness);
        vec3 dye = mix(plum*0.39,plum*1.65,smoothstep(.0,.19,lightness));
        c = mix(dye,plum*1.6+vec3(.16,.10,.08),glint);
        if(pixel.b>pixel.r*2.6 || pixel.r>pixel.b*2.0) c = gold*(.27+lightness);
        c += edge*vec3(.04,.014,.019);
        rough = .46;
        gloss = .32;
        ANISOTROPY = .45;
        ANISOTROPY_FLOW = vec2(0.,1.);
    }else if(part==2){
        // Preserve the pupil, painted radial detail and limbal ring.
        c = mix(vec3(.012,.006,.028),accent*1.8,smoothstep(.015,.87,lightness));
        c += vec3(.09,.085,.045)*smoothstep(.58,.98,lightness);
        EMISSION = c*.12;
        rough = .18;
        gloss = .52;
    }else if(part==3){
        vec3 silk = mix(vec3(.018,.019,.045),accent*.63,lightness);
        c = silk;
        float hem = smoothstep(.94,.948,UV.y)-smoothstep(.956,.961,UV.y);
        float seam = smoothstep(.914,.919,UV.y)-smoothstep(.922,.927,UV.y);
        c = mix(c,gold*(.32+lightness*.53),hem+seam*.52);
        NORMAL_MAP = texture(weave,UV*4.).rgb;
        NORMAL_MAP_DEPTH = .21;
        rough = .86;
    }else if(part==4){
        c = mix(plum*.38,vec3(.81,.69,.55),smoothstep(.025,.9,lightness));
        c *= .7+.3*lightness;
        NORMAL_MAP = texture(weave,UV*3.).rgb;
        NORMAL_MAP_DEPTH = .32;
        rough = .91;
    }else if(part==5){
        if((UV.x<.237 || UV.x>.763) && UV.y>.495){
            c = vec3(.032,.021,.037)*(.24+lightness);
            rough = .89;
        }else if(UV.x>.238 && UV.x<.762 && UV.y>.154 && UV.y<.47){
            c = vec3(.024,.015,.025)+accent*.15*lightness;
            rough = .95;
        }
    }else if(part==6){
        c *= vec3(.87,.81,.84);
        EMISSION = c*.045;
        rough = .86;
        gloss = .13;
    }
    ALBEDO = c;
    ROUGHNESS = rough;
    SPECULAR = gloss;
}
