shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D bounce : filter_linear,repeat_disable;
uniform sampler2D keepsake : source_color, filter_linear, repeat_disable;
uniform bool has_keepsake = false;
uniform vec2 keepsake_scale = vec2(1.0);
uniform sampler2D graphics : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 visitor = vec3(0.0,-10.0,0.0);
uniform vec3 living = vec3(1.0);
varying vec3 position_local;
varying vec3 normal_local;
varying vec3 to_view;
varying flat int kind;
varying vec3 surface;
float hash2(vec2 xy) {
	vec3 p=fract(vec3(xy.xyx)*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
void vertex() {
	normal_local=NORMAL;
	kind=int(COLOR.a*255.0+0.5);
	surface=COLOR.rgb*COLOR.rgb*(.62+.38*COLOR.rgb)+.002;
	// Gather only the blue curtain and its rings, leaving the rod, closed glass
	// door, clothing, furniture and collision planes fixed.
	bool blue=kind==15 && VERTEX.z>4.85;
	bool clip=kind==5 && VERTEX.z>4.94 && VERTEX.y>2.27 && VERTEX.y<2.355;
	if(blue || clip) {
		float wide=mix(.246,1.,living.y);
		VERTEX.x=-1.415+(VERTEX.x+1.415)*wide;
		if(blue) {
			normal_local.x/=wide;
			VERTEX.y+=.008*(1.-living.y)*(1.-smoothstep(1.7,2.26,VERTEX.y));
		}
	}
	// Narrow discharge louvre closes as the blower stops.
	if(kind==1 && VERTEX.y>2.508 && VERTEX.y<2.559 && VERTEX.z>4.287 && VERTEX.z<4.316 && abs(VERTEX.x)<.375) {
		float angle=-.245*(1.-living.x);
		mat2 turn=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		vec2 origin=vec2(2.55,4.30);
		vec2 panel=turn*(VERTEX.yz-origin);
		panel.y-=.014*(1.-living.x);
		panel.x*=mix(1.58,1.,living.x);
		VERTEX.yz=panel+origin;
		normal_local.yz=turn*normal_local.yz;
	}
	if(kind==15) {
		float breeze=.013*sin(TIME*1.26+VERTEX.x*5.8+VERTEX.y*1.3)+.0045*sin(TIME*3.08+VERTEX.x*8.);
		float low=clamp(1.0-VERTEX.y*.445,0.0,1.0);
		VERTEX.z+=breeze*low*living.x;
		VERTEX.x+=.003*low*sin(TIME*1.72+VERTEX.y*1.1)*living.x;
	}
	position_local=VERTEX;
	to_view=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)-VERTEX;
}
float strip(vec3 p,vec3 refl,float z,float roughness) {
	vec3 off=vec3(-p.x,3.05-p.y,z-p.z);
	float t=clamp(dot(off,refl),0.,8.);
	float norm=roughness*(.42+t*.33);
	vec3 delta=off-refl*t;
	delta.z-=clamp(delta.z,-.558,.558);
	return norm*norm/(dot(delta,delta)+norm*norm+.0001);
}
void fragment() {
	vec3 p=position_local;
	vec3 n=normalize(normal_local)*(FRONT_FACING?1.0:-1.0);
	vec3 v=normalize(to_view);
	vec3 a=abs(n);
	vec2 q=a.y>.72 ? p.xz : (a.x>a.z?p.zy:p.xy);
	vec3 base=surface;
	vec4 sample_bounce=texture(bounce,UV);
	vec3 irr=sample_bounce.rgb*sample_bounce.rgb*4.;
	// Alpha stores the retained irradiance with the practical desk lights off,
	// derived from a second light bake. No extra texture sample in either state.
	if(living.z<1.) {
		float active=(1.-sample_bounce.a)*(1.-living.z);
		vec3 tint=p.x<0. && p.z>2.47 ? vec3(1.05,.962,.774) : vec3(.963,.991,1.022);
		irr*=clamp(vec3(1.)-active*tint,vec3(.063),vec3(1.));
	}
	if(living.y<.999 && p.z>5.082 && p.y<2.316 && p.x> -1.367 && p.x<.307) {
		// Re-expose the steel frame beneath the moving shade. Keep the exterior
		// wall and the glazing in the real courtyard lighting.
		float edge=-1.415+1.385*mix(.246,1.,living.y);
		float uncovered=smoothstep(edge-.08,edge+.084,p.x)*(1.-smoothstep(.67,1.,living.y));
		irr=max(irr,vec3(.249,.251,.26)*uncovered);
	}
	float sparkle=.018;
	float spread=.44;
	float self_light=0.0;
	vec3 gleam=vec3(1.);
	float fiber_fade=1.-smoothstep(.0007,.0035,length(fwidth(q)));
	if(kind==0 || kind==1) {
		// The finish stays matte on plaster. Local wear is restricted to step treads.
		float grains=.5-hash2(floor(q*524.));
		base*=1.+grains*fiber_fade*(kind==0?.069:.041);
		if(kind==1) {
			sparkle=.32;
			spread=.179;
			if(abs(abs(p.x)-.648)<.041 && abs(p.z-2.487)<.17 && p.y<1.537) {
				float abrasion=sin(p.z*167.)*sin(p.x*232.+5.*p.z);
				base*=.945+.036*abrasion;
			}
		}
	} else if(kind==2 || kind==16 || kind==17) {
		sparkle=kind==2?.76:.39;
		spread=kind==2?.105:.16;
		if(kind==16) base*=.927+.075*sin(485.*p.x+109.*p.y);
	} else if(kind==3) {
		vec3 grain=texture(oak,q.yx*vec2(.54,1.11)).rgb;
		base*=mix(vec3(1.),clamp(grain*vec3(2.48,2.93,3.8),vec3(.55),vec3(1.5)),.54);
		sparkle=.12;spread=.27;
	} else if(kind==4 || kind==14 || kind==15 || kind==18) {
		float warp=sin(q.x*3280.+.77*sin(q.y*2020.))*sin(q.y*2871.);
		float fluff=.985+.015*sin(q.x*332.+1.1*sin(183.*q.y));
		base*=mix(1.,fluff+.09*warp,fiber_fade);
		if(kind==14) {
			vec2 fabric=q*15.4+vec2(.59*p.z+.14*sin(39.*p.y),.17*sin(23.*p.x));
			vec2 f=abs(fract(fabric)-.5);
			float weave=smoothstep(.17,.19,f.x)+smoothstep(.21,.24,f.y);
			float stripe=smoothstep(.407,.445,max(f.x,f.y));
			base*=mix(.22,1.62,.5*weave)*(1.-.46*stripe);
			base*=.934+.066*hash2(floor(q*768.))*fiber_fade;
		} else if(kind==18) {
			float ring=abs(sin(UV2.x*12.1+cos(UV2.y*51.1)));
			base=mix(base,vec3(.67,.594,.407),.57*smoothstep(.83,.96,ring));
		} else if(kind==15) {
			float seam=abs(p.y-2.19);
			base*=.966+.034*sin(p.x*196.+p.y*8.);
			base*=.91+.09*smoothstep(.003,.012,seam);
		}
		float edge=clamp(1.0-abs(dot(n,v)),0.0,1.0);
		base+=base*.20*edge*edge;
	} else if(kind==5) {
		sparkle=.21;spread=.24;
	} else if(kind==6) {
		sparkle=.028;
	} else if(kind==7) {
		vec2 cell=(p.xz+vec2(.198,.05))/.454;
		vec2 dist=.5-abs(fract(cell)-.5);
		vec2 aa=clamp(fwidth(cell),vec2(.0005),vec2(.025));
		vec2 flatness=smoothstep(vec2(.0025)-aa*.38,vec2(.0045)+aa*.52,dist);
		float flat_tile=min(flatness.x,flatness.y);
		float dye=hash2(floor(cell));
		float grit=hash2(floor(p.xz*642.));
		base*=mix(.25,.92+.095*dye,flat_tile)*(1.+.069*(grit-.5)*fiber_fade);
		// Porcelain with a shallow rounded lip, a duller grout line and weak wash.
		vec2 bent=(.5-fract(cell))*vec2(1.-smoothstep(.001,.014,dist.x),1.-smoothstep(.001,.014,dist.y));
		n=normalize(n+vec3(-bent.x,0.,-bent.y)*.108);
		spread=.245;
		sparkle=.36*flat_tile;
		vec2 foot=(p.xz-visitor.xz)*vec2(2.03,1.74);
		irr*=1.-.4*(1.-smoothstep(.05,1.12,dot(foot,foot)))*(1.-smoothstep(.12,.68,abs(visitor.y)));
	} else if(kind==10) {
		vec2 r=abs(fract(UV2*vec2(72.,66.))-.5);
		vec2 aa=fwidth(UV2)*73.;
		float holes=(1.-smoothstep(.222,.3,min(.9,length(r))))*(1.-smoothstep(.32,.83,length(aa)));
		base*=1.-holes*.68;
		sparkle=.054;
	} else if(kind==11) {
		self_light=4.3;
		if(p.y<1.42) {
			float standby=p.y>1.18?.152:.003;
			self_light=mix(standby,4.3,living.z);
		}
	} else if(kind==12 || kind==13) {
		base=texture(graphics,UV2).rgb;
		if(kind==12 && p.y>2.4)irr=min(irr,vec3(.92));
		if(kind==13) {
			if(has_keepsake && p.y<1.32 && p.x>1.4 && p.z>3.5) {
				vec2 photo_uv=(p.zy-vec2(3.992,1.079))/vec2(.536,-.299);
				base=texture(keepsake,photo_uv*keepsake_scale+.5).rgb;
			}
			sparkle=.135;
			float power=p.y>2.4?living.x:living.z;
			vec3 off=p.y>2.4?vec3(.92,.94,.942):vec3(.006,.009,.014);
			base=mix(off,base,power);
			self_light=mix(1.,1.26+.02*sin(TIME*2.06),power);
		}
	} else if(kind==19) {
		base*=.84+.16*sin(q.x*448.);
	}
	vec3 r=reflect(-v,n);
	float sheen=strip(p,r,1.282,spread)+strip(p,r,3.516,spread);
	float fres=pow(clamp(1.-abs(dot(v,n)),0.,1.),4.);
	float exposure=.049+smoothstep(.013,.55,irr.g)*.78;
	gleam=vec3(1.,.963,.915)*sheen*exposure*sparkle*(.59+fres);
	vec3 lit=base*(irr*vec3(.759,.813,.891)+vec3(.012,.014,.019));
	if(self_light>0.)lit=base*self_light;
	ALBEDO=lit+gleam;
}
