shader_type spatial;
render_mode unshaded;

// Lime, floor, oak, pearl enamel, blush, brass, lamps, roof, rug, velvet, dark.
uniform int finish;
uniform bool cabinet = false;
uniform int worn_pair = -1;
uniform bool occupied;
uniform float skirt_radius = 0.;
uniform float jump_clearance = 0.;
uniform vec3 feet[4];
uniform vec4 parked_left = vec4(0.);
uniform vec4 parked_right = vec4(0.);
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 pos;
varying vec3 local_pos;
varying vec3 world_normal;

void vertex() {
    local_pos = VERTEX;
    pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_normal = MODEL_NORMAL_MATRIX*NORMAL;
}

float sq(float x) { return x*x; }
float shadow(float d, float width) { return exp(-max(d,0.)/width); }

vec3 petals(vec2 p, float nap) {
    vec2 q = (p-vec2(3.90,-1.02))/vec2(1.138,.765);
    float a = atan(q.y,q.x);
    float r = length(q)/(1.+.027*cos(16.*a));
    vec3 base = mix(vec3(.996,.761,.793),vec3(.933,.537,.651),smoothstep(.803,.81,r));
    float binding = min(abs(r-.976),abs(r-.838));
    base = mix(base,vec3(1.,.925,.803),1.-smoothstep(.007,.010,binding));
    float sector = mod(a+PI/16.,PI/8.)-PI/16.;
    vec2 petal = length(q)*vec2(cos(sector),sin(sector))-vec2(.927,0.);
    float angle = atan(petal.y,petal.x);
    float bloom = 1.-smoothstep(.044,.048,length(petal)-.011*cos(5.*angle));
    base = mix(base,vec3(1.,.916,.847),bloom);
    base = mix(base,vec3(.993,.68,.28),1.-smoothstep(.009,.014,length(petal)));
    float loop = abs(r-.745-.022*cos(32.*a));
    base = mix(base,vec3(1.,.913,.817),.89*(1.-smoothstep(.003,.006,loop)));
    return base*(1.+.18*(nap-.48));
}

