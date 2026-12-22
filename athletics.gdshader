shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D rubber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granular : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shelter : filter_linear_mipmap, repeat_disable;
uniform vec2 clouds=vec2(0.);
uniform bool small=false;
varying vec2 xy;
varying flat float code;
varying float near_factor;
void vertex(){
	xy=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	code=round(COLOR.a*255.);
	near_factor=1.-smoothstep(23.,small?43.:107.,length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz));
}
float stripe(float d,float width,float fw){
	// Preserve coverage of even a 50 mm court line oblique to the camera.
	float w=max(width,fw*.485);
	return (1.-smoothstep(w-fw*.475,w+fw*.475,abs(d)))*min(1.,width/max(.001,w));
}
float frame(vec2 p,vec2 half_size){
	vec2 q=abs(p)-half_size;
	return abs(max(q.x,q.y));
}
float soccer(vec2 p,vec2 half_size,float fw){
	// Fold into quadrants to avoid seams at the centre line.
	vec2 q=abs(p);
	float r=max(q.x-half_size.x,q.y-half_size.y);
	float d=min(abs(r),min(q.y,abs(length(q)-9.15)));
	float goal=half_size.y-q.y;
	d=min(d,frame(vec2(q.x,goal-8.25),vec2(20.16,8.25)));
	d=min(d,frame(vec2(q.x,goal-2.75),vec2(9.16,2.75)));
	float penalty=length(vec2(q.x,goal-11.));
	d=min(d,max(0.,penalty-.085));
	d=min(d,max(0.,length(q)-.118));
	if(goal>16.5)d=min(d,abs(penalty-9.15));
	d=min(d,abs(length(q-half_size)-1.));
	return stripe(d,.062,fw)*(1.-smoothstep(.061,.071+fw,r));
}
void fragment(){
	vec2 p=abs(UV);
	vec2 fw=max(fwidth(UV),vec2(.0005));
	float coverage=max(.0023,.56*(fw.x+fw.y));
	float wet=clouds.x;
	vec2 light_uv=xy.x< -664. ? (xy+vec2(1024.,160.))*1.944+vec2(1304.,1013.) : (xy.yx+vec2(-149.,636.))*1.952+vec2(1304.,1709.);
	vec4 shadow=texture(shelter,light_uv/2048.);
	float coarse=texture(rubber,xy*.117).g;
	float fine=texture(granular,xy*1.39).r;
	vec3 field=vec3(.024,.151,.085);
	float lines=0.;
	float grass=0.;
	int id=int(code+.2);
	if(id==34){
		// A blue playing area, green aprons, two-tone key and centre circle.
		float centre=length(p);
		float side=max(p.x-7.5,p.y-14.);
		float key=max(p.x-2.45,abs(p.y-11.1)-2.9);
		float k=smoothstep(-coverage*.54,.001+coverage*.54,min(key,centre-1.8));
		field=mix(vec3(.025,.14,.087),vec3(.018,.066,.146),k*(1.-smoothstep(-.02,.02,side)));
		float free=length(p-vec2(0.,8.2));
		float basket=length(p-vec2(0.,12.425));
		float d=min(min(abs(side),p.y),min(abs(centre-1.8),abs(key)));
		// FIBA three-point arc and short straight sides.
		d=min(d,p.y>11.0?abs(p.x-6.604):abs(basket-6.756));
		if(p.y<8.2)d=min(d,abs(free-1.8));
		if(p.y<12.425)d=min(d,abs(basket-1.255));
		else if(p.y<12.86)d=min(d,abs(p.x-1.255));
		if(p.x>2.45&&p.x<2.61){
			float ticks=min(min(abs(p.y-9.17),abs(p.y-10.087)),min(abs(p.y-11.092),abs(p.y-12.29)));
			d=min(d,ticks);
		}
		lines=stripe(d,.034,coverage)*(1.-smoothstep(.033,.045+coverage,side));
	}else{
		bool oval=id==35||id==36;
		if(oval){
			// Retain the two extended straights at the central field and
			// the single west extension at the National Defence ground.
			float bowl=length(vec2(p.x,max(0.,p.y-42.19)));
			float r=bowl-36.501;
			bool ext=(UV.x<=0.||id==35)&&p.y<72.02&&p.x>36.51;
			if(ext)r=min(r,p.x-36.501);
			float outline=abs(r-4.88)-4.88;
			float track=1.-smoothstep(-.03-coverage*.54,.03+coverage*.54,outline);
			field=mix(field,vec3(.385,.043,.021),track);
			float q=abs(fract(r/1.22+.5)-.5)*1.22;
			float lane=stripe(q,.03,p.y<42.17?fw.x:coverage);
			if(ext && p.y>42.19){
				float u=abs(fract((bowl-36.5)/1.22+.5)-.5)*1.22;
				if(bowl<46.28)lane=max(lane,stripe(u,.03,coverage));
			}
			if(p.y>41.968&&p.y<42.416)lane=max(lane,stripe(p.y-42.19,.053,coverage));
			if(ext)lane=max(lane,stripe(p.y-68.028,.049,coverage));
			if(p.y<42.19&&p.y>21.1&&p.y<21.36)lane=max(lane,stripe(p.y-21.229,.032,coverage));
			lines=lane*(1.-smoothstep(.028,.04+coverage,outline));
			grass=1.-smoothstep(36.22-coverage*.49,36.33+coverage*.49,bowl);
		}else{
			grass=1.;
		}
		vec2 half_size=vec2(33.36,52.5);
		lines=max(lines,soccer(UV,half_size,coverage));
		vec3 lawn=texture(turf,xy*.26).rgb;
		vec3 sod=vec3(.086,.194,.047);
		if(id==35)sod=vec3(.095,.159,.038);
		else if(id==40)sod=vec3(.043,.205,.122);
		sod*=mix(vec3(.62),vec3(1.53),clamp(lawn*2.2,vec3(.1),vec3(1.)));
		sod*=.931+.063*smoothstep(.1,.91,fract((UV.y+52.5)/9.545));
		sod*=.875+.269*smoothstep(.094,.543,coarse);
		field=mix(field,sod,grass);
	}
	float coat=(.852+.483*coarse)*mix(.98,.793+.773*fine,near_factor);
	if(!small&&near_factor>.06){
		float aggregate=texture(rubber,xy*3.14).r;
		float wear=smoothstep(.176,.496,texture(granular,xy*.283).r);
		coat*=1.+near_factor*(.267*aggregate-.057+.119*wear-.028);
		if(id==34){
			float use_zone=(1.-smoothstep(.32,1.798,abs(length(p-vec2(0.,12.425))-1.572)));
			coat*=1.+.069*wear+.059*use_zone;
		}
	}
	field*=coat;
	vec3 paint=mix(vec3(.75,.732,.643),vec3(.913,.917,.85),.3+.53*near_factor);
	field=mix(field,paint*coat,lines*(.881+.113*near_factor));
	float damp=wet*(.43+.412*smoothstep(.128,.54,coarse));
	field*=1.-damp*.216;
	float ao=clamp(1.-shadow.r*.546-shadow.b*.201,.417,1.);
	ALBEDO=field*ao;
	SPECULAR=.29+.15*damp;
	ROUGHNESS=.871-.38*damp+.057*grass;
	AO=ao;
	EMISSION=(.164*field+vec3(.061,.048,.035))*shadow.a*clouds.y;
}
