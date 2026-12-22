shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D signs : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D bridge_surface : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D surface : filter_linear_mipmap,repeat_enable;
uniform float wet=0.;
uniform float night=0.;
instance uniform vec4 court_area : instance_index(0) = vec4(0.);
uniform bool compact=false;
varying vec3 pos;
varying vec3 norm;
varying vec3 local;
varying flat vec4 traits;
void vertex(){
 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 local=VERTEX;
 traits=INSTANCE_CUSTOM;
}
float hsh(vec2 p){
 vec3 r=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
 r+=dot(r,r.yzx+33.33);
 return fract((r.x+r.y)*r.z);
}
float joints(vec2 p,vec2 width){
 vec2 aa=max(fwidth(p),vec2(.0005));
 vec2 d=abs(fract(p-.5)-.5);
 vec2 coverage=1.-smoothstep(width-aa*.53,width+aa*.57,d);
 return max(coverage.x*(1.-smoothstep(.19,.88,aa.x)),coverage.y*(1.-smoothstep(.19,.88,aa.y)));
}
void fragment(){
 int id=int(traits.a+.5);
 vec3 albedo=traits.rgb;
 vec3 n=normalize(norm);
 vec3 an=abs(n);
 bool top=an.y>.707;
 vec2 t=top?pos.xz:(an.x>an.z?pos.zy:pos.xy);
 float rough=.69;
 float ao=1.;
 float metallic=0.;
 float shine=.32;
 vec3 emission=vec3(0.);
 vec2 bump=vec2(0.);
 vec4 g=texture(surface,t*.128);
 float grit=g.r-.5;
 float stain=g.g-.5;
 float grain=g.a-.5;
 vec2 uv=vec2(local.x+.5,.5-local.y);
 float band=fract((pos.y-3.95+.003)/3.31);
 float lower=pos.y<3.93?pos.y/3.95:band;
 float corner=1.-smoothstep(.002,.102,min(lower,1.-lower));
 if (id>=32){
   float num=float(id-32);
   vec2 cell=vec2(mod(num,8.),floor(num*.125));
   vec2 sign_uv=(cell+mix(vec2(.005),vec2(.995),uv))*.125;
   albedo=texture(signs,sign_uv).rgb;
   rough=.49;
   emission=.035*albedo;
 }else if(id==1 || id==2 || id==3 || id==16){
   // Narrow buff ceramic cladding, glazed corridors, or full-size open-air squares.
   vec2 s=id==1?vec2(4.15,14.6):(id==16?vec2(4.94,15.2):vec2(2.5));
   vec2 p=t*s;
   float line=joints(p,id==1||id==16?vec2(.007,.023):vec2(id==3?.0093:.0055));
   float rand=hsh(floor(p));
   float v=rand-.5;
   if(id==3){
     float runoff=texture(surface,t*.344).g;
     float dirt=smoothstep(.44,.74,.72-2.*abs(local.z)+1.82*stain+.74*runoff);
     // Centre stays cleaner than the areas below the laundry racks.
     float edge=smoothstep(.17,.51,abs(local.z));
     float marbling=smoothstep(.32,.81,runoff*.44+g.r*.31+edge*.26+.22*g.g+.1*v);
     float salt=smoothstep(.535,.696,.35*g.a+runoff*.50+.28*g.g);
     // Tile wear, leaching and the darker band of old wash-water under the rail.
     float bleed=smoothstep(.49,.79,.26*edge+.53*runoff+.25*g.g+.19*g.a+.22*grit);
     float pit=smoothstep(.595,.65,.21*runoff+.37*g.g+.34*g.a+.09*v+.25*grit);
     float layer=clamp(.848+.505*v+.63*grit+1.02*stain-.604*marbling+.183*salt+.19*dirt-.19*bleed,.234,1.37);
     albedo*=layer;
     albedo=mix(albedo,vec3(.084,.071,.047),.604*edge*marbling);
     albedo=mix(albedo,vec3(.095,.091,.075),.598*pit);
     albedo*=1.-.184*wet*bleed;
     float pool=smoothstep(.21,.83,stain*1.34+.44+v*.08+wet*.36);
     rough=clamp(.84-.37*pool-.265*wet+.094*pit+grit*.125,.117,.898);
     shine=.53;
     bump=(g.ra-vec2(.5))*(.081+pit*.139-pool*.036);
   }else if(id==2){
     albedo*=.93+.07*v+.26*grit+.117*stain;
     rough=top?.379+.15*grit:.62;
     shine=top?.423:.31;
     if(n.y<-.65){albedo*=.81;rough=.84;}
   }else{
     albedo*=.944+.056*v+.14*stain+.116*grit;
     rough=.56+.165*grit;
     ao=1.-.211*corner;
   }
   float level=id==3?.182:(id==2?.396:.683);
   albedo=mix(albedo,albedo*level,line);
   rough=mix(rough,.864,line);
   ao*=1.-.209*line;
   if(!compact)bump+=(fract(p)-.5)*line*.14;
   if (n.y>.89 && (id==2 || id==3) && pos.y>10.54 && pos.y<10.61 && abs(pos.z+376.8)<3.38 && pos.x>-1131.59 && pos.x< -1101.61) {
     // Fixed to the actual game floor. The atlas is generated from paint,
     // runoff and contact masks, using no user-provided photograph.
     vec2 k=pos.xz+vec2(1128.,376.8);
     vec4 age=texture(bridge_surface,(k+vec2(3.6))/vec2(30.,7.2));
     float chipped=age.g;
     float outlines=smoothstep(.025,.32,chipped)*(1.-smoothstep(.41,.78,chipped));
     float washed=1.-smoothstep(.485,.898,min(abs(k.x-.463),abs(k.x-23.46)));
     float old=age.r;
     albedo=mix(albedo,mix(vec3(.728,.667,.557),vec3(.428,.364,.302),old),.55*washed*(1.-line*.78));
     albedo*=1.074-old*.485-age.a*.24;
     albedo=mix(albedo,vec3(.181,.163,.138)*(.891+.61*grain+.24*grit),chipped*.984);
     albedo*=1.-.358*outlines;
     albedo=mix(albedo,vec3(.26,.207,.163),old*.128);
     ao*=1.-.364*age.a;
     float water=age.b*smoothstep(.094,.909,wet)*(1.-line*.657);
     albedo*=1.-water*.36;
     rough=mix(mix(rough,.906,chipped),.072,water);
     shine=mix(shine,.825,water);
     bump=(bump+.139*chipped*(g.ar-.5))*(1.-.977*water);
     if(!compact)bump+=.044*vec2(dFdx(chipped),dFdy(chipped));
     // Shadows from the eaves and under the rails are visible in overcast
     // conditions too. Use a wide transition as both ends open into air.
     float side=smoothstep(2.55,3.41,abs(k.y));
     float eave=1.-smoothstep(-1.,3.2,min(k.x,23.924-k.x));
     albedo*=1.-.084*eave-.132*side;
   }
 }else if(id==4){
   // Vertical run-off, paint chips and dark returns below each slab.
   vec4 dry=texture(surface,t*vec2(.221,.195));
   float shadow=smoothstep(.20,.485,local.y);
   float runs=smoothstep(.49,.72,dry.b+.1*grit+.014*stain-.165*(.5-local.y));
   float eroded=smoothstep(.697,.737,.34*dry.r+.392*texture(surface,t*.9).g+.26*g.a+.082*shadow);
   albedo*=1.+grit*.42+stain*.29-runs*.541-.109*shadow;
   float ghost=smoothstep(.586,.705,.69*texture(surface,t*.233).b+.16*g.a+.245*dry.r);
   albedo*=1.-.28*ghost;
   albedo=mix(albedo,vec3(.492,.468,.422),eroded*.67);
   if(!top && court_area.z>12. && pos.y>3.81){
     float endside=1.-smoothstep(.04,.338,abs(abs(pos.x-court_area.x)-court_area.z));
     float topedge=smoothstep(21.87,23.28,pos.y);
     float stain_down=smoothstep(.378,.652,dry.b+.051*grain+.142*local.y);
     albedo*=1.-stain_down*(.18+.54*topedge);
     // Orange returns on the west-facing crossing show scattered flaking.
     if(endside>.01 && abs(pos.x+1128.)<.45 && abs(pos.z+376.8)<10. && pos.y>10.78){
       float attrition=smoothstep(.54,.671,.38*texture(surface,t*.62).g+.44*dry.r+.198*g.a+.054*grit);
       float flake=attrition*(1.-smoothstep(3.,9.,abs(pos.z+376.8)));
       albedo=mix(albedo,vec3(.706,.629,.535)*(.84+.63*grain),flake*.89);
       bump+=.073*flake*(dry.rg-.5);
     }
   }
   rough=.81+.13*grit;
   bump=(dry.ba-.5)*.085;
 }else if(id==5 || id==8 || id==19){
   metallic=id==8?.716:.136;
   rough=(id==8?.29:.409)+grit*.26;
   albedo*=1.+grit*.125+grain*.068;
   shine=.476;
   // The pair of handrails is four painted tubes. The darker underside
   // stops the silhouette turning paper white against the afternoon sky.
   if(id==5) {
     float age=smoothstep(.56,.728,.33*g.a+.46*g.r+.28*g.g);
     float paint=smoothstep(.062,.25,traits.g-traits.r);
     albedo*=mix(1.,.85+.071*n.y-.13*age,paint);
     albedo=mix(albedo,albedo*vec3(.83,1.096,.935),paint);
     rough+=paint*(.104*age+.054);
   }
 }else if(id==6){
   rough=clamp(.19+.138*grit,.12,.295);
   metallic=.344;
   albedo*=.73+.181*local.y;
   shine=.49;
   emission=traits.rgb*(.068+night*.29);
 }else if(id==7){
   rough=.417;
   emission=traits.rgb*(2.81+.33*night);
 }else if(id==10){
   float leaf=texture(surface,t*.753).g;
   albedo*=.591+.63*leaf+.55*grain+.49*grit+stain*.2;
   bump=(g.ba-.5)*.48;
   rough=.918;shine=.073;
 }else if(id==11){
   albedo*=1.+grain*.116+grit*.164;
   rough=.929;shine=.076;
 }else if(id==12){
   vec2 pp=vec2(t.x+t.y,t.y-t.x)*39.;
   float diamond=joints(pp,vec2(.098));
   albedo*=.81+.22*diamond+.29*grain;
   bump=(fract(pp)-.5)*diamond*.31;
   rough=.365+.1*grain;
   metallic=.532;
 }else if(id==13){
   float reveal=joints(vec2(local.x+1.21,local.y+.999)*vec2(1.515,1.31),vec2(.005));
   albedo*=.944+grit*.156-reveal*.064-.152*corner;
   rough=.521;
 }else if(id==20 || id==21){
   vec3 tar=texture(asphalt,t*.312).rgb;
   if(id==20){
     albedo=albedo*(.59+tar*4.9)*(1.+stain*.26);
     ao*=.91;
   }else{
     albedo*=.81+tar.g*1.7;
     albedo*=.84+.16*smoothstep(-.36,-.02,grain);
   }
   bump=(g.rb-.52)*.126;
   float rain=wet*smoothstep(-.13,.144,stain+.08);
   rough=mix(.83,.18,rain);
   shine=.22+.48*rain;
   albedo*=1.-rain*.28;
 }else if(id==22 || id==23 || id==24){
   vec2 plate=t*(id!=22?vec2(.924):vec2(.952,2.04));
   if(id==22)plate.x+=mod(floor(plate.y),2.)*.5;
   float seam=joints(plate,vec2(.0047,.008));
   float pores=texture(surface,vec2(t.x,t.y*1.47)*.712).a-.5;
   albedo*=1.+grain*.221+pores*.195+stain*(id==22?.36:.25)-seam*.34;
   if(id==22)albedo*=.99-.11*max(.0,-n.y)-.024*cos(pos.y*26.6);
   float water=id!=22?wet*smoothstep(-.14,.153,stain+.018):.0;
   rough=mix(.69,.214,water);
   shine=.224+.36*water;
   albedo*=1.-water*.175;
   if(!compact)bump+=(g.rb-.5)*.047+(fract(plate)-.5)*seam*.082;
   if(id==24){
     // New northern plaza. Existing texels carry both the mineral grain
     // and nonrepeating stains. Keep the older southern seam unchanged.
     float ground_edge=1.-smoothstep(484.4,494.69,pos.z);
     if(n.y>.85){
       float cell=hsh(floor(plate)+vec2(104.1,13.17));
       float age=texture(surface,vec2(t.x*.063+t.y*.017,t.y*.055-t.x*.017)).g;
       float old=smoothstep(.386,.665,age*.54+g.g*.25+g.r*.21+.116*(cell-.5));
       float vein=smoothstep(.381,.719,age*.31+g.b*.67+grain*.256);
       float pool=smoothstep(.497,.782,old*.53+age*.29+vein*.18)*wet;
       float local_ao=1.-smoothstep(.32,3.85,length(pos.xz-vec2(-115.18,418.223)));
       float wash=clamp(.86+.142*(cell-.5)-old*.337-vein*.115+grit*.15,.365,.958);
       albedo*=mix(vec3(1.),vec3(.954,.965,.981)*wash*(1.-.129*seam),ground_edge);
       ao*=1.-ground_edge*(.064*seam+.32*local_ao);
       float reflected=ground_edge*pool;
       rough=mix(rough,clamp(.805+stain*.095-.545*wet-.161*pool,.10,.86),ground_edge);
       shine=mix(shine,.718,reflected);
       albedo*=1.-.201*reflected;
       if(!compact)bump+=ground_edge*(.086*(g.ra-.5)+.047*seam*(fract(plate)-.5));
     }else{
       albedo*=1.-ground_edge*(.178+.062*grain);
       rough=max(rough,.81);
     }
   }
 }else if(id==17){
   vec2 p=t*vec2(39.,1.);
   albedo*=.784+.217*sin(p.x*6.28318)*(1.-smoothstep(.19,.63,fwidth(p.x)));
   rough=.811;
 }else{
   albedo*=1.+grit*.364+.15*stain;
   rough=.879;
   ao=1.-.16*corner;
   bump=(g.ra-.5)*.033;
 }
 // Approximate sky exposure inside the open lightwell and around slab returns.
 // Direct sunlight and local lamp lighting remain independent of the diffuse sky.
 if(court_area.z>.01 && id!=7){
  vec2 dist=abs(pos.xz-court_area.xy);
  float from_end=court_area.z-dist.x;
  float inside=smoothstep(-.55,3.57,from_end);
  float deck=1.-smoothstep(9.42,11.32,dist.y);
  float nearh=smoothstep(.26,1.65,from_end);
  float covered=inside*deck*(1.-smoothstep(22.33,24.08,pos.y));
  float well=1.-smoothstep(1.43,2.64,dist.y);
  float sky_open=well*(.155+.39*smoothstep(4.5,23.82,pos.y));
  float gallery=(1.-smoothstep(4.57,5.88,dist.y));
  float obstruction=covered*mix(.493,.739,gallery)*(1.-sky_open);
  float beneath=1.-smoothstep(-.85,-.11,n.y);
  float base_shade=1.-smoothstep(.06,.74,pos.y);
  float side_contact=(1.-smoothstep(.00,.27,abs(dist.y-4.35)))*float(top);
  float contact=(.155*corner*(1.-abs(n.y))+.14*base_shade+.18*side_contact)*deck;
  ao*=max(.079,(1.-obstruction-.246*beneath*nearh)*(1.-contact));
  albedo*=mix(vec3(1.),vec3(.86,.817,.769),covered);
  if(id==6 && dist.y<5.)emission*=mix(.8,1.32,night);
  // Warm pools below the fluorescent strips. Bounded, continuous fill for low-end devices.
  float bay=court_area.w;
  float offset=abs(fract((pos.x-court_area.x+court_area.z-2.70)/(bay*3.))-.5)*bay*3.;
  float v=dist.y-3.74;
  float tube=max(.0,offset-.52);
  float bounce=(1.-smoothstep(0.,11.,tube*tube+v*v))*(.3+.70*lower);
  emission+=covered*gallery*bounce*vec3(.148,.113,.073)*albedo*(.81+night);
  float headlamp=(1.-smoothstep(.0,2.,abs(from_end-.531)))*(1.-smoothstep(0.,2.8,dist.y));
  emission+=albedo*headlamp*vec3(.71,.312,.071)*(smoothstep(.71,.908,lower)+.082+night*.314);
 }
 if(pos.x> -470.&&pos.x< -420.&&pos.y<4.71){
  float q=abs(pos.z+162.09);
  float under=(1.-smoothstep(19.,30.,q))*(1.-smoothstep(22.,24.,abs(pos.x+444.74)));
  ao*=1.-.63*under;
  if(id!=7){
   float line=min(abs(abs(pos.x+444.74)-2.7),min(abs(abs(pos.x+444.74)-10.23),abs(abs(pos.x+444.74)-16.2)));
   float dz=(fract((pos.z+162.09)/7.44+.5)-.5)*7.44;
   float light=(1.-smoothstep(1.,14.,dz*dz+line*line));
   emission+=under*albedo*vec3(.94,.79,.61)*(light*(.165+.43*night)+.081+.118*night);
  }
 }
 if(!top && pos.y<.71)albedo*=.74+.26*smoothstep(.01,.64,pos.y);
 vec3 dd=top?vec3(bump.x,0.,bump.y):(an.x>an.z?vec3(0.,bump.y,bump.x):vec3(bump,0.));
 NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(dd,0.)).xyz);
 ALBEDO=clamp(albedo,vec3(.002),vec3(.964));
 ROUGHNESS=clamp(rough,.076,1.);
 METALLIC=metallic;
 SPECULAR=shine;
 AO=ao;
 EMISSION=emission;
}
