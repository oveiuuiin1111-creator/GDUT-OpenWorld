shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D cards : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D irradiance : filter_linear_mipmap, repeat_disable;
uniform sampler2D oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 field_uv = vec4(0.);
uniform vec4 field_clip = vec4(0.,0.,1.,1.);
varying vec3 world;
varying vec3 wn;
varying vec3 pigment;
varying flat int surface;

float cell_seed(vec2 uv) {
	vec3 p = fract(vec3(uv.xyx) * vec3(.17,.113,.243));
	p += dot(p, p.zxy + 31.37);
	return fract((p.x + p.y) * p.z);
}
float mortar(vec2 uv, float width) {
	vec2 dist = abs(fract(uv+.5)-.5);
	vec2 aa = max(fwidth(uv), vec2(.0001));
	vec2 field = smoothstep(vec2(width)-aa*.55,vec2(width)+aa*.55,dist);
	return mix(1.,field.x*field.y,1.-smoothstep(.046,.27,max(aa.x,aa.y)));
}
void vertex(){
	surface = int(COLOR.a*255.+.5);
	if (surface==20) {
		float angle = TIME*1.57 + MODEL_MATRIX[3].x;
		mat2 spin = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		VERTEX.xz = spin*VERTEX.xz;
		NORMAL.xz = spin*NORMAL.xz;
	}
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	// The arcade cornice from the outer shell terminates at 14.4025 m.
	// Bring only the 4F stone finish above it. Keep the load-bearing
	// 14.400 m slab, physics, columns, stair nose and walls untouched.
	if (surface==31 && abs(world.y-14.4)<.002) {
		VERTEX.y+=.006;
		world.y+=.006;
	}
	wn = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	pigment = pow(max(COLOR.rgb, vec3(.02)), vec3(2.2));
}
void fragment() {
	vec3 axis = normalize(wn);
	vec3 an = abs(axis);
	vec2 p = an.y>.69 ? world.xz : (an.x>an.z ? world.zy : world.xy);
	vec3 c = pigment;
	float gloss = .69;
	float reflectance = .36;
	float metal = 0.;
	float ao = 1.;
	float fill = .277 + .121*axis.y;
	vec3 warmth = vec3(1.,.919,.837);
	vec3 highlight = vec3(0.);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	float edge = pow(clamp(1.-dot(eye,axis),0.,1.),3.);
	vec2 light_uv = field_uv.xy + world.xz*field_uv.zw;
	vec2 lit = vec2(.601,0.);
	if (field_uv.z>0.) {
		lit = texture(irradiance,clamp(light_uv,field_clip.xy,field_clip.zw)).rg;
	}
	float ambient = clamp(.879+.209*lit.r+.096*lit.g,.814,1.18);
	float face = clamp(.84 + .19*axis.y + dot(axis.xz,vec2(.096,-.077)),.61,1.);
	c *= face*ambient;
	if (surface==31) {
		// Faint joints and mirrored local strips on the grey striped granite.
		vec2 hall = world.xz-vec2(-333.,205.);
		float band = abs(fract(hall.y*.486+.057)-.5);
		vec2 tile = p*vec2(.969,1.458);
		float gaps = mortar(tile,.0022);
		vec3 grain = texture(aggregate,p*.846).rgb;
		float shade = clamp(lit.r*1.645,.233,1.529);
		float stripe = smoothstep(.168,.178,band);
		float tone = .324+.184*stripe+.047*cell_seed(floor(tile));
		// The east listening lounge is finished with a continuous grey floor.
		bool lounge = world.y>9.5 && world.y<9.7 && hall.x>=15.1 && hall.y>-24.38 && hall.y<12.583;
		if(lounge) {
			tone=.379+.071*grain.g;
			gaps=1.;
		}
		c*=vec3(1.063,1.008,.984)*shade*tone*(.668+.692*grain.r)*(.724+.276*gaps);
		// Mirror the same per-level lamp field with no second camera.
		// A weak finish ripple should keep the projected strips continuous.
		vec2 wave = (texture(aggregate,p*.19).rg-.397)*.017;
		vec2 ray = (eye.xz+wave)/max(.052,eye.y);
		vec2 q = light_uv-ray*field_uv.zw*4.066;
		vec2 rv = clamp(q,field_clip.xy,field_clip.zw);
		float bounce = texture(irradiance,rv).g;
		float occluder = texture(irradiance,clamp(light_uv-ray*field_uv.zw*.49,field_clip.xy,field_clip.zw)).r;
		float silhouette = texture(irradiance,clamp(light_uv-ray*field_uv.zw*1.419,field_clip.xy,field_clip.zw)).r;
		float lobe = clamp(1.102*occluder + .62*silhouette,.121,1.164);
		float reach=1.-smoothstep(7.4,20.,length(ray));
		float room=1.-smoothstep(.0001,.0032,length(q-rv));
		vec2 reflected = hall-ray*4.066;
		float rib = mortar((reflected+vec2(0.,205.))*vec2(.361,5.734),.084);
		float light_reach = reach*room*min(1.,lobe*1.23);
		c*=mix(1.,lobe,(.39+.521*edge)*reach);
		c*=mix(1.,.741+.259*rib,light_reach);
		// Approximate reflected outlines of the 16 stone-clad columns from
		// libgrid.columns. Evaluate the nearby bay at the ray's median height.
		vec2 sample_at = hall-ray*1.35;
		vec2 centre = vec2((sample_at.x>0. ? 1. : -1.)*(abs(sample_at.x)<18.55 ? 12.38 : 24.72),
			sample_at.y<-.63 ? (sample_at.y<-16.2855 ? -22.688 : -9.883) : (sample_at.y<15.024 ? 8.624 : 21.424));
		vec2 inv = mix(vec2(-1.),vec2(1.),step(vec2(0.),ray))/max(abs(ray),vec2(.0001));
		vec2 t = (hall-centre)*inv;
		vec2 half_depth = vec2(.517,.462)*abs(inv);
		vec2 enter = t-half_depth;
		vec2 leave = t+half_depth;
		float h = max(enter.x,enter.y);
		float delta = min(leave.x,leave.y)-max(0.,h);
		float casing = smoothstep(-.052,.052,delta)*(1.-smoothstep(3.84,4.16,h))*reach;
		float plinth = smoothstep(.193,.349,h);
		float belt = 1.-smoothstep(.055,.169,abs(h-.932));
		float glimmer = (enter.x>enter.y ? .199 : .142)*(.573+.427*plinth-.255*belt);
		float polar = (.316+.545*edge)*casing;
		c=mix(c,vec3(1.,.937,.843)*glimmer*shade,polar);
		highlight=vec3(1.,.929,.843)*bounce*(.632+1.37*edge)*shade*light_reach*(1.-casing);
		if(lounge) {
			float xspan = hall.x-ray.x*1.845;
			float sheen=smoothstep(26.148,28.547,xspan)*(1.-smoothstep(28.581,32.91,xspan));
			highlight+=vec3(.359,.229,.023)*sheen*edge*reach;
		}
		gloss=.168+.204*grain.g;
		reflectance=.301;
		fill=.236*shade+.048;
	} else if (surface==32 || surface==37) {
		// Aluminium blade soffit with a second, offset row of inner webs.
		vec2 uv = world.xz*vec2(.361,5.734);
		if (surface==37) uv=world.zx*vec2(.373,7.128);
		float edge_dist = abs(fract(uv.y+.5)-.5);
		float sharp = 1.-smoothstep(.127,.563,fwidth(uv.y));
		float blade = smoothstep(.056,.095,edge_dist);
		float bridge = smoothstep(.008,.016,abs(fract(uv.x)-.5));
		float detail = (.233+.844*blade)*(.572+.439*bridge);
		detail *= .909+.17*fract(uv.y+.5);
		// Grazing views reveal the dark recesses between aluminium blades.
		float grazing = surface==37 ? abs(eye.x) : abs(eye.z);
		float openness = 1.-.51*grazing;
		float blade_gap = mix(.313,.067,openness*openness);
		float slat = smoothstep(blade_gap-.053,blade_gap+.045,edge_dist);
		float profile = mix(.294+.586*openness,detail*(.217+.856*slat),sharp);
		c *= profile*vec3(1.05,1.,.978);
		fill=.424+.28*lit.g;
		gloss=.478;
		metal=.078;
	} else if (surface==33) {
		vec3 reflected = reflect(-eye,axis);
		float horizon = smoothstep(-.077,.421,reflected.y);
		float line = mortar(vec2(atan(reflected.z,reflected.x+.001)*2.62,reflected.y*3.712),.031);
		c = mix(c*vec3(.478,.504,.499),vec3(.391,.558,.642),horizon*.591)*(.799+.201*line);
		gloss=.182;
		reflectance=.618;
		metal=.294;
		fill=.397;
		highlight=vec3(.21,.34,.366)*edge;
	} else if (surface==34) {
		vec2 cut=p*vec2(.918,1.668);
		float band=smoothstep(.301,.325,abs(fract(p.y*.488)-.5));
		vec3 dust=texture(aggregate,p*.72).rgb;
		vec3 grit=texture(aggregate,p*3.82).rgb;
		c*=.594+.68*dust.r+.469*grit.g;
		c*=(.806+.183*band)*(.758+.242*mortar(cut,.006));
		gloss=.304;
		reflectance=.458;
		c*=vec3(.891,.815,.751);
		fill=.354;
		highlight=vec3(.036,.043,.05)*edge;
	} else if (surface==35) {
		vec2 plane=world.xz*.124;
		float air=texture(aggregate,plane*.34).r;
		c*=.783+.771*air;
		gloss=.497;
		fill=1.876;
		warmth=vec3(.962,.993,1.);
	} else if (surface==38) {
		float mullion = smoothstep(.014,.024,abs(fract(UV.x+.5)-.5));
		float scroll = cell_seed(floor(world.xz*.087));
		float shutter = UV.y*31.214;
		float blade = 1.-smoothstep(.102,.837,fwidth(shutter));
		float guilloche = smoothstep(.035,.112,fract(shutter))*mix(.663,1.,fract(shutter));
		vec3 light = vec3(.442,.638,.713)*(.784+.482*UV.y);
		vec3 slat = mix(vec3(.564,.598,.584),light,guilloche);
		vec3 screen = mix(vec3(.382,.477,.538),slat,blade);
		// The opaque blind admits light, with the room's sky controlling
		// the reflected part. Keep this backlight weak enough after dusk.
		screen*=.839+.204*smoothstep(.09,.89,UV.y);
		float shade = smoothstep(.18,.288,UV.y)*.084+.754;
		c = mix(vec3(.057,.073,.087),screen*shade,mullion);
		c*=.923+.107*scroll;
		gloss=.279;
		fill=.163+.125*UV.y;
		reflectance=.413;
		warmth=vec3(1.,.992,.978);
		highlight=vec3(.12,.138,.141)*edge;
	} else if (surface==39) {
		vec2 offset=world.xz-vec2(-354.876,204.784);
		float r=length(offset);
		float n=clamp(floor((r-1.921)/.368+.5),0.,7.);
		float radial=abs(r-1.921-n*.368);
		float spokes=28.+6.*n;
		float turn=atan(offset.y,offset.x+.0001)*.159154943*spokes;
		float tangent=abs(fract(turn+.5)-.5)*r*6.283185307/spokes;
		float aa=.011+min(.053,fwidth(r)*.527);
		float glint=1.-smoothstep(.066-aa,.074+aa,length(vec2(tangent,radial)));
		c=pigment*.783;
		fill=.511;
		gloss=.503;
		highlight=vec3(1.52,1.425,1.25)*glint;
	} else if (surface==22) {
        c = texture(cards,UV).rgb*ambient;
        c *= .946+.175*texture(aggregate,p*.69).r;
        fill=.455;
        gloss=.411;
        reflectance=.392;
     } else if (surface==23) {
        // Deep metal egg-crate suspended ceiling. Filter the cells beyond Nyquist.
        vec2 grid = world.xz*3.734;
        float rails = 1.-mortar(grid,.049);
        vec2 q = grid + eye.xz*.114/max(.17,abs(eye.y));
        float pocket = mortar(q,.07)*.52+.48;
        c = mix(vec3(.04,.045,.049)*pocket, pigment,rails);
        gloss=.63;
        fill=.345+rails*.207;
    } else if (surface==24) {
        float dirt=dot(texture(aggregate,p*vec2(.8,.67)).rgb,vec3(.26,.53,.21));
        float grain=texture(aggregate,p*vec2(2.66,3.)).g;
        float vein=1.-smoothstep(.0,.083,abs(dirt+.33*grain-.472));
        c = c*(.644+grain*2.012)+vec3(.234,.166,.117)*vein*.427;
        c *= .842+.212*mortar(p/vec2(.7,.46),.006);
        gloss=.237;
        fill=.36;
        reflectance=.504;
        highlight=vec3(.086,.084,.075)*edge;
    } else if (surface==25) {
        vec2 coord=vec2(p.x+p.y,p.x-p.y)*9.574;
        float cut=mortar(coord,.074);
        float hole=1.-smoothstep(.24,.317,length(fract(coord)-.5));
        float k=1.-cut*hole*(1.-smoothstep(.141,.677,fwidth(coord.x)));
        c=mix(vec3(.174,.112,.048),pigment,k);
        gloss=.427;
        fill=.667;
    } else if (surface==26) {
        float t = p.y*15.263;
        float wave=fract(t);
        c *= mix(1.,.571+.638*smoothstep(.026,.76,wave),1.-smoothstep(.132,.489,fwidth(t)));
        gloss=.623;
        fill=.536;
    } else if (surface==29) {
        // Cross-wound woven pendants. The grille fades smoothly at distance.
        vec2 plane = vec2(atan(axis.x,axis.z+.0001)*.159154943,asin(clamp(axis.y,-1.,1.))*.318309886);
        vec2 fibre = vec2(plane.x+plane.y*.369,plane.x*.774-plane.y*.733)*47.;
        float strands = 1.-mortar(fibre,.133);
        float rough = .532+.537*cell_seed(floor(fibre*.34));
        float f = mix(rough,1.,smoothstep(.36,1.,fwidth(fibre.y)));
        float center = pow(max(.0,dot(eye,axis)),34.);
        c = mix(vec3(.982,.672,.301),vec3(.674,.414,.176),strands)*f;
        gloss=.794;
        fill=1.22;
        highlight=vec3(.924,.844,.638)*center;
    } else if (surface==30) {
        vec3 weather=texture(aggregate,p*.532).rgb;
        vec2 stone=p*vec2(3.65,12.32);
        stone.x+=.5*mod(floor(stone.y),2.);
        float brick=mortar(stone,.035);
        float patina=.68+.504*cell_seed(floor(stone));
        c=mix(vec3(.369,.299,.208),c*patina*(.597+weather.r),brick);
        gloss=.757;
        fill=.316;
    } else if (surface==28) {
        // Low-cost local reflection of the continuous amber counter and spaced plinths.
        vec2 tile=p*1.257;
        float grout=mortar(tile,.0041);
        vec3 grain=texture(aggregate,p*.648).rgb;
        vec2 ray=eye.xz/max(.135,eye.y);
        vec2 sample_pos=UV-(ray+vec2(.08,-.127)*(grain.xy-.343))*.766;
        float blur=.118+min(.694,length(ray)*.043);
        float strip=exp(-pow(abs(sample_pos.x-.19)/blur,1.56));
        float panel=abs(fract(sample_pos.y/1.7235+.5)-.5);
        float edge_light=.782+.317*smoothstep(.259,.469,panel);
        float pool=exp(-.649*max(.0,UV.x-.17));
        c*=.638+.683*grain.r;
        c*=.756+.246*grout;
        c*=.478+.887*lit.r;
        highlight=vec3(1.,.524,.179)*(.308*strip*edge_light+.179*pool);
        fill=.346;
        reflectance=.427;
        gloss=.211+.17*grain.g;
    } else if (surface==27) {
        float shade=lit.r;
        vec2 coord=vec2(p.x*4.93,p.y*.714);
        coord.y+=.378*floor(coord.x);
        vec3 grain=texture(oak,vec2(p.x*.51,p.y*.244)).rgb;
        c*=mix(vec3(1.),clamp(grain*2.65,vec3(.328),vec3(1.421)),.681);
        c*=clamp(shade*1.645,.24,1.57)*(.839+.149*mortar(coord,.007));
        vec2 beacon = light_uv - eye.xz*field_uv.zw*3.743/max(.069,eye.y);
        float lamp=texture(irradiance,clamp(beacon,field_clip.xy,field_clip.zw)).g;
        highlight=vec3(.95,.674,.362)*(.074+.087*edge)*lamp*shade;
        gloss=.356;
        fill=.493*shade+.11;
    } else if (surface==21) {
		vec2 q = fract(world.xz * 7.35)-.5;
		float radius = length(q);
		float ang = atan(q.y,q.x+.0001);
		float edge_star = .273+.086*cos(ang*5.);
		float aa = min(.14,.003+fwidth(radius));
		float lum = 1.-smoothstep(edge_star-aa,edge_star+aa,radius);
		c = mix(vec3(.049,.061,.091),vec3(.422,.703,.967),lum);
		fill = .39+lum*1.235;
	} else if(surface==8 || surface==9 || surface==18) {
		c = texture(cards,UV).rgb;
		fill = surface==8 ? .42 : (surface==9 ? 1.16 : 1.61);
		gloss = .45;
		reflectance = .21;
		warmth = vec3(1.,.995,.97);
	} else if(surface>=14 && surface<=17) {
		float shade = lit.r;
		ao = clamp(.36+shade,.3,1.);
		c *= clamp(shade*1.67,.16,1.52);
		vec2 axis_uv = p*(surface==16 ? 1.035 : (surface==15 ? 2. : 1.42));
		vec3 dust = texture(aggregate,p*.328).rgb;
		float grout = surface==17 ? 1. : mortar(axis_uv,surface==15?.0049:.0032);
		float grain = .951+.153*dot(dust,vec3(.32,.49,.19));
		c *= grain*(.962+.067*cell_seed(floor(axis_uv)))*(.58+.42*grout);
		gloss = mix(.71,(surface==16?.27:.33)+.14*dust.r,grout);
		reflectance = .374;
		fill = .404*shade+.104;
		// Reflection of the baked local lighting field against polished ceramic.
		// The floor and ceiling use one physical coordinate chart per level.
		vec2 water = vec2(dFdx(grain),dFdy(grain)) * .16;
		vec2 pshine = light_uv - (eye.xz+water)*field_uv.zw*3.74/max(.086,eye.y);
		float lamp = texture(irradiance,clamp(pshine,field_clip.xy,field_clip.zw)).g;
		highlight = vec3(1.,.916,.79) * (.021*lit.g + (.086+.37*edge)*lamp) * grout * ao;
	} else if(surface==1 || surface==7) {
		vec3 grain=texture(oak,p*vec2(.34,.62)).rgb;
		c*=mix(vec3(1.),clamp(grain*2.57,vec3(.37),vec3(1.51)),.56);
		gloss = surface==1 ? .51 : .355;
		metal = surface==7 ? .41 : 0.;
		reflectance = .39;
	} else if(surface==2) {
		metal=.54;
		gloss=.315;
		reflectance=.6;
		fill=.23+.106*axis.y;
		highlight = vec3(.138,.149,.145) * (.32+edge) * (.5+.5*axis.y+.45*lit.g);
		c*=.93+.164*texture(aggregate,p*1.72).r;
	} else if(surface==3) {
		fill=2.31;
		c=pigment;
		gloss=.358;
	} else if(surface==10) {
		fill=1.237;
		c=pigment;
		gloss=.282;
	} else if(surface==12) {
		metal=.24;
		gloss=.147;
		reflectance=.63;
		fill=.29;
	} else if(surface==5) {
		gloss=.89;
		reflectance=.26;
		c*=.92+.22*texture(aggregate,p*1.2).g;
	} else if(surface==4 || surface==13) {
		gloss=surface==4 ? .43 : .301;
		c*=.936+.18*texture(aggregate,p*.73).g;
		highlight = vec3(.069,.068,.054)*edge;
		reflectance=.44;
	} else if(surface==6 || surface==11 || surface==19) {
		vec3 stone=texture(aggregate,p*.5).rgb;
		float v=.911+.241*dot(stone,vec3(.28,.47,.25));
		c*=v;
		if(surface==6)c*=.69+.31*mortar(p*vec2(3.35,5.),.009);
		gloss=surface==6 ? .326 : (surface==19 ? .781 : .551);
	}
	// These bounded pages belong only to the library. Leave emissive
	// panels, signage and all four food halls on their original lighting.
	if(world.z>100. && surface<31 && surface!=3 && surface!=8 && surface!=9 && surface!=10 && surface!=18) {
		float indirect=clamp(.649+.31*lit.r+.156*lit.g,.677,.969);
		c*=vec3(1.027,.988,.953)*indirect;
	}
	ALBEDO=clamp(c,vec3(.002),vec3(.958));
	EMISSION=c*warmth*fill + highlight;
	METALLIC=metal;
	ROUGHNESS=gloss;
	SPECULAR=reflectance;
	AO=ao;
}