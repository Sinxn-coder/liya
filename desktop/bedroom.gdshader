shader_type spatial;
render_mode unshaded;
#include "res://daylight.gdshaderinc"

// 0 lime, 1 floor, 2 joinery, 3 door, 4 flat white roof, 5 dark timber,
// 6 patinated bronze, 7 brass, 8 door seal
uniform int finish = 0;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float swing = 0.;
uniform float pocket_travel = 0.;
uniform vec2 bed_center;
uniform vec2 sofa_center;
uniform vec2 desk_center;
uniform vec2 chair_center;
uniform vec2 axles[5];
uniform bool chair_taken = false;
uniform vec3 shoe_points[4];
uniform vec4 train_shadow; // floor centre and radii of the floor-length skirt
uniform vec4 rug_area;
uniform vec2 rug_scallop;
uniform vec4 plush_centers;
uniform sampler2D kitten : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rug_wool : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rug_loops : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 pos;
varying vec3 normal_world;
varying vec3 across;
varying vec3 along;
varying vec3 local_pos;

void vertex() {
    pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world = normalize(MODEL_NORMAL_MATRIX*NORMAL);
    across = mat3(MODEL_MATRIX)*TANGENT;
    along = mat3(MODEL_MATRIX)*BINORMAL;
    local_pos = VERTEX;
}

float sq(float a){return a*a;}
float soft_edge(float dist, float width){return exp(-max(dist,0.)/width);}
float line_dist(vec2 p, vec2 v){
    return length(p-v*clamp(dot(p,v)/dot(v,v),0.,1.));
}
vec3 display_color(vec3 c) {
    return OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(2.2));
}

vec3 tufted_rug(vec2 art, vec2 binding, vec2 p, inout vec3 n) {
    vec2 uv = p*1.03;
    vec2 loops = texture(rug_loops,uv).rg*2.-1.;
    float yarn = texture(rug_wool,uv).r;
    float tuft = texture(rug_wool,uv*.32+loops*.006).r;
    vec3 ink = texture(kitten,art+loops*.00115).rgb;
    if(!OUTPUT_IS_SRGB) ink = pow(ink,vec3(.454545));
    float d = binding.x+.003*loops.x;
    float s = -binding.y;
    float aa = max(fwidth(s),.0001);
    // Soft ivory piping, rose blanket stitch and a dotted inner seam.
    float thread = 1.-smoothstep(.003,.010,aa);
    float stitch = smoothstep(-.1,.25,cos(162.*s));
    vec3 edge = mix(vec3(.79,.29,.48),vec3(.99,.53,.67),smoothstep(.0,.03,d));
    edge += .069*thread*cos(1280.*s-33.*d);
    edge = mix(edge,vec3(1.,.94,.83),smoothstep(.024,.029,d));
    edge = mix(edge,vec3(.99,.63,.73),smoothstep(.052,.057,d));
    edge = mix(edge,vec3(.99,.92,.80),stitch*(1.-smoothstep(.003,.007,abs(d-.077))));
    edge = mix(edge,vec3(1.,.88,.78),smoothstep(.098,.104,d));
    vec3 dye = mix(edge,ink,smoothstep(.111,.118,d));
    // Pile changes direction along the clipped edge of the embroidery.
    float contrast = min(1.,length(fwidth(dye))*1.35);
    n = normalize(n+vec3(loops.x,0.,loops.y)*.48);
    float pile = .988+.49*(yarn-.47)+.21*(tuft-.47)+.09*loops.y;
    return dye*(pile-.11*contrast);
}

// Distance to a framed print, including the small shadow thrown below it.
float mount_shadow(vec2 p, float size) {
    float d = length(max(abs(p+vec2(-.014,.026))-size*.5,vec2(0.)));
    return 1.-.265*exp(-d/.024)-.133*exp(-d/.086);
}

