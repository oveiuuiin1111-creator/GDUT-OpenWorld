shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D con_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granite : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool batch;
uniform int surface_type;
uniform vec4 tone = vec4(1.0);
varying vec3 wp;
varying vec3 wn;
varying flat float mat_id;
varying vec3 albedo;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void vertex() {
	wp = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	albedo = COLOR.rgb*tone.rgb;
	mat_id = 0.;
	if(batch) {albedo *= INSTANCE_CUSTOM.rgb;mat_id=INSTANCE_CUSTOM.a;}
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 an = abs(n);
	vec2 u = an.y > .68 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	int id = int(mat_id + .5);
	vec3 col = max(albedo,vec3(.0015));
	float rough = .74;
	float spec=.34;
	float metal=0.;
	float ao=1.;
	vec3 bump=vec3(0.);
	vec2 tc=u*.45;
	vec3 stain=texture(concrete,tc).rgb;
	float mineral=clamp(dot(stain, vec3(.29,.58,.13))*2.4+.38,.65,1.32);
	if(id==17) {
		// Library only. The four 1.2 m lites on each storey line up with
		// the physical opening sashes. Positive X is east, positive Z south.
		vec2 q = vec2(an.x > an.z ? wp.z-205.0 : wp.x+333.0,wp.y) / vec2(1.648,1.2);
		vec2 coord = fract(q);
		vec2 pixel = max(fwidth(q),vec2(.0002));
		vec2 d = min(coord,1.-coord);
		vec2 cell = floor(q);
		float pane = hash(cell);
		float zone = hash(floor(q*vec2(1./3.,.25))+vec2(13.,1.));
		float visible = 1.-smoothstep(.35,1.0,max(pixel.x,pixel.y));
		// Silver edge behind a dark pressure cap. Integrate thin lines
		// over a pixel, then fade to their mean value at long distance.
		vec2 radius = vec2(.013,.017);
		vec2 edge = clamp(.5+(radius-d)/pixel,vec2(0.),vec2(1.))*min(vec2(1.),2.*radius/pixel);
		vec2 lip = clamp(.5+(1.55*radius-d)/pixel,vec2(0.),vec2(1.))*min(vec2(1.),3.1*radius/pixel);
		float mullion = max(edge.x,edge.y)*visible;
		float glint = max(0.,max(lip.x,lip.y)-max(edge.x,edge.y))*visible;
		float y = mod(q.y,4.);
		float shade = step(.26,zone)*smoothstep(.77+zone*.92,1.06+zone*.92,y);
		float blind = (.21+.79*step(.52,pane))*shade*visible;
		float above = smoothstep(.49,.53,coord.y)*blind;
		float weave = cos(q.x*76.)*(1.-smoothstep(.012,.044,pixel.x));
		vec3 film = mix(vec3(.027,.047,.083),vec3(.097,.163,.241),.32+.53*pane+.15*zone);
		float rim = 1.-abs(dot(normalize(NORMAL),VIEW));
		film = mix(film,vec3(.081,.139,.2),.41*rim*rim);
		col = mix(vec3(.062,.108,.169),film,visible);
		col += vec3(.093,.072,.048)*(.46*blind+.54*above)*(.92+.08*weave);
		col *= 1.-.72*mullion+.27*glint;
		metal = .26+.06*pane-.1*mullion;
		rough = .12+.043*zone+.079*blind+.21*mullion;
		spec = .71-.4*mullion;
		ao = 1.-.29*mullion;
		bump.xy = (vec2(pane-.5,zone-.5)*.031 + (coord-.5)*.018)*(1.-mullion)*visible;
	} else if(id==3 || id==20) {
		// Coated glass. Subtle variation between neighboring panes.
		col=mix(col*vec3(.33,.42,.52),vec3(.022,.057,.073),.39);
		metal=.24;
		rough=.16+.09*mineral;
		spec=.54;
	} else if(id==4 || id==7 || id==14 || id==15 || id==8 || id==9){
		metal=id==4 ? .58 : .03;
		rough=(id==4?.39:(id==14?.71:.5))+.08*(mineral-1.);
		col*=.93+.08*mineral;
		if(id==8 || id==9 || id==15){EMISSION=col*(id==15?1.6:.53);}
	} else if(id==6 || id==10){
		vec3 grain=texture(timber,tc.yx*vec2(.73,1.2)).rgb;
		col*=mix(vec3(1.),clamp(grain*2.28,vec3(.28),vec3(1.48)),.57);
		rough=.59;
	} else if(id==11 || id==19 || id==5 || surface_type==1){
		vec3 rock=texture(granite,tc).rgb;
		float v=clamp(dot(rock,vec3(.6,1.2,.4))+.39,.37,1.4);
		col*=mix(1.,v,id==19?.89:.49);
		bump=texture(stone_n,tc).rgb*2.-1.;
		bump.xy*=.46;
		rough=id==5?.49:.77;
	} else if(id==16){
		col=vec3(.035,.139,.119);
		rough=.17;spec=.56;
	} else if(id==12) {
		col*=.91+.08*mineral;
		rough=.93;spec=.18;
	} else {
		col*=mineral;
		bump=texture(con_n,tc).rgb*2.-1.;
		bump.xy*=.52;
		rough=.85;
		if(id==2 || id==13) {
			vec2 q=u*(id==2?vec2(4.15,11.5):vec2(4.08,13.6));
			q.x+=.5*mod(floor(q.y),2.);
			vec2 line=min(fract(q),1.-fract(q));
			vec2 aa=max(fwidth(q),vec2(.008));
			vec2 edge=smoothstep(vec2(.014,.036)-aa*.57,vec2(.03,.063)+aa*.55,line);
			float face=mix(1.,edge.x*edge.y,1.-smoothstep(.36,1.6,aa.y));
			vec3 mortar=mix(vec3(.18,.156,.133),col,.36);
			col=mix(mortar,col*(.92+.16*hash(floor(q))),face);
			rough=.84-.23*face;
			ao=.82+.18*face;
		}
	}
	float bottom=1.-smoothstep(.0,.64,wp.y);
	col*=1.-bottom*max(.0,1.-an.y)*(.19+.1*mineral);
	vec3 perturb=an.y>.68 ? vec3(bump.x,0.,bump.y) : (an.x>an.z?vec3(0.,bump.y,bump.x):vec3(bump.xy,0.));
	NORMAL=normalize((FRONT_FACING?NORMAL:-NORMAL)+(VIEW_MATRIX*vec4(perturb,0.)).xyz);
	ALBEDO=clamp(col,vec3(.002),vec3(.88));
	ROUGHNESS=rough;METALLIC=metal;SPECULAR=spec;AO=ao;
}
