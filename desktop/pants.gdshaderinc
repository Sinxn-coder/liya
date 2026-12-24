// Original embroidery drawn in panel space so the stitches move with
// the fabric. Sizes on the leg are specified in metres.
const vec3 IVORY = vec3(1.,.982,.925);
const vec3 COCOA = vec3(.38,.202,.256);
const vec3 ROSE = vec3(.996,.54,.667);
const vec3 HONEY = vec3(1.,.857,.479);

float oval(vec2 p,vec2 extent) {
    return (length(p/extent)-1.)*min(extent.x,extent.y);
}

float star(vec2 p) {
    float a = atan(p.x,p.y+.00001);
    return length(p)-(.76+.21*cos(5.*a));
}

float heart(vec2 p) {
    p.x = abs(p.x);
    p.y -= .93*sqrt(p.x+.004)-.36;
    return length(p)-.81;
}

vec3 patch(vec3 cloth,vec2 p,float aa,int style) {
    vec2 q = vec2(abs(p.x),p.y);
    if (style==8) {
        float moon = max(length(p)-.88,.77-length(p-vec2(.30,.344)));
        cloth = mix(cloth,IVORY,inside_edge(moon-.068,aa));
        cloth = mix(cloth,HONEY,inside_edge(moon,aa));
        float eye = abs(length(p+vec2(.494,.137))-.118)-.034;
        cloth = mix(cloth,COCOA,inside_edge(max(eye,p.y+.155),aa));
        return mix(cloth,IVORY,inside_edge(star((p-vec2(.407,.32))/.386)*.386,aa));
    }
    bool kitty = style==7;
    vec2 ear = q-vec2(.382,.427);
    ear.x -= .197*ear.y;
    float outer = kitty ? max(abs(ear.x)+.32*ear.y-.237,max(ear.y-.369,-ear.y-.22))
                        : oval(ear,vec2(.207,.469));
    float inner = kitty ? max(abs(ear.x)+.32*ear.y-.139,max(ear.y-.218,-ear.y-.14))
                        : oval(ear,vec2(.095,.334));
    float face = oval(p+vec2(0.,.11),vec2(.776,.595));
    float badge = min(face,outer);
    cloth = mix(cloth,COCOA,inside_edge(badge-.046,aa));
    cloth = mix(cloth,IVORY,inside_edge(badge,aa));
    cloth = mix(cloth,ROSE,inside_edge(max(inner,-face),aa));
    if (kitty) {
        float spot = oval(p-vec2(-.535,.325),vec2(.431,.332));
        cloth = mix(cloth,vec3(.99,.706,.407),inside_edge(max(spot,badge),aa));
        float whisker = abs(abs(q.y+.24)-.075-.18*(q.x-.72))-.019;
        cloth = mix(cloth,COCOA,inside_edge(max(whisker,abs(q.x-.794)-.146),aa));
    }
    float cheek = oval(q-vec2(.493,-.266),vec2(.134,.077));
    cloth = mix(cloth,ROSE,inside_edge(cheek,aa));
    float eye = oval(q-vec2(.31,-.107),vec2(.063,.087));
    float lip = max(abs(length(q-vec2(.084,-.239))-.087)-.024,p.y+.254);
    float nose = oval(p+vec2(0.,.203),vec2(.063,.045));
    cloth = mix(cloth,COCOA,inside_edge(min(eye,min(lip,nose)),aa));
    vec2 bow = vec2(abs(p.x-.529),p.y-.374);
    float ribbon = max(abs(bow.x-.129)-.113,abs(bow.y)-.046-.393*bow.x);
    cloth = mix(cloth,vec3(.936,.245,.433),inside_edge(ribbon,aa));
    return mix(cloth,HONEY,inside_edge(length(bow)-.078,aa));
}

vec3 pants_print(int style,vec3 base,vec2 uv,vec2 cut,vec3 roll,bool folded) {
    bool panel = uv.y<-.5;
    // The print on a folded cuff remains readable at shelf distance.
    if (folded) {
        vec2 paper = vec2(roll.x,(roll.z>.078 ? roll.y : -roll.z*.59));
        vec2 p = paper/.032;
        float aa = clamp(length(fwidth(p))*.48,.009,.16);
        vec3 band = mix(base,IVORY,.76*inside_edge(abs(abs(roll.x)-.074)-.003,aa*.032));
        return patch(band,p,aa,style);
    }
    if (!panel) {
        return base;
    }
    float angle = uv.x;
    float y = cut.y;
    float hem = style==6 ? .144 : (style==7 ? .118 : .132);
    float h = y-hem;
    vec2 s = vec2(angle*.07,y);
    float aa = clamp(length(fwidth(s))*.48,.00028,.006);
    float side = abs(angle-1.5708)*.071;
    float facing = 1.-smoothstep(.706,.758,y);
    vec3 ink = base;
    if (style==6) {
        // Double racing stripe, little woven hearts and a rib-knit cuff.
        float stripe = abs(side-.0068)-.0026;
        ink = mix(ink,IVORY,.85*inside_edge(stripe,aa));
        float rib = .935+.044*cos(63.*angle)*(1.-smoothstep(.012,.046,fwidth(angle)));
        ink = mix(ink,mix(base,IVORY,.52)*rib,inside_edge(h-.043,aa));
        vec2 dot_pos = vec2(s.x-.004*sin(29.*y),mod(y-.520,.069)-.0345);
        if (cut.x<0. && y>.524 && y<.723) {
            ink = mix(ink,IVORY,inside_edge(heart(dot_pos/.014)*.014,aa));
        }
    } else if (style==7) {
        // Washed twill with a turned-up hem and two rows of topstitching.
        ink = mix(ink,IVORY,.147*exp(-angle*angle*1.92));
        ink *= 1.-.119*inside_edge(side-.004,aa);
        float thread = abs(side-.006)-.00087;
        ink = mix(ink,HONEY,.77*inside_edge(thread,aa)*smoothstep(-.6,.24,sin(y*680.)));
        ink = mix(ink,mix(base,IVORY,.54),inside_edge(h-.031,aa));
        ink = mix(ink,IVORY,inside_edge(abs(h-.026)-.0018,aa));
        vec2 paw = (s-vec2(.008,.398))/.024;
        paw.x += .32*paw.y;
        float beans = min(length(vec2(abs(paw.x)-.56,paw.y-.32)),length(paw-vec2(.0,.68)));
        float toe = min(beans-.215,oval(paw+vec2(0.,.299),vec2(.55,.455)));
        if (cut.x>0.) ink = mix(ink,IVORY,inside_edge(toe*.024,aa));
    } else {
        // Staggered constellations and pale piping along the bottom band.
        vec2 place = vec2(s.x+.042*mod(floor(y/.087),2.),s.y);
        vec2 cell = mod(place,.087)-.0435;
        float little = star(cell/.012)*.012;
        float spark = length(abs(cell)-vec2(.03,.028))-.0022;
        ink = mix(ink,IVORY,.87*inside_edge(min(little,spark),aa));
        ink = mix(ink,mix(base,IVORY,.46),inside_edge(h-.032,aa));
        ink = mix(ink,IVORY,inside_edge(min(abs(h-.032),abs(h-.008))-.002,aa));
    }
    if ((cut.x>0.)==(style!=7)) {
        vec2 mark = (s-vec2(.002,.621))/.066;
        ink = patch(ink,mark,aa/.066,style);
    }
    return mix(base,ink,facing);
}
