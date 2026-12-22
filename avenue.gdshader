shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// The entire archive shares one opaque material. The last vertex byte identifies a surface.
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D displays : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D aggregate : filter_linear_mipmap, repeat_enable;
uniform float wet : hint_range(0.0,1.0) = 0.0;
uniform bool mobile = false;
varying vec3 pt;
varying vec3 norm;
varying vec3 base;
varying flat int surface;

void vertex() {
    pt=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    surface=int(floor(COLOR.a*255.0+.5));
    // Stored as perceptual bytes rather than quantising dark colours after linearisation.
    base=COLOR.rgb * (COLOR.rgb * (.305306011 * COLOR.rgb + .682171111) + .012522878);
}

float edges(float x,float t) {
    float a=fract(x);
    float width=max(.0001,fwidth(x));
    float near_line=1.-smoothstep(t,t+min(.24,.6*width),min(a,1.-a));
    return near_line*(1.-smoothstep(.19,.97,width));
}

float tiles(vec2 p,vec2 thickness) {
    return max(edges(p.x,thickness.x), edges(p.y,thickness.y));
}

float sky_band(vec2 dir) {
    return smoothstep(-.29,.27,dir.y + .045*sin(dir.x*17.0));
}

void fragment() {
    int i=surface;
    vec3 color=base;
    vec3 light=vec3(0.);
    float m=0.,rough=.84, spec=.33;
    vec3 eye=normalize(CAMERA_POSITION_WORLD-pt);
    vec3 n=normalize(norm);
    float glancing=pow(1.-max(0.,dot(eye,n)),3.);
    vec2 map=abs(n.y)>.65 ? pt.xz:vec2(abs(n.z)>.65 ? pt.x:pt.z,pt.y);
    if (i>=40 && i<=45) {
        // Restore the visual phase of the original fictional traffic scene. No gameplay timer.
        int id=i-40, phase=id/3, band=id%3;
        float seconds=mod(TIME,55.);
        int on= phase==0 ? (seconds<27. ? 2 : (seconds<30. ? 1:0))
                         : (seconds>=32. && seconds<50. ? 2 : (seconds>=50. && seconds<53. ? 1:0));
        vec3 hue=band==0 ? vec3(1.,.014,.009) : (band==1 ? vec3(1.,.449,.007) : vec3(.012,1.,.44));
        float mask=texture(signs,UV).g;
        color=vec3(.014,.019,.023)+mask*hue*(on==band?.48:.024);
        light=(on==band?4.1:.006)*mask*hue;
        rough=.31;
    } else if (i==9) {
        light=color*1.61;
        rough=.32;
    } else if (i==10 || i==11 || i==13 || i==18) {
        color*=texture(signs,UV).rgb;
        float white=smoothstep(.29,.82,min(color.b,color.r));
        if (i==11)light=color*(.088+white*.59);
        if (i==13)light=color*.227;
        if (i==18)light=color*.048;
        rough=(i==18?.52:.417)+.1*(1.-glancing);
        color*=.967+.033*glancing;
        spec=.19;
    } else if(i==82 || i==83 || i==88) {
        // Individual ceramic bays. The local UV spans an integral number of rooms.
        // Keep the grille and sill anti-aliased, with no extra translucent passes.
        vec2 q=fract(UV);
        vec2 panel=floor(UV);
        vec2 salt=floor(vec2(base.g*367.,base.r*244.));
        vec4 room=textureLod(aggregate,panel*.1681+salt*.03961,0.);
        vec4 grit=texture(aggregate,map*.416);
        float wall=tiles(map*vec2(7.68,10.93),vec2(.013,.022));
        float streak=smoothstep(.458,.861,grit.b)*(1.-smoothstep(.0,.622,q.y));
        vec3 tile=color*(.814+.372*grit.r-.201*wall-.211*streak);
        tile*=1.-.162*edges(UV.y,.016);
        float y=q.y;
        vec2 half_size=i==88?vec2(.376,.296):(i==82?vec2(.311,.274):vec2(.284,.296));
        vec2 d=abs(q-vec2(.5,.465))-half_size;
        float edge=max(d.x,d.y);
        float aa=clamp(max(fwidth(UV.x),fwidth(UV.y)),.001,.048);
        float relief=1.-smoothstep(.026-aa,.026+aa,edge);
        float pane=1.-smoothstep(-.012-aa,-.012+aa,edge);
        float sun=smoothstep(-.33,.52,reflect(-eye,n).y);
        vec3 glass=mix(vec3(.021,.033,.039),vec3(.128,.191,.246),sun);
        float jamb=edges(UV.x*2.,.014);
        float transom=edges((UV.y-.338),.009);
        float joinery=max(jamb,transom);
        float r=room.r*.614+room.g*.386;
        float curtain=step(.486,room.a+.438*r)*step(q.x,.344+.583*room.g);
        float folds=.71+.289*abs(fract(q.x*12.)-.51);
        vec3 linen=mix(vec3(.193,.154,.127),vec3(.107,.162,.186),room.g);
        glass=mix(glass*(.747+.475*room.g),linen*folds,curtain*.763);
        glass+=vec3(.058,.052,.045)*glancing;
        float slat=step(.491,room.b)*(1.-smoothstep(.32,.65+.22*room.a,y));
        glass=mix(glass,vec3(.143,.144,.125)*(.64+.37*r-.385*edges(UV.y*29.,.072)),slat*.736);
        float cage=i==88?0.:max(edges(UV.x*19.,.051),edges((UV.y-.19)*8.,.024));
        cage*=step(.362,room.g);
        vec3 metal=mix(vec3(.044,.048,.047),vec3(.231,.211,.174),room.b);
        glass=mix(glass,vec3(.031,.039,.043),joinery);
        glass=mix(glass,metal,cage*.812);
        vec3 reveal=mix(vec3(.121,.098,.076),tile*.751,smoothstep(.42,.67,q.y));
        color=mix(tile,reveal,relief);
        color=mix(color,glass,pane);
        float lintel=1.-smoothstep(.0,.134,q.y);
        color*=1.-.247*lintel;
        float warm=smoothstep(.594,.658,r)*pane*(1.-joinery)*(1.-cage*.931);
        light=vec3(.108,.071,.034)*warm;
        rough=mix(.695,.288,pane);spec=mix(.156,.366,pane);
    } else if(i==84) {
        // Grey roll tiles along the true ridge and shallow lapped rows down the pitch.
        float u=fract(UV.x),v=fract(UV.y);
        float lobe=smoothstep(.32,.41,u)*(1.-smoothstep(.654,.76,u));
        float lip=edges(UV.y,.032);
        float ridge=edges(UV.x+.255,.043);
        float grain=texture(aggregate,pt.xz*.471).r;
        float stagger=.72+.22*grain+.126*v;
        color*=stagger*(1.+.326*lobe-.288*lip-.182*ridge);
        rough=.691-wet*.226;spec=.221+.194*lobe;
    } else if(i==85) {
        // Weathered green-grey brickwork. Project the coursing parallel to each wall.
        vec3 facing=normalize(vec3(n.z,.0001,-n.x));
        vec2 block=vec2(dot(pt,facing)*3.871,pt.y*14.25);
        block.x+=.5*mod(floor(block.y),2.);
        vec4 stone=texture(aggregate,map*.348);
        float mortar=tiles(block,vec2(.018,.043));
        float tone=textureLod(aggregate,floor(block)*vec2(.225,.074),0.).g;
        float damp=smoothstep(.31,.71,stone.b)*max(.11,1.-smoothstep(.0,1.92,pt.y));
        color*=.713+.317*stone.r+.231*tone-.234*damp;
        color=mix(color,vec3(.189,.173,.146),mortar*.421);
        rough=.823-wet*.142;spec=.132;
    } else if(i==86) {
        // Recessed carved window, interlocking lozenges and continuous fret borders.
        vec2 a=abs(UV-.5);
        float inner=1.-smoothstep(.395,.402,max(a.x,a.y));
        vec2 v=UV*vec2(5.,5.);
        float cell=max(edges(v.x+v.y,.078),edges(v.x-v.y,.078));
        float frame=max(edges(UV.x*2.,.017),edges(UV.y*2.,.017));
        float cut=inner*(1.-max(frame,cell));
        color=mix(color,vec3(.018,.013,.011),cut);
        rough=.781;spec=.147;
    } else if(i==87) {
        // Long granite flagstones with staggered end joints.
        vec2 p=UV;
        p.x+=.5*mod(floor(p.y),2.);
        vec4 grain=texture(aggregate,pt.xz*.943);
        float cut=tiles(p,vec2(.006,.021));
        float block=textureLod(aggregate,floor(p)*vec2(.073,.052),0.).g;
        color*=.793+.23*grain.r+.226*block-.379*cut-.148*grain.a;
        color*=1.-.19*wet;rough=.832-.429*wet;spec=.203;
    } else if(i==91) {
        // The grass runs in broad alternating mowing passes. Keep the stripe
        // boundary continuous across every triangle of the surveyed ellipse.
        vec2 grass=pt.xz-vec2(-1232.38878,39.85916);
        float lane=(grass.x+grass.y)*.70710678/14.;
        float swath=smoothstep(-.037,.037,sin(lane*3.14159265));
        vec4 ground=texture(aggregate,grass*.139);
        vec4 blade=texture(aggregate,grass*vec2(1.31,.876));
        float tone=.617+.316*ground.r+.139*ground.g+.313*blade.r+.241*blade.b-.149*blade.a;
        color*=vec3(1.2,1.03,.782)*tone*(.878+.185*swath);
        color*=1.-wet*.162;
        rough=.858-.236*wet;spec=.143;
    } else if(i==92) {
        // The stand cladding follows the two shells. Rain darkens recesses.
        vec2 rel=pt.xz-vec2(-1232.38878,39.85916);
        bool top=abs(norm.y)>.616;
        vec2 at=vec2(atan(rel.y,rel.x)*87.217,length(rel));
        if(!top)at.y=pt.y;
        vec4 zinc=texture(aggregate,at*vec2(.281,.349));
        float seam=tiles(at*vec2(.83,top?.254:1.64),vec2(.009,.017));
        color*=.883+.162*zinc.r+.083*zinc.g-.241*seam-.124*zinc.a;
        color*=1.-wet*.091;
        rough=.526-.298*wet;m=.147;spec=.294;
    } else if(i==93) {
        vec4 clay=texture(aggregate,pt.xz*.754);
        vec4 grain=texture(aggregate,pt.xz*2.847);
        color*=.637+.373*clay.g+.253*clay.r+.321*grain.r-.214*grain.a;
        color*=1.-wet*.267;
        rough=.928-.418*wet;spec=.216;
    } else if(i==90) {
        // Red stretcher bond at the south mouth of the Tiaozhan underpass.
        vec2 cell=pt.xz*vec2(4.67,9.259);
        cell.x+=.5*mod(floor(cell.y),2.);
        float joint=tiles(cell,vec2(.017,.028));
        vec4 sand=texture(aggregate,pt.xz*.847);
        float hue=textureLod(aggregate,floor(cell)*vec2(.0537,.02133),0.).g;
        float stain=.768+.288*sand.r+.225*hue-.196*sand.a;
        color*=stain*(1.-.21*wet);
        color=mix(color,vec3(.163,.114,.091),.59*joint);
        rough=.824-.351*wet+.081*joint;spec=.198;
    } else if(i==89) {
        // Grey terrazzo jamb, slightly polished where the lower wall is cleaned.
        vec4 sand=texture(aggregate,map*.866);
        color*=.791+.302*sand.r+.19*sand.g-.168*sand.a;
        color*=1.-.267*tiles(map*vec2(2.39,3.41),vec2(.008,.011));
        rough=.537-.139*wet;spec=.302;
    } else if(i>=29 && i<=33) {
        // UV counts calibrated window bays and floor intervals, not global texture repeats.
        vec2 q=fract(UV);
        vec2 panel=floor(UV);
        float edge=max(abs(q.x-.5)*2.,abs(q.y-.5)*2.);
        vec4 room=texture(aggregate,(panel+floor(pt.xz*.025))*vec2(.0583,.0731));
        vec4 stain=texture(aggregate,map*.24);
        vec3 wall=base*(.88+.28*stain.r+.09*(stain.g-.5));
        float vertical=edges(UV.x,.009);
        float horizontal=edges(UV.y,.014);
        float y=q.y;
        float shade=1.-smoothstep(.0,.23,y);
        vec2 w=i==30?vec2(.949,.857):(i==31?vec2(.667,.61):(i==32?vec2(.788,.63):vec2(.676,.546)));
        vec2 d=abs((q-vec2(.5,.46))*2.)-w;
        float aa=clamp(max(fwidth(UV.x),fwidth(UV.y)),.001,.072);
        float k=max(d.x,d.y);
        float pane=1.-smoothstep(-.021-aa,-.021+aa,k);
        float relief=1.-smoothstep(.028-aa,.028+aa,k);
        float post=max(edges(q.x*2.,.016),edges((y-.306)*1.33,.014));
        if(i==30)post=max(edges(q.x*3.,.016),edges((y-.269)*1.25,.012));
        vec3 view=reflect(-eye,n);
        float sky=clamp(view.y*.621+.452,0.,1.);
        vec3 window=mix(vec3(.019,.031,.04),vec3(.126,.179,.209),sky);
        window*=.55+room.r;
        window+=vec3(.11,.119,.097)*glancing;
        float valance=(1.-smoothstep(.26,.33,y))*step(.52,room.b);
        window+=valance*vec3(.061,.054,.033);
        window*=.73+.27*smoothstep(-.02,.08,-d.y);
        float inside=(1.-post)*pane;
        color=wall*(1.-vertical*.202-horizontal*.356-shade*.219);
        color*=1.-smoothstep(.55,.754,stain.b)*shade*.326;
        color=mix(color,vec3(.119,.126,.128),relief);
        color=mix(color,window,inside);
        light=vec3(.149,.103,.047)*inside*smoothstep(.685,.782,room.g);
        rough=mix(.761,.287,inside);
        spec=mix(.19,.399,inside);
    } else if (i==1) {
        m=.56;
        rough=.429-.123*wet;
        spec=.46;
    } else if (i==27) {
        light=color*.244;
        m=.125;
        rough=.355;
    } else if (i==19 || i==20 || i==34 || i==35 || (i>=46 && i<=57)) {
        // Ray through the front pane to a shallow opaque display case. Choose the closest
        // return wall, ceiling or counter, so the contents never slide past the jambs.
        int variant=i>=46 ? i-46 : (i>=34 ? i-28 : i-19);
        vec2 offset=vec2(float(variant%4)*512.,float(variant/4)*341.);
        float incidence=max(.129,dot(eye,n));
        vec3 right=cross(vec3(0.,1.,0.),n);
        vec2 ray=vec2(-dot(eye,right)*.184,eye.y*.283)/incidence;
        vec2 limit=(step(vec2(0.),ray)-UV)/(ray+vec2(.00001));
        vec2 t=abs(limit);
        float depth=clamp(min(t.x,t.y),0.,1.);
        vec2 uv=clamp(UV+ray*depth,vec2(.001),vec2(.999));
        vec2 section=vec2(499.,328.)/vec2(2048.,1024.);
        vec2 tex=(offset+vec2(6.5)+vec2(499.,328.)*uv)/vec2(2048.,1024.);
        vec3 display=textureGrad(displays,tex,section*dFdx(UV+ray),section*dFdy(UV+ray)).rgb;
        vec3 ret=mix(vec3(.056,.044,.036),base*.338,.583);
        float floor_hit=step(t.y,t.x)*step(.5,uv.y);
        vec2 side=vec2(depth,uv.y+uv.x);
        float panel=tiles(side*vec2(4.,5.),vec2(.016,.006));
        ret*=.79+.36*depth-.164*panel;
        ret=mix(ret,vec3(.112,.093,.071)*(1.-.252*panel),floor_hit);
        float back=smoothstep(.959,1.,depth);
        vec3 behind=mix(ret,display,back);
        float border=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
        behind*=.632+.357*smoothstep(.0,.049,border);
        vec3 r=reflect(-eye,n);
        vec2 sky=vec2(dot(r,right),r.y);
        vec4 grain=texture(aggregate,sky*vec2(.733,1.31)+pt.xz*.014);
        vec3 opposite=mix(vec3(.025,.041,.037),vec3(.231,.323,.359),sky_band(sky));
        opposite*=.38+grain.r*.809;
        float dust=texture(aggregate,map*.35).a;
        float refl=.102+.44*glancing+.071*dust;
        color=mix(behind,opposite,refl);
        float peak=smoothstep(.188,.71,max(max(display.r,display.g),display.b));
        light=behind*(.281+peak*.586*back)*(1.-refl)+opposite*(.05+refl*.123);
        rough=.211+wet*.069+.103*dust;spec=.424;m=.06;
    } else if (i==3 || i==12 || i==94) {
        // Opaque glass approximates stair and shop-window depth without transparent sorting.
        float z=max(.24,dot(eye,n));
        vec3 side=cross(vec3(0.,1.,0.),n);
        vec2 look=vec2(dot(eye,side),-eye.y);
        vec2 uv=UV-look*.114/z;
        vec3 reflection=reflect(-eye,n);
        vec2 sky=vec2(dot(reflection,side),reflection.y);
        float fres=.071+.476*glancing;
        float canopy=texture(aggregate,sky*vec2(.78,1.39)+map*.0178).r;
        vec3 upper=mix(vec3(.031,.055,.05),vec3(.326,.435,.512),sky_band(sky));
        upper*=.47+canopy;
        vec3 behind=base*(.31+uv.y*.36);
        if(i==94){
            float theta=atan(pt.z-39.85916,pt.x+1232.38878);
            float bay=theta*28.4;
            vec2 roomUV=vec2(bay,pt.y*.39)-look*.167/z;
            vec4 tint=texture(aggregate,roomUV*vec2(.19,.117));
            float blind=smoothstep(.035,.18,fract(roomUV.x))*(1.-smoothstep(.79,.966,fract(roomUV.x)));
            float trim=edges(roomUV.y*8.91,.076);
            behind*=vec3(.82,1.05,1.04)*(.55+.39*tint.g+.47*blind-.39*trim);
            behind+=vec3(.151,.137,.107)*(.12+.12*tint.g)*blind;
            fres+=.026;
        }
        color=mix(behind,upper,fres);
        light+=upper*(.041+fres*.159);
        rough=.197+.098*wet;
        m=.11;spec=.48;
    } else if (i==28) {
        vec2 uv=UV;
        float edge=smoothstep(.05,.44,abs(uv.x-.47));
        float under=smoothstep(.29,.315,uv.y+uv.x*.583);
        float step_rise=fract(uv.y*14.);
        float step_face=smoothstep(.52,.538,uv.y)*smoothstep(.0,.4,uv.x);
        color=base*(.08+edge*.47+(1.-under)*2.1+step_rise*step_face*.26);
        light=vec3(.0026,.002,.0019);
        rough=.85;
    } else if(i>=61 && i<=64) {
        // A continuous architectural panel in local bay/storey coordinates. Window perforation
        // and frame layout stay stable with camera motion and across sloping streets.
        vec2 cell=floor(UV), q=fract(UV);
        vec4 room=texture(aggregate,cell*vec2(.10773,.09217)+vec2(.04713,.3176));
        vec4 wall=texture(aggregate,map*vec2(.277,.118));
        vec2 span=vec2(.322,.271);
        float center=.501;
        float posts=3.0;
        if(i==62) {span=vec2(.371,.353);center=.56;}
        if(i==63) {span=vec2(.464,.347);center=.493;posts=4.;}
        if(i==64) {span=vec2(.391,.296);center=.483;posts=4.;}
        vec2 pane=(q-vec2(.5,center))/span;
        float bound=max(abs(pane.x),abs(pane.y));
        float aa=clamp(fwidth(bound)*.73,.008,.111);
        float visible=1.-smoothstep(.975-aa,.975+aa,bound);
        float surround=1.-smoothstep(1.057-aa,1.057+aa,bound);
        float windowX=pane.x*.5+.5;
        float pane_y=pane.y*.5+.5;
        float post=edges(windowX*posts,.028);
        float rail=1.-smoothstep(.011,.022+aa*.4,abs(pane_y-.281));
        float division=max(post,rail);
        float lip=smoothstep(.71,.994,bound);
        float drip=smoothstep(.66,.8,wall.b)*smoothstep(.51,.896,q.y);
        float seam=max(edges(UV.x,.008),edges(UV.y,.009));
        vec2 ceramic=map*vec2(9.2,11.6);
        float joint=mobile ? 0. : tiles(ceramic,vec2(.016,.023));
        vec3 cladding=base*(.932+.155*(wall.g-.5)+.157*wall.r-.123*seam-.184*drip-.106*joint);
        float eave=1.-smoothstep(0.,.169,q.y);
        cladding*=1.-eave*.194;
        color=mix(cladding,vec3(.144,.178,.179),surround);
        vec3 direction=reflect(-eye,n);
        float sky=sky_band(direction.xy);
        float soft=1.-.59*eave-.21*lip;
        vec3 lightglass=mix(vec3(.037,.059,.067),vec3(.105,.177,.213),sky);
        vec3 shade=mix(vec3(.036,.046,.049),lightglass,.617);
        if(i==63)shade=mix(shade,vec3(.072,.153,.209),.358);
        float openness=clamp((room.r-.396)*2.92,.043,.954);
        float slat=1.-smoothstep(openness-.028,openness+.028,abs(pane.x+.038*direction.x));
        float curtain=(1.-slat)*smoothstep(.217,.284,pane_y)*smoothstep(.327,.583,room.b);
        float fold=cos(41.6*pane.x+.692*room.b);
        vec3 cloth=mix(vec3(.184,.174,.149),vec3(.119,.187,.207),smoothstep(.65,.84,room.g));
        shade=mix(shade,cloth*(.737+.119*fold),curtain*.817);
        shade*=soft*(.544+.763*room.g);
        shade+=vec3(.066,.07,.071)*glancing;
        vec3 frame=mix(vec3(.057,.067,.061),vec3(.111,.123,.119),step(.78,room.g));
        vec3 glazed=mix(shade,frame,division);
        color=mix(color,glazed,visible);
        float lit=smoothstep(.69,.851,room.g)*visible*(1.-division);
        light=vec3(.163,.102,.043)*lit*(1.-.441*curtain)*soft;
        m=.123*visible;
        spec=mix(.18,.494,visible);
        rough=mix(.784,.286,visible)-wet*.092;
    } else if (i==72 || i==73) {
        // Clay pavers in offset bond and worn ochre tactile units, route 04.
        vec4 sand=texture(aggregate,pt.xz*.531);
        vec2 q=UV*vec2(5.,10.);
        q.x+=.5*mod(floor(q.y),2.);
        float seam=tiles(q,vec2(.013,.031));
        float block=texture(aggregate,floor(q)*vec2(.03173,.0973)).r;
        float wet_edge=smoothstep(.37,.82,sand.b);
        float joint=1.-.53*seam;
        color*=.755+.418*block+.272*(sand.g-.5);
        color.g*=1.+.19*(block-.5);
        color*=1.-.174*wet_edge;
        if(i==72) {
            float r=max(.004,min(.12,.61*fwidth(UV.y)));
            float width=.158;
            float tactile=1.-smoothstep(width-r,width+r,abs(UV.y-6.22));
            float along=UV.x*3.3333;
            float blade=edges((UV.y-6.22)*18.51,.187);
            float grout=max(edges(along,.018),1.-smoothstep(.0,.018,abs(abs(UV.y-6.22)-.15)));
            float dim=1.-smoothstep(.84,1.,abs(fract(along)*2.-1.));
            vec3 gold=vec3(.642,.416,.161)*(.868+.28*block+.127*(sand.r-.5));
            gold*=.967+.174*blade*dim-.133*(1.-blade)*dim-.216*wet_edge;
            color=mix(color,gold,tactile);
            joint=mix(joint,1.-.451*grout,tactile);
        }
        float grain=.16*(sand.g-.5)+.28*(sand.r-.5)-.22*sand.a;
        color*=joint*(1.+grain);
        float rain=wet*(.57+.41*wet_edge);
        color*=1.-.314*rain;
        rough=mix(.762,.201,rain);
        spec=mix(.215,.369,rain);
    } else if(i==75) {
        // Cast diamond relief, raised double ring, dark stamped edge.
        vec2 u=(UV-.5)*2.;
        float radial=length(u);
        vec2 p=vec2(u.x+u.y,u.y-u.x)*7.26;
        float lattice=tiles(p,vec2(.055));
        float ring=max(1.-smoothstep(.014,.029,abs(radial-.849)),1.-smoothstep(.014,.03,abs(radial-.355)));
        float core=1.-smoothstep(.245,.26,radial);
        float dimple=1.-smoothstep(.041,.056,abs(radial-.598));
        float fin=1.-smoothstep(.001,.014,abs(fract((atan(u.y,u.x+.00001)+3.143)*2.546)*2.-1.));
        vec4 sand=texture(aggregate,pt.xz*.712);
        color*=.773+.484*lattice*(1.-core)+.615*ring+.218*core-.481*dimple*fin;
        color*=.88+.24*sand.g-.11*sand.a;
        m=.55;
        rough=.437-.194*wet;
        spec=.386;
    } else if(i>=74 && i<=81) {
        vec4 sand=texture(aggregate,pt.xz*.584);
        float pits=.22*(sand.g-.5)+.389*(sand.r-.5)-.23*sand.a;
        float rain=wet*(.531+.411*smoothstep(.226,.724,sand.r));
        if(i==74) {
            color*=.843+.222*sand.g;
            color*=1.-.395*smoothstep(.559,.776,sand.a);
        }
        if(i==76 || i==77) {
            float chips=smoothstep(.52,.667,sand.a*.484+sand.g*.518+.088*sand.b);
            color=mix(color,vec3(.101,.092,.079),chips*(i==76?.794:.577));
        }
        if(i==78)color*=.944+.312*sand.r;
        if(i==80)color*=1.-.43*edges(UV.x,.009);
        color*=(1.+pits)*(1.-.245*rain);
        spec=.313+.14*rain;
        rough=mix(.768,.21,rain);
    } else if(i==71) {
        vec4 pores=texture(aggregate,map*.671);
        color*=.944+.104*pores.r-.098*pores.a;
        color*=.846+.153*smoothstep(1.164,2.511,pt.y);
        color*=.906+.094*(1.-smoothstep(11.29,12.854,pt.y));
        rough=.627-.147*wet;
    } else if(i==66) {
        // Curtain wall, opaque behind the upper cover strips. A blue sky band, deep
        // horizontal spandrels and a reflection of the treeline remain stable on curves.
        vec3 dir=reflect(-eye,n);
        vec2 polar=vec2(atan(dir.z,dir.x)*.637,dir.y*.471);
        vec4 slope=texture(aggregate,polar*vec2(.72,.65));
        float ridge=.021+.178*slope.r+.064*slope.g;
        float canopy=smoothstep(ridge-.009,ridge+.027,dir.y);
        float ground=1.-smoothstep(-.206,-.151,dir.y);
        float facing=.074+.648*glancing;
        vec3 sky=mix(vec3(.018,.042,.031),vec3(.153,.252,.347),canopy);
        sky=mix(sky,vec3(.103,.115,.123),ground);
        vec3 view=sky*(.702+.535*slope.r);
        vec2 behind=vec2(abs(n.z)>.679?pt.x:pt.z,pt.y)+vec2(dir.x+dir.z,dir.y)*1.426;
        float frame=edges(behind.x*.189,.011);
        float soffit=1.-smoothstep(.16,.69,abs(behind.y-6.233));
        float beam=1.-smoothstep(.022,.097,abs(behind.y-4.784));
        float longbar=smoothstep(.44,.47,fract(behind.x*.16))*(1.-smoothstep(.81,.84,fract(behind.x*.16)));
        float bounce=step(.16,slope.r)*longbar*beam;
        view*=.56+.44*smoothstep(-.4,.21,dir.y);
        vec4 haze=texture(aggregate,map*vec2(.129,.14));
        float joint=tiles(UV,vec2(.014,.021));
        float panel=floor(UV.x)+floor(UV.y)*.65;
        float tint=.844+.104*sin(panel*1.418+floor(pt.y*.284));
        float blinds=edges(pt.y*.482+dir.y*.141,.049);
        color=base*(.342+.114*haze.g)*tint*(1.-.494*frame-.245*soffit);
        color=mix(color,view,.255+.31*facing);
        color*=1.-.367*blinds;
        color=mix(color,vec3(.036,.043,.041),joint);
        light=view*(.119+facing*.344)*(1.-joint)+vec3(.377,.301,.181)*bounce;
        rough=.171+.052*haze.b;
        spec=.527;m=.322;
    } else if(i==67) {
        vec4 grain=texture(aggregate,map*.307);
        vec2 cell=map*vec2(1.327,2.658);
        float edge=tiles(cell,vec2(.004,.009));
        float shade=texture(aggregate,floor(cell)*.0411).r;
        color*=.852+.181*shade+.16*(grain.g-.5)+.187*(grain.r-.5);
        color*=1.-.259*edge-.057*grain.a;
        rough=.752-wet*(.331+.127*grain.r);
        color*=1.-wet*.131;
        spec=.329;
    } else if(i==68) {
        vec4 grain=texture(aggregate,map*vec2(.277,.131));
        float rib=edges(map.x*6.846,.084);
        float joint=tiles(map*vec2(.643,1.31),vec2(.003,.009));
        color*=.961+.11*(grain.r-.41)+.059*(grain.g-.52);
        color*=1.-.158*joint-.064*rib;
        m=.311;rough=.492-.081*wet;spec=.309;
    } else if(i==69) {
        vec4 grain=texture(aggregate,map*.286);
        vec4 detail=texture(aggregate,map*2.75);
        color*=.693+.554*grain.r+.295*(detail.g-.5);
        color=mix(color,vec3(.103,.084,.037),smoothstep(.62,.76,grain.a)*.342);
        rough=.941;
    } else if(i==70) {
        float seam=tiles(map*vec2(2.314,.162),vec2(.014,.009));
        vec4 dirt=texture(aggregate,map*vec2(.13,.07));
        color*=.96+.112*(dirt.r-.5)-.211*seam;
        m=.442;rough=.443-.171*wet;
    } else if(i==65) {
        vec4 pour=texture(aggregate,map*vec2(.371,.263));
        vec2 shutter=map*vec2(.411,.812);
        float seams=tiles(shutter,vec2(.006,.012));
        float pits=smoothstep(.523,.799,pour.b);
        color=base*(.903+.281*(pour.r-.5)+.224*(pour.g-.5)-.227*pits-.318*seams);
        color*=1.-.254*smoothstep(.62,.98,UV.y);
        spec=.152;
        rough=.837-.18*wet;
    } else if (i==60) {
        vec4 clump=texture(aggregate,map*.478);
        vec4 blades=texture(aggregate,map*2.15);
        vec3 tint=vec3(.012,.02,.004);
        float rim=clamp(n.y*.29+.81,.64,1.);
        vec4 leaf=texture(aggregate,(pt.xz+vec2(.13,.8)*pt.y)*1.34);
        float facet=smoothstep(.39,.61,leaf.r*.57+leaf.g*.31+blades.r*.12);
        color=base*(.594+.482*clump.r+.311*(blades.g-.5)+.128*(blades.b-.5)+.397*(facet-.4))*rim;
        light=base*(.046+facet*.053);
        color+=tint*clump.a;
        rough=.884-.26*wet;
        spec=.145;
    } else if (i==58 || i==59) {
        vec3 dir=reflect(-eye,n);
        vec2 uv=dir.xz/max(.21,length(dir.xz));
        vec4 terrain=texture(aggregate,uv*vec2(.527,.839)+dir.y*.533);
        float canopy=smoothstep(.116,.851,terrain.r+.097*dir.x);
        vec3 scene=mix(vec3(.018,.026,.019),vec3(.103,.156,.2),smoothstep(-.25,.47,dir.y));
        scene*=.656+.356*canopy;
        float bldg=1.-smoothstep(.19,.39,dir.y+.033*sin(uv.x*12.12));
        float lit=edges(uv.x*4.167+dir.y*.04,.109);
        scene*=1.-.122*bldg*lit;
        float fres=.061+.66*glancing;
        if(i==59){
            float band=.83+.23*smoothstep(.19,.54,abs(dir.y));
            color=(base*.158+scene*.514)*band;
            light=scene*(.072+fres*.343);
            m=.244;rough=.203;spec=.517;
        }else{
            color=base*(.923+glancing*.33)+scene*fres*.39;
            m=.401;
            spec=.561;
            rough=.296-.07*wet;
        }
    } else if (i==37) {
        float q=UV.x*11.;
        float stripe=step(.5,fract(q));
        float wrap=edges(q,.008);
        vec3 cream=vec3(.615,.542,.413);
        color=mix(base,cream,stripe*.846);
        vec4 canvas=texture(aggregate,map*.712);
        color*=.92+.143*canvas.r-.221*wrap-.271*smoothstep(.44,.85,canvas.b)*UV.y;
        rough=.714;
        spec=.241;
    } else if (i==38) {
        float u=pt.y*11.67;
        float edge=edges(u,.054);
        vec4 noise=texture(aggregate,map*.452);
        float pits=noise.a;
        float rot=smoothstep(.52,.73,noise.b)*smoothstep(.712,.996,UV.y);
        color*=.74+.181*fract(u)-.312*edge;
        color*=.836+.36*noise.r-.162*pits;
        color=mix(color,vec3(.086,.054,.028),rot*.641);
        m=.46;
        rough=.528-.076*wet;
    } else if(i==36) {
        vec4 paper=texture(aggregate,map*vec2(.156,.662));
        float strip=.043*(.5-fract(UV.y*3.));
        color*=.97+strip+.12*(paper.r-.5)+.08*(paper.g-.5);
        color*=1.-.19*smoothstep(.75,.993,UV.y);
        rough=.445-.114*wet;
        m=.39;
    } else if (i==2) {
        rough=.44-.084*wet;
        m=.1;spec=.3;
    } else if (i==7 || i==8 || i==26) {
        float u=(i==8?map.y*13.8:(i==7?map.x*8.75:map.y*19.85));
        float h=fract(u);
        float slit=edges(u,.091);
        color*=(.829+.17*(1.-h))*(1.-.67*slit);
        m=.29;
        rough=.47;
    } else if(i!=0) {
        vec4 noise=texture(aggregate,map*.356);
        float dirt=noise.r-.5;
        float sand=noise.g-.5;
        if(i==4 || i==5 || i==6 || i==17) {
            float streak=noise.b;
            color*=.991+(.41*dirt+.154*sand);
            if(i==5 || i==6) {
                vec2 cell=map*(i==5 ? vec2(9.41,11.78):vec2(4.765,14.75));
                if(i==6)cell.x+=mod(floor(cell.y),2.)*.5;
                float joint=tiles(cell,vec2(.015,.024));
                color*=1.-joint*(i==5?.197:.389);
                color*=1.-.085*smoothstep(.47,.78,streak);
                rough=.636-.187*wet;
            }
            if(i==17){
                float flow=smoothstep(.425,.766,streak-.32*UV.y+.11*dirt);
                float green=smoothstep(.47,.86,.66*streak+.34*noise.r-.16*UV.y);
                color*=1.-.545*flow-.181*green;
                color+=vec3(.012,.026,.002)*green;
            }
            color*=1.-.101*noise.a;
            spec=.18;rough-=wet*.103;
        }
        if (i==14 || i==15 || i==21 || i==22 || i==23 || i==24 || i==25) {
            float pits=noise.a;
            if(i==15) {
                vec2 block=map*vec2(5.,10.);
                block.x+=.5*mod(floor(block.y),2.);
                float gap=tiles(block,vec2(.014,.024));
                color*=1.-gap*.252;
                color*=.92+.17*texture(aggregate,floor(block)*.0241).r;
            }
            if(i==21) {
                float s=UV.x*6.0-UV.y*.562;
                float yellow=smoothstep(.016,.045,fract(s))*(1.-smoothstep(.486,.53,fract(s)));
                float stain=smoothstep(.27,.68,noise.r)*smoothstep(.25,.97,UV.y);
                color=mix(vec3(.031,.03,.034),base,yellow);
                color*=.868+.28*noise.b-.437*stain;
                color=mix(color,vec3(.317,.308,.278),smoothstep(.722,.91,noise.a)*.46);
            }
            if(i==24) {
                float cut=edges(UV.x*12.,.131)*smoothstep(.1,.12,UV.y)*(1.-smoothstep(.88,.9,UV.y));
                color*=1.-.819*cut;
                m=.447;
            }
            if(i==23) {
                color*=.85+.23*noise.r;
            }
            color*=1.+.36*dirt+.21*sand-pits*.17;
            {float rain=wet*(.81+.212*noise.r);
            color*=1.-rain*.34;
            rough=mix(.761,.253,rain);}
            spec=.31;
        }
        if (i==16) {
            rough=.932;
            spec=.078;
            color*=.948+.08*noise.r;
        }
    }
    ALBEDO=color;
    EMISSION=light;
    METALLIC=m;
    ROUGHNESS=rough;
    SPECULAR=spec;
}