vec3 wall_finish(vec3 p, vec3 n) {
    float head = step(.97,n.z);
    float couch = step(.97,-n.z);
    float east = step(.97,-n.x);
    vec3 base = vec3(.966,.884,.805);
    base = mix(base,vec3(.913,.815,.921),head);
    base = mix(base,vec3(.979,.748,.775),couch);
    base = mix(base,vec3(.926,.858,.858),east);
    float horizontal = abs(n.x)>.8 ? p.z : p.x;
    vec2 coord = vec2(horizontal,p.y);
    // Alternating stamped stars and dots, over a fine woven stripe.
    vec2 tile = coord/vec2(.242,.164);
    tile.x += mod(floor(tile.y),2.)*.5;
    vec2 d = abs(fract(tile)-.5)*vec2(1.47,1.);
    float a = d.x+d.y+1.48*sqrt(d.x*d.y);
    float star = 1.-smoothstep(.113,.132,a);
    float dot_stamp = 1.-smoothstep(.021,.034,length(d));
    float ink = mix(star,dot_stamp,mod(floor(tile.x)+floor(tile.y),2.));
    base += .009*cos(104.*horizontal);
    base = mix(base,vec3(1.,.974,.857),ink*(.3+.34*max(head,couch)));
    if(p.y<.716){
        base = vec3(.959,.883,.808);
        float bevel = abs(p.y-.68);
        float span = abs(n.x)>.8 ? 5.2 : 4.60;
        float low = -span*.5+.025;
        if(head>.5) {
            bool left = horizontal<.514;
            low = left ? -2.275 : 1.627;
            span = left ? 2.814 : .698;
        } else if(east>.5) {
            bool left = horizontal<-1.72;
            low = left ? -2.575 : -.855;
            span = left ? .88 : 3.48;
        }
        float step_size = (span-.05)/round(span/.58);
        float joint = abs(mod(horizontal-low+step_size*.5,step_size)-step_size*.5);
        base *= 1.-.151*soft_edge(joint-.022,.011);
        base *= 1.-.22*soft_edge(bevel,.018);
    }
    return base;
}