void fragment() {
    vec3 p = pos;
    vec3 n = normalize(world_normal);
    vec3 view = normalize(CAMERA_POSITION_WORLD-p);
    vec3 key = normalize(vec3(4.03,2.71,-.86)-p);
    float side = abs(p.z+.86);
    float depth = 1.74-side;
    float floor_dist = max(p.y,0.);
    float ceiling = max(0.,2.76-p.y);
    vec2 lamp = vec2(abs(p.z+.96)-.81,abs(p.y-1.58)-.263);
    float bulbs = exp(-11.*(dot(lamp,lamp)+sq(p.x-5.385)));
    float arch = length(vec2(p.z+.96,max(0.,p.y-1.705)))-.548;
    float halo = shadow(abs(arch),.083)*shadow(5.49-p.x,.11);
    float rim = pow(1.-clamp(abs(dot(n,view)),0.,1.),3.);
    float cos_l = max(0.,dot(n,key));
    float brightness = .872+.122*cos_l+.036*n.y-.035*n.z;
    vec3 light = vec3(1.,.974,.972)*brightness;
    light += vec3(.211,.139,.069)*(bulbs+halo);
    vec3 color = vec3(.995,.927,.839);
    float ao = 1.;
    if(finish<=2 || finish==8 || finish==9) {
        vec2 tc = UV;
        if(finish==8) tc = p.xz*1.9;
        if(finish==9) tc = (p.xz+p.y*vec2(.8,.56))*2.4;
        vec3 dye = texture(pigment,tc).rgb;
        if(!OUTPUT_IS_SRGB) dye = pow(dye,vec3(.454545));
        float y = dot(dye,vec3(.27,.58,.15));
        if(finish==0) {
            color = vec3(.989,.837,.821)+.38*(y-.74);
            if(p.x<2.5 && p.y<.74) color = vec3(.991,.904,.811);
            if(p.x<2.5) {
                float surround = length(max(vec2(abs(p.z+1.30)-.47,p.y-2.03),vec2(0.)));
                ao *= 1.-.21*shadow(surround,.035)-.14*shadow(abs(p.y-.74),.027);
                color += .013*cos(p.z*119.);
            }
            if(p.x>5.58 || p.z< -2.61 || p.z>.89) color = vec3(.91,.883,.837)+.45*(y-.74);
        } else if(finish==1) {
            color = vec3(.765,.626,.479)+vec3(1.,.96,.85)*(y-.382)+.23*(dye-vec3(.519,.388,.257));
            vec2 q = (p.xz-vec2(3.90,-1.02))/vec2(1.138,.765);
            float rug = length(q)/(1.+.027*cos(16.*atan(q.y,q.x)));
            ao *= 1.-.32*shadow(rug-.993,.043);
            color += .051*rim;
        } else if(finish==2) {
            color = vec3(.875,.693,.544)+vec3(.61,.57,.50)*(y-.525);
        } else if(finish==8) {
            color = petals(p.xz,y);
        } else {
            vec2 local = p.xz-vec2(4.65,-.10);
            float pleat = .5+.5*cos(20.*atan(local.y,local.x));
            color = vec3(.997,.587,.708)*(.95+.21*(y-.46)-.18*pow(pleat,6.)*(1.-n.y));
            color += vec3(.21,.115,.089)*rim;
            ao *= 1.-.28*shadow(abs(p.y-.312),.017)-.19*shadow(length(local),.045);
        }
    } else if(finish==4) {
        color = vec3(.985,.687,.732);
        if(p.x>5.52) {
            float joint = abs(mod(p.z+.86,.048)-.024);
            ao *= 1.-.16*shadow(joint,.006);
            ao *= 1.-.22*shadow(arch-.049,.035);
        }
    } else if(finish==5) {
        vec3 r = reflect(-view,n);
        float glow = exp(-sq((r.y-.41)/.183))+.64*exp(-sq((r.y+.33)/.054));
        float metal = .663+.261*r.y+.521*glow+.416*rim+.66*pow(max(0.,dot(key,r)),25.);
        color = vec3(.965,.695,.395)*metal+vec3(.084,.061,.052);
    } else if(finish==7) {
        color = vec3(.999,.985,.963);
        light = vec3(.949,.943,.941)+.074*shadow(length(p.xz-vec2(4.03,-.86)),.9);
    } else if(finish==10) {
        color = vec3(.32,.184,.155);
    }
    if(finish==1 || finish==8 || finish==7) {
        ao *= 1.-.34*shadow(depth-.598,.075)-.124*shadow(depth-.595,.259);
        float jamb = length(vec2(p.x-2.48,max(0.,.344-abs(p.z+1.3))));
        ao *= 1.-.43*shadow(min(jamb,5.535-p.x),.104);
        float seat = length(p.xz-vec2(4.65,-.10));
        if(finish!=7) ao *= 1.-.55*shadow(seat-.24,.039)-.252*shadow(seat-.246,.167);
    } else {
        ao *= 1.-.27*shadow(floor_dist,.065)-.165*shadow(ceiling,.113);
        if(side<1.134 && p.x>5.52) ao *= 1.-.317*shadow(1.134-side,.082);
    }
    if(cabinet && finish!=5) {
        // Keep the paint and the short shadows under the trim with each
        // swinging panel. Interior strip lighting stops behind the wood.
        vec2 q = vec2(abs(local_pos.x),local_pos.y);
        float gloss = pow(max(0.,dot(n,normalize(key+view))),24.);
        light += vec3(.085,.076,.071)*gloss;
        float grain = .006*sin(287.*q.x+.58*sin(8.*q.y))+.004*cos(491.*q.x+3.*q.y);
        color += grain;
        if(local_pos.z>0. && local_pos.z<.0185) {
            float border = max(length(vec2(q.x-.2385,max(q.y-.402,0.))),-.400-q.y);
            float pull = length(vec2(q.x-.428,max(abs(q.y+.008)-.082,0.)));
            ao *= 1.-.18*shadow(pull-.006,.014);
            ao *= 1.-.18*shadow(length(q-vec2(.2385,.4))-.030,.012);
            ao *= 1.-.16*shadow(abs(border-.198),.006)-.12*shadow(abs(border-.182),.005);
            if(finish==4) color += vec3(.032,.046,.044)*smoothstep(-.6,.5,q.y);
        }
    }
    // Each heel and forefoot has its own clearance as the sole rolls off
    // the rug. The shadow continues across the boards to the threshold.
    if (occupied && (finish==1 || finish==8) && n.y>.6) {
        vec2 center = .5*(feet[0].xz+feet[2].xz);
        float contact = exp(-jump_clearance*19.);
        float body = length(p.xz-center);
        if (skirt_radius>0.) {
            ao *= 1.-(.12+.17*contact)*(1.-smoothstep(skirt_radius*.45,skirt_radius+.15,body));
        }
        ao *= 1.-(.12+.09*contact)*exp(-sq(body/(.31+.32*jump_clearance)));
        for (int i=0;i<4;i+=2) {
            vec2 axis = feet[i+1].xz-feet[i].xz;
            vec2 offset = p.xz-feet[i].xz;
            float along = clamp(dot(offset,axis)/max(.001,dot(axis,axis)),0.,1.);
            float lift = max(0.,mix(feet[i].y,feet[i+1].y,along)-p.y-.003);
            float gap = length(offset-along*axis);
            ao *= 1.-.50*exp(-lift*32.)*shadow(gap-.039,.013+.38*lift)
                    -.22*exp(-lift*7.)*shadow(gap-.011,.083+.25*lift);
            vec4 shoe = i==0 ? parked_left : parked_right;
            if (shoe.x>0.) {
                vec2 lengthwise = shoe.zw-shoe.xy;
                vec2 delta = p.xz-shoe.xy;
                float sole = clamp(dot(delta,lengthwise)/max(.001,dot(lengthwise,lengthwise)),0.,1.);
                float dist = length(delta-sole*lengthwise);
                float separate = smoothstep(.01,.125,length(shoe.xy-feet[i].xz)+lift);
                ao *= 1.-separate*(.39*shadow(dist-.046,.017)+.16*shadow(dist-.032,.058));
            }
        }
    }
    // Recessed shelf lighting, contact at each cleat and under the crown.
    if(!cabinet && depth<.649 && p.x>2.51 && p.x<5.557 && p.y>0. && p.y<2.6) {
        float end = .485-abs(mod(p.x-3.545,.97)-.485);
        float recess = 1.-smoothstep(.39,.592,depth);
        float seam = min(abs(p.y-.42),abs(p.y-2.011));
        bool tower = (p.z<-.86 && p.x<3.545) || (p.z>-.86 && p.x>4.515);
        float next = 2.011-p.y;
        if(tower && p.z<-.86) {
            if(n.y>.9 && (abs(p.y-.4365)<.001 || abs(p.y-.165)<.001)) {
                vec2 q = vec2(abs(mod(p.x-3.06+.1465,.293)-.1465)-.062,p.z+2.191);
                float sole = length(vec2(q.x,max(0.,abs(q.y)-.072)));
                int pair = int(round((p.x-3.06)/.293))+1+(p.y<.4 ? 3 : 0);
                if(pair!=worn_pair) ao *= 1.-.35*shadow(sole-.041,.011)-.14*shadow(sole-.043,.038);
            }
            if(p.y<1.365) next = 1.365-p.y;
            if(p.y<.735) next = .735-p.y;
            seam = min(seam,min(abs(p.y-.735),abs(p.y-1.365)));
        } else if(tower && p.y>=.44 && p.y<1.68) {
            float shelf = .735+.315*clamp(ceil((p.y-.735)/.315),0.,3.);
            next = shelf-p.y;
            seam = min(seam,min(abs(next),abs(next-.315)));
        }
        if(tower && p.z>-.86) seam = min(seam,abs(p.y-1.68));
        float joint = min(min(seam,abs(p.y-.165)),abs(p.y-2.427));
        float directed = smoothstep(.0,.03,next)*exp(-max(0.,next)*2.7);
        float spill = (.7+.3*smoothstep(.02,.23,end))*directed;
        light += vec3(.334,.253,.107)*spill*(.16+.84*recess);
        float shelves = shadow(joint-.016,.042)*(1.-abs(n.y));
        float dividers = shadow(end-.02,.052)*(1.-abs(n.x));
        float back = shadow(depth-.036,.036)*(1.-abs(n.z));
        ao *= 1.-recess*(.135+.285*shelves+.254*dividers+.19*back);
        if(p.y<.105) ao *= .74;
    }
    vec3 result = color*light*max(ao,.24);
    if(finish==6) result = mix(vec3(1.,.989,.873),vec3(1.,.837,.627),rim);
    if(finish==7 && n.y>0.) result = vec3(.999,.995,.983);
    result = clamp(result,vec3(.012),vec3(1.));
    ALBEDO = OUTPUT_IS_SRGB ? result : pow(result,vec3(2.2));
}
