shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D limestone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granite : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shelter : filter_linear_mipmap, repeat_disable;
uniform sampler2D sky_ref : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 clouds=vec2(0.);
uniform bool small=false;
varying vec3 wp;
varying vec3 wn;
varying vec3 dye;
varying float near_factor;
varying flat float code;

float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float lines1(float q,float half_width,float dw){
	float d=abs(fract(q+.5)-.5);
	return (1.-smoothstep(half_width-dw*.54,half_width+dw*.54,d))*(1.-smoothstep(.37,.97,dw));
}
float seam2(vec2 q,vec2 half_width,vec2 dw){
	vec2 d=abs(fract(q+.5)-.5);
	vec2 s=(1.-smoothstep(half_width-dw*.51,half_width+dw*.51,d))*(1.-smoothstep(vec2(.44),vec2(.91),dw));
	return max(s.x,s.y);
}
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=MODEL_NORMAL_MATRIX*NORMAL;
	dye=COLOR.rgb*(COLOR.rgb*(COLOR.rgb*.305306+.682171)+.012523);
	code=round(COLOR.a*255.);
	near_factor=1.-smoothstep(22.,small?49.:94.,distance((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz,vec3(0.)));
}
void fragment(){
	vec3 n=normalize(wn),an=abs(n);
	bool horizontal=an.y>.69;
	vec2 pos=horizontal?wp.xz:(an.x>an.z?wp.zy:wp.xy);
	vec2 deriv=max(fwidth(pos),vec2(.0003));
	vec2 fw=max(fwidth(UV),vec2(.0004));
	float wet=clouds.x,night=clouds.y;
	vec3 color=max(dye,vec3(.002));
	vec2 lightUV;
	if(wp.x< -664.)lightUV=(wp.xz+vec2(1024.,160.))*1.944+vec2(1304.,1013.);
	else if(wp.x< -440. && wp.z>=130.)lightUV=(wp.zx+vec2(-149.,636.))*1.952+vec2(1304.,1709.);
	else if(wp.z>=130.)lightUV=(wp.xz+vec2(176.,-130.))*2.4+vec2(6.,1013.);
	else lightUV=(wp.xz+vec2(440.,200.))*3.+vec2(6.,5.);
	vec4 roof=texture(shelter,lightUV/2048.);
	vec3 shadow=roof.rgb;
	float tierFloor=max(wp.y<4.68?wp.y:mod(wp.y-5.04+.474,4.5)-.474,0.);
	float touch=1.-smoothstep(.013,.696,tierFloor);
	float occluded=mix(shadow.x,shadow.y,smoothstep(3.6,4.89,wp.y));
	float skyShade=shadow.b*(1.-smoothstep(2.4,12.8,wp.y)*.53);
	float ao=1.,rough=.78,spec=.31,metal=0.;
	vec3 em=vec3(0.);
	vec3 bump=vec3(0.);
	float close=near_factor;
	float low=1.-smoothstep(.02,.62,wp.y);
	int id=int(code+.5);
	if(id==7||id==26||id==8||id==27||id==5){
		// Recessed steel glazing. Frames are evaluated in bay coordinates,
		// so a perspective view preserves the count and the open transom ratio.
		float k=floor(UV.x+.001);
		vec2 u=vec2(fract(UV.x),UV.y);
		float seed=hash(vec2(k*5.2,floor((wp.y-.49)/4.5)));
		float w=id==7?7.:(id==26?8.:(id==8?2.:4.));
		float transom=id==8?.803:(id==27?.714:.741);
		float side=lines1(u.x*w,.0265,fw.x*w);
		float top=1.-smoothstep(.010-fw.y*.53,.012+fw.y*.53,abs(u.y-transom));
		float mid=1.-smoothstep(.009-fw.y*.5,.010+fw.y*.5,abs(u.y-.39));
		vec2 outer=abs(vec2(u.x,u.y)-.5);
		vec2 frame=smoothstep(vec2(.492,.474)-fw*.56,vec2(.493,.477)+fw*.56,outer);
		float bars=max(max(side,top),max(frame.x,frame.y));
		if(id!=8&&id!=27)bars=max(bars,mid);
		if(id==5)bars=max(max(frame.x,frame.y),max(top,side*.87));
		float pane=hash(vec2(floor(UV.x*w),floor(wp.y/4.5)));
		float lit=step(.68,seed)*night;
		float curtain=smoothstep(.5,.67,pane)*step(u.y,transom-.02);
		vec3 light_blue=vec3(.067,.163,.207);
		color=mix(color*(.55+.21*pane),light_blue*(.6+pane*.43),curtain);
		color=mix(color,vec3(.41,.369,.244),lit*.56);
		color*=.78+.27*u.y+.075*seed;
		color=mix(color,vec3(.022,.027,.027),bars);
		if(!small&&close>.067){
			vec3 eye=normalize(CAMERA_POSITION_WORLD-wp);
			vec3 refl=reflect(-eye,n);
			vec2 hr=vec2(.5-atan(refl.x,refl.z)*.159155,acos(clamp(refl.y,-1.,1.))*.31831);
			vec3 light=textureLod(sky_ref,hr,2.14+1.23*pane).rgb;
			light=light/(1.12+light);
			float edge_glint=pow(1.-clamp(dot(n,eye),0.,1.),2.);
			float weight=(.142+.261*edge_glint)*(1.-bars)*(1.-night*.82)*(1.-shadow.b*.632)*close;
			color=mix(color,light*vec3(.687,.754,.827),weight);
		}
		metal=mix(.346,.52,bars);
		spec=mix(.61,.35,bars);
		rough=mix(.174+.105*curtain,.37,bars);
		ao=.74+.26*smoothstep(.015,.14,min(min(u.x,1.-u.x),min(u.y,1.-u.y)));
		em=vec3(.74,.693,.54)*lit*(1.-bars)*(.51+.23*pane);
	}else if(id==4||id==17||id==10||id==24||id==12||id==30){
		metal=id==17?.08:.37;
		rough=.401-.103*wet;
		spec=.43;
		if(id==10||id==30){
			float grating=lines1((id==10?pos.x:pos.y)*14.,.121,(id==10?deriv.x:deriv.y)*14.);
			color*=1.-grating*.58;
			ao-=.24*grating;
		}
		if(id==12){
			vec2 uv=(UV-vec2(.36,.52))*vec2(1.44,1.);
			float radius=length(uv);
			float grille=lines1(radius*49.,.121,max(fw.x,fw.y)*52.);
			float mot=1.-smoothstep(.063,.079,radius);
			float f=1.-smoothstep(.315,.349,radius);
			color*=mix(1.,.205+.53*grille+.18*mot,f);
			color*=1.-.34*step(.687,UV.x)*lines1(UV.y*21.,.091,fw.y*21.);
		}
	}else if(id==3||id==29||id==21){
		vec2 tex=pos*.27;
		vec3 grain=texture(granite,tex).rgb;
		float q=clamp(dot(grain,vec3(.61,1.19,.41))+.442,.56,1.39);
		vec2 tile=id==3?vec2(1.664,1.664):vec2(3.33);
		float seam=seam2(pos*tile,vec2(.0076),deriv*tile);
		color*=mix(.868+.151*q,.293+.729*q,close)*(1.-.37*seam);
		color*=.936+.123*hash(floor(pos*tile)*.5047);
		if(horizontal&&id==3){
			float damp=smoothstep(.261,.638,texture(limestone,pos*.157).r);
			color*=1.-wet*(.091+.181*damp);
			rough-=wet*damp*.15;
		}
		color*=.97+.058*hash(floor(pos*tile));
		rough-=.088+.262*wet;
		spec=.325+.061*wet;
		ao=1.-.16*seam;
		if(id==21){color*=.9;rough=.36;}
	}else if(id==11||id==18){
		if(id==18){
			vec3 green=texture(meadow,pos*.29).rgb;
			color*=clamp(green*2.1+vec3(.43),vec3(.47),vec3(1.47));
		}
		spec=.173;rough=.89;
	}else if(id==32){
		vec2 tc=pos*1.527;
		vec3 grain=texture(granite,tc).rgb;
		float crystal=texture(limestone,tc*2.63).g;
		color*=.711+.29*clamp(grain*2.5+crystal*.861,vec3(.2),vec3(1.47));
		color*=.89+.18*clamp(crystal*1.97,.0,1.);
		rough=.824-.302*wet;
		spec=.38;
		bump=vec3((texture(relief,tc*.91).xy*2.-1.)*.757,0.);
	}else if(id==37||id==38||id==39){
		if(id==39){
			vec3 eye=normalize(CAMERA_POSITION_WORLD-wp);
			vec3 f=reflect(-eye,n);
			vec2 s=vec2(.5-atan(f.x,f.z)*.159155,acos(clamp(f.y,-1.,1.))*.31831);
			vec3 ref=textureLod(sky_ref,s,2.435).rgb;
			metal=.72;spec=.58;rough=.147;
			em=ref/(1.+ref)*(.032+color*.412)*(1.-night*.809);
		}else{
			float grain=texture(granite,pos*1.346).r;
			color*=.908+.226*grain;
			if(id==37){
				color*=.97+.113*smoothstep(.09,.738,texture(limestone,pos*.171).r);
				rough=.785-wet*.307;
				em=color*(.071+.082*smoothstep(.4,.86,color.g))*(1.-night*.93);
			}else{
				rough=.817;
				em=color*(n.y<-.5?.211:.042)*(1.-.832*night);
			}
		}
	}else if(id==33){
		float rib=lines1(pos.y*9.4,.112,deriv.y*9.4);
		color*=.876+.19*texture(granite,pos*1.91).g-.27*rib;
		rough=.871;
	}else if(id==20){
		float k=lines1(pos.y*8.,.212,deriv.y*8.);
		color*=.76+.31*k;
		rough=.473;
	}else if(id==19){
		// Very shallow tiled water. The lane guides and floats remain geometric.
		float a=sin(dot(wp.xz,vec2(3.23,1.91))+TIME*.84);
		float b=sin(dot(wp.xz,vec2(-1.28,6.23))+TIME*1.43);
		bump=vec3(a*.041,b*.048,0.);
		color*=1.+a*.075+b*.053;
		color*=1.-.112*seam2(pos*4.0,vec2(.0088),deriv*4.0);
		metal=.113;rough=.157;spec=.602;
	}else if(id==6||id==22||id==31){
		rough=.49;spec=.29;
		em=color*(id==22?.185+night*1.44:(id==31?.038+.139*night:.49+night*.41));
	}else{
		vec2 tc=pos*(id==13?vec2(.44,.19):vec2(.405));
		vec3 grit=texture(limestone,tc).rgb;
		float grain=clamp(dot(grit,vec3(.621,1.284,.495))+.383,.635,1.297);
		color*=mix(1.,grain,id==16?.267:(id==1?.83:.65));
		rough=.809-.092*wet;
		if(id==13 && !horizontal){
			float grime=smoothstep(.12,.92,texture(limestone,pos*vec2(1.38,.069)).g*2.19);
			color*=.86+.16*grime;
			color*=.92+.08*UV.y;
		}
		if(id==2||id==14||id==28){
			vec2 tile=id==2?vec2(4.31,9.75):vec2(4.32,12.14);
			vec2 tc2=pos*tile;
			if(id==14)tc2.x+=mod(floor(tc2.y),2.)*.5;
			float mortar=seam2(tc2,vec2(.013,.033),deriv*tile);
			color=mix(color*(.958+.081*hash(floor(tc2))),vec3(.203,.185,.152),.48*mortar);
			ao-=.15*mortar;
		}
		if(!small&&close>.035 && id!=16){
			vec3 detail=texture(relief,tc).xyz*2.-1.;
			bump=vec3(detail.xy*close*.59,0.);
		}
		if(id==15){
			color*=.96+.075*sin(104.*pos.y+grit.g*7.);
			rough=.58;
		}
		if(id==16)ao*=.795;
	}
	float base=horizontal&&n.y>.65 ? 1. : .493;
	float shade=occluded*(base*(.4+.6*touch))*.676+skyShade*.265;
	if(id==11||id==18){shade*=.472;color*=1.216;}
	if(id==6||id==22||id==31)shade*=.2;
	if(n.y<-.55)shade+=.143;
	ao*=1.-clamp(shade*.717,0.,.61);
	color*=1.-clamp(shade*.742,0.,.68);
	if(!small&&(id==3||id==1||id==2||id==14||id==13||id==16)){
		float depth=smoothstep(.083,.915,texture(limestone,pos*vec2(.249,.068)).g*2.38);
		float damp=clamp((.127+wet*.123)*(1.-depth)+.168*occluded*touch,0.,.26);
		color*=vec3(1.-damp,1.-damp*.889,1.-damp*.836);
	}
	vec3 perturb=horizontal?vec3(bump.x,0.,bump.y):(an.x>an.z?vec3(0.,bump.y,bump.x):vec3(bump.xy,0.));
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(perturb,0.)).xyz);
	ALBEDO=clamp(color*(1.-low*(horizontal?.012:.164)),vec3(.0017),vec3(.935));
	ROUGHNESS=rough;
	SPECULAR=spec;
	METALLIC=metal;
	AO=clamp(ao,0.,1.);
	float field=roof.a*night*(1.-smoothstep(7.8,12.88,wp.y));
	vec3 indirect=(vec3(.229,.186,.104)+color*.382)*field*(.324+shadow.b*.99);
	EMISSION=em+indirect;
}