void fragment() {
    vec3 p = pos;
    vec3 n = normalize(normal_world);
    vec3 v = normalize(CAMERA_POSITION_WORLD-p);
    vec3 albedo = vec3(1.);
    float rough = .65;
    bool carpet = finish==1 && UV2.y<-.5;
    if(carpet) {
        albedo = tufted_rug(UV,UV2,p.xz,n);
        rough = .96;
    }else if(finish<4){
        vec3 t = texture(pigment,UV).rgb;
        if(!OUTPUT_IS_SRGB) t=pow(t,vec3(.454545));
        float y = dot(t,vec3(.27,.58,.15));
        rough = texture(grain,UV).r;
        vec2 rg = texture(relief,UV).xy*2.-1.;
        float strength = finish==0?.39:(finish==1?.68:.53);
        n=normalize(n+strength*(across*rg.x+along*rg.y));
        if(finish==0){
            // Two scales of aggregate under a warm, chalky wash.
            float wash = texture(grain,UV*1.78+vec2(.63,.28)).r;
            vec3 paint = dot(n,vec3(p.x,0.,p.z))>1. ? vec3(.906,.883,.837) : wall_finish(p,normal_world);
            albedo=paint*(1.+.65*(y-.739)+.089*(wash-.59));
        }else if(finish==1){
            albedo=vec3(.765,.626,.479)+vec3(1.,.96,.85)*(y-.382);
            albedo+=.23*(t-vec3(.519,.388,.257));
        }else{
            vec3 stain = finish==2?vec3(.699,.514,.344):vec3(.526,.339,.210);
            albedo=stain+vec3(.85,.76,.68)*(y-.525);
        }
    }else if(finish==5){
        albedo=vec3(.213,.137,.095);
    }else if(finish==8){
        albedo=vec3(.108,.081,.074);
    }else{
        albedo=vec3(.281,.298,.312);
    }

    // Soft diffuse transfer from the four plaster planes, the timber
    // ceiling and the floor. Distances stay in real metres through an orbit.
    float dx=max(0.,2.30-abs(p.x));
    float dz=max(0.,2.60-abs(p.z));
    float top=max(0.,2.76-p.y);
    float bottom=max(p.y,0.);
    float side=abs(normal_world.x);
    float end=abs(normal_world.z);
    float vertical=abs(normal_world.y);
    float inwall=step(.94,side);
    float endwall=step(.94,end);
    float aox = (1.-inwall)*(.086*soft_edge(dx,.28)+.137*soft_edge(dx,.042));
    float aoz = (1.-endwall)*(.083*soft_edge(dz,.31)+.144*soft_edge(dz,.047));
    float aoy = (1.-vertical)*(.138*soft_edge(bottom,.27)+.21*soft_edge(bottom,.048)
                          +.101*soft_edge(top,.49)+.29*soft_edge(top,.083));
    float ao = clamp(1.-aox-aoz-aoy,.35,1.);
    vec2 hinge = vec2(1.52,-2.594);
    vec2 rail = vec2(-cos(swing),sin(swing));
    float leaf_gap = line_dist(p.xz-hinge,.924*rail);
    float op = smoothstep(.0,1.43,swing);
    float threshold = smoothstep(.54,.626,p.x)*(1.-smoothstep(1.49,1.56,p.x));
    vec3 key = vec3(-2.29,1.96,.12)-p;
    vec3 l = normalize(key);
    float lift = .46*exp(-.093*dot(key,key));
    float mid = exp(-sq((p.y-1.62)/1.38));
    vec3 fill = vec3(.807,.772,.717)+vec3(.044,.055,.079)*mid;
    vec3 diffuse = fill+(lift+.064)*(.44+.56*max(0.,dot(n,l)))*vec3(.89,.97,1.);
    diffuse+=vec3(.089,.064,.038)*max(-n.y,.0);
    float lightwell = exp(-sq((p.x-.68)/1.21)-sq((p.z+2.51)/1.76));
    diffuse+=vec3(1.,.9,.767)*lightwell*op*.35;
    if(finish==0){
        if(normal_world.z>.98) {
            ao *= mount_shadow(p.xy-vec2(-1.307,1.69),.682)*mount_shadow(p.xy-vec2(-.523,1.69),.682);
            // Nearest bulb on the pair of hanging cords.
            float bx = -.915+.14*(clamp(floor((p.x+.915)/.14),-8.,7.)+.5);
            float by = 2.203+.214*sq((abs(bx+.915)-.56)/.56);
            float d = length(p.xy-vec2(bx,by));
            float garland_glow = 1.38*roof_lamp;
            // Contact and the soft lower edge of the split unit's cast shadow.
            vec2 unit = p.xy-vec2(1.058,2.405);
            float housing = length(max(abs(unit)-vec2(.473,.122),vec2(0.)))-.018;
            float shade = length(max(abs(unit+vec2(-.025,.051))-vec2(.485,.119),vec2(0.)));
            float rocker = length(max(abs(p.xy-vec2(.036,1.056))-vec2(.065,.10),vec2(0.)));
            ao *= 1.-.26*soft_edge(housing,.025)-.18*soft_edge(shade,.083)-.25*soft_edge(rocker,.009);
            diffuse += (vec3(.45,.22,.032)*exp(-sq(d/.051))+vec3(.122,.059,.012)*exp(-sq(d/.165)))*garland_glow;
        } else if(normal_world.z<-.98) {
            ao *= mount_shadow(p.xy-vec2(-1.495,1.625),.855);
        } else if(normal_world.x<-.98) {
            ao *= mount_shadow(p.zy-vec2(.04,1.58),.964);
            float casing = length(max(vec2(abs(p.z+1.30)-.47,p.y-2.03),vec2(0.)));
            ao *= 1.-.24*soft_edge(casing,.018)-.084*soft_edge(casing,.086);
        } else if(normal_world.x>.98) {
            float trim = length(max(abs(p.zy-vec2(.12,1.60))-vec2(1.123,.77),vec2(0.)));
            ao *= 1.-.21*soft_edge(trim,.031)-.25*exp(-sq((abs(p.z-.12)-1.157)/.281));
        }
        ao *= 1.-.23*soft_edge(abs(p.y-.757),.022)-.17*soft_edge(abs(p.y-2.675),.036);
        // Shallow penumbra around the jamb, skirting and eaves.
        vec2 outside=vec2(abs(p.x-1.058)-.544,p.y-2.207);
        float frame=length(max(vec2(0.),outside));
        float rear=1.-smoothstep(-2.6,-2.57,p.z);
        ao*=1.-rear*(.226*soft_edge(frame,.018)+.07*soft_edge(frame,.086));
        // Filter wall shadows across the rounded top and descending arm.
        float arm = .515+.182*smoothstep(-.31,.32,p.z-sofa_center.y);
        vec2 back_gap = max(vec2(abs(p.x-sofa_center.x)-.5593,p.y-.68),vec2(0.));
        vec2 side_gap = max(vec2(abs(p.z-sofa_center.y)-.228,p.y-arm),vec2(0.));
        float behind = length(back_gap);
        float beside = length(side_gap);
        ao*=1.-smoothstep(2.56,2.6,p.z)*(.205*exp(-sq(behind/.207))+.104*exp(-sq(behind/.418)));
        ao*=1.-smoothstep(2.26,2.3,-p.x)*(.161*exp(-sq(beside/.18))+.095*exp(-sq(beside/.375)));
        float backing=length(max(vec2(abs(p.x-bed_center.x)-.73,p.y-1.052),vec2(0.)));
        ao*=1.-rear*(.23*soft_edge(backing,.074)+.14*soft_edge(backing,.31));
        ao*=1.-.19*soft_edge(abs(p.y-.085),.009);
        ao*=1.-.103*soft_edge(top,.027);
        float flood=exp(-sq((p.x+.77)/1.89)-sq((p.y-1.68)/1.78));
        diffuse+=vec3(.062,.045,.046)*rear*flood;
        diffuse+=max(.0,-n.x)*vec3(.142,.097,.069)*exp(-sq((p.z+1.1)/1.7)-sq((p.y-1.19)/1.52));
    }
    if(finish==1){
        vec2 desk = p.xz-desk_center;
        vec2 caster = p.xz-chair_center;
        float cabinet = length(max(abs(desk-vec2(.532,0.))-vec2(.202,.262),vec2(.0)));
        float table_leg = length(vec2(desk.x+.715,abs(desk.y)-.263));
        float table = length(max(abs(desk)-vec2(.65,.24),vec2(0.)));
        ao *= 1.-.24*soft_edge(table,.188)-.45*soft_edge(cabinet,.095)-.52*soft_edge(table_leg-.021,.028);
        ao *= 1.-.28*exp(-sq(length(caster)/.317));
        for(int i=0;i<5;i++){
            float a = (float(i)*.4+.1)*3.141593;
            vec2 ray = vec2(cos(a),sin(a));
            float tyre = length(p.xz-axles[i]);
            ao *= 1.-.51*soft_edge(tyre-.016,.019)-.29*soft_edge(line_dist(caster,ray*.316),.067);
        }
        if(chair_taken){
            if (train_shadow.z>0.) {
                float hem = length((p.xz-train_shadow.xy)/train_shadow.zw);
                ao *= 1.-.25*soft_edge(hem-.89,.27)-.18*exp(-sq(hem/1.20));
            }
            for(int i=0;i<2;i++){
                vec3 heel = shoe_points[2*i];
                vec3 toe = shoe_points[2*i+1];
                vec2 span = toe.xz-heel.xz;
                float u = clamp(dot(p.xz-heel.xz,span)/max(dot(span,span),.0001),0.,1.);
                float gap = max(0.,mix(heel.y,toe.y,u)-p.y);
                float radius = length(p.xz-heel.xz-u*span);
                ao *= 1.-.42*exp(-gap*26.)*soft_edge(radius-.035,.027+gap*.4);
                ao *= 1.-.21*exp(-gap*6.-sq(radius/(.103+.32*gap)));
            }
        }
        vec2 sofa_offset = abs(p.xz-sofa_center)/vec2(1.18,1.);
        float couch = length(max(sofa_offset-vec2(.586,.314),vec2(0.)));
        float leg = max(0.,length(sofa_offset-vec2(.563,.306))-.019);
        ao *= 1.-.46*exp(-sq(couch/.166))-.225*soft_edge(couch,.254);
        ao *= 1.-.75*soft_edge(leg,.016);
        vec2 offset=abs(p.xz-bed_center);
        float platform=length(max(offset-vec2(.71,1.04),vec2(0.)));
        float foot=length(max(abs(offset-vec2(.666,.953))-.022,vec2(0.)));
        float cover=length(max(abs(p.xz-bed_center-vec2(.0,.29))-vec2(.768,.8),vec2(.0)));
        ao*=1.-.47*soft_edge(platform,.118)-.19*soft_edge(cover,.26);
        ao*=1.-.72*soft_edge(foot,.023);
        float gap=min(dx,dz);
        ao*=1.-.39*soft_edge(gap-.014,.019)-.08*soft_edge(gap,.19);
        float inner = mix(.688,-.01,drawn);
        float dist_z = max(0.,max(abs(p.z-.12)-1.41,inner-abs(p.z-.12)));
        float fabric = length(vec2(max(0.,abs(p.x+2.161)-.04),dist_z));
        ao*=1.-.34*soft_edge(fabric,.076)-.21*soft_edge(fabric,.030);
        ao*=1.-.45*soft_edge(leaf_gap,.054)-.14*soft_edge(leaf_gap,.19);
        float track = length(vec2(p.x-2.39,max(0.,abs(p.z+1.315+pocket_travel)-.412)));
        ao*=1.-.45*soft_edge(track,.072);
        vec3 reflected=reflect(-v,n);
        float sky=pow(max(0.,dot(reflected,normalize(vec3(-.92,.53,-.48)))),9.);
        float grain_gloss=carpet?.025:clamp(1.21-rough,.19,.91);
        if (!carpet && normal_world.y>.95) {
            vec2 q = (p.xz-rug_area.xy)/rug_area.zw;
            float d = length(q)-1.-rug_scallop.y*cos(rug_scallop.x*atan(q.y,q.x+.00001));
            ao *= 1.-.34*soft_edge(d,.009)-.092*soft_edge(d,.041);
            vec2 bunny = p.xz-plush_centers.xy;
            vec2 star = p.xz-plush_centers.zw;
            vec2 paws = vec2(.976*bunny.x+.218*bunny.y,.976*bunny.y-.218*bunny.x);
            float toes = length(vec2(abs(paws.x)-.124,paws.y+.09));
            ao *= 1.-.35*soft_edge(length(bunny)-.094,.062)-.58*soft_edge(toes-.035,.02);
            ao *= 1.-.39*soft_edge(length(star*vec2(.68,1.))-.048,.066)
                    -.48*soft_edge(length(vec2(abs(star.x)-.098,star.y))-.019,.025);
        }
        albedo+=window_glow*.24*sky*grain_gloss*(1.-.82*drawn);
        vec3 spec = normalize(vec3(0.,2.557,.08)-p);
        float streak = pow(max(0.,dot(reflected,spec)),23.);
        albedo += vec3(.20,.147,.095)*roof_lamp*grain_gloss*streak;
        albedo+=vec3(.053,.04,.028)*pow(1.-max(.0,n.y*v.y),4.);
        albedo+=vec3(.3,.22,.15)*op*threshold*soft_edge(dz,.61);
    }
    if(finish==3 && p.x<2.2){
        float edge=min(min(p.y,2.127-p.y),min(abs(p.x-.595),abs(p.x-1.52)));
        ao*=1.-.24*soft_edge(edge,.019)*(1.-op);
        vec2 handle = vec2(dot(p.xz-hinge,rail)-.852,p.y-1.005);
        ao*=1.-.31*soft_edge(length(handle)-.025,.018);
        ao*=1.-.19*soft_edge(line_dist(handle+vec2(.006,.031),vec2(-.136,.0)),.024);
    }
    if((finish==2 || finish==3) && p.x>2.36 && p.x<2.42 && abs(p.z+1.30)<.40){
        float edge = min(.40-abs(p.z+1.30),1.96-p.y);
        ao *= 1.-.37*soft_edge(edge,.036);
        if(finish==2 && p.y>.126 && p.y<.694) {
            float bead = abs(mod(local_pos.z+.0195,.039)-.0195);
            ao *= 1.-.28*soft_edge(bead-.004,.005);
        }
    }
    float gloss=pow(max(0.,dot(n,normalize(v+l))),28.)*(1.-rough);
    vec3 final_color = albedo*diffuse*ao+vec3(.068,.065,.059)*gloss;
    if(finish==4){
        float edge = min(dx,dz);
        float bounce = .933 + .036*n.y - .024*n.x;
        if(n.y<-.5){
            bounce = .907+.058*exp(-.17*dot(p.xz,p.xz))-.072*soft_edge(edge,.22)-.061*soft_edge(edge,.026);
        }
        final_color=vec3(1.,.995,.983)*bounce;
        if(n.y<-.5){
            final_color = room_ambient_light(final_color,p,n);
            // Warm golden pools on the ceiling around the sakura chandelier and four corner flower lamps.
            float d_main = dot(p.xz-vec2(0.,.08),p.xz-vec2(0.,.08));
            float halo = .30*exp(-d_main/.34)+.16*exp(-d_main/1.85);
            halo += .24*exp(-dot(p.xz-vec2(-1.08,-1.24),p.xz-vec2(-1.08,-1.24))/.22);
            halo += .24*exp(-dot(p.xz-vec2(1.08,-1.24),p.xz-vec2(1.08,-1.24))/.22);
            halo += .24*exp(-dot(p.xz-vec2(1.08,1.36),p.xz-vec2(1.08,1.36))/.22);
            halo += .24*exp(-dot(p.xz-vec2(-1.08,1.36),p.xz-vec2(-1.08,1.36))/.22);
            float lamp_vis = roof_lamp*(1.-sky_day*.68);
            vec2 radial = p.xz-vec2(0.,.08);
            float lobe = .5+.5*cos(8.*atan(radial.y,radial.x+.00001));
            float corner = length(abs(p.xz-vec2(0.,.06))-vec2(1.08,1.30));
            float scallop = sqrt(d_main)-.296-.025*lobe;
            float occlusion = .27*soft_edge(abs(scallop),.021)+.23*soft_edge(abs(corner-.084),.02);
            float petal = lobe*exp(-sq((sqrt(d_main)-.42)/.19));
            final_color *= 1.-occlusion-.059*petal*lamp_vis;
            final_color += vec3(1.,.811,.596)*halo*lamp_vis*.66;
            final_color = 1.-.16*exp(-max(vec3(0.),final_color-.84)/.16)+min(vec3(0.),final_color-.84);
        }else{
            final_color *= mix(room_ambient,vec3(1.),.22*sky_day);
        }
    }
    if(finish==6 || finish==7){
        vec3 r=reflect(-v,n);
        float highlight=pow(max(0.,dot(r,normalize(vec3(-.62,.62,.56)))),10.);
        float strip=exp(-sq((r.y-.51)/.082))+.75*exp(-sq((r.x+.46)/.13));
        float rim=pow(1.-abs(dot(n,v)),3.);
        float metal=.51+.21*r.y+.67*strip+.49*rim+1.08*highlight;
        vec3 alloy=finish==6?vec3(.566,.414,.277):vec3(.87,.701,.443);
        final_color=alloy*metal+vec3(.077,.069,.061);
        final_color=room_ambient_light(final_color,p,n);
        if(p.y>2.28 && finish==7){
            final_color += vec3(1.,.86,.56)*(.14+.22*rim)*roof_lamp;
        }
    }
    if(finish==0 && dot(n,vec3(p.x,0.,p.z))>1.){
        final_color=albedo*(.82-.13*n.x+.085*n.z-.24*soft_edge(top,.28));
        final_color*=mix(room_ambient,vec3(1.),.18*sky_day);
    }
    if (finish==1 || (finish==0 && dot(n,vec3(p.x,0.,p.z))<0.)) {
        final_color = room_daylight(final_color,p,n);
    } else if(finish!=4 && finish!=6 && finish!=7 && !(finish==0 && dot(n,vec3(p.x,0.,p.z))>1.)) {
        final_color = room_daylight(final_color,p,n);
    }
    ALBEDO=display_color(clamp(final_color,vec3(.019),vec3(1.)));
}
