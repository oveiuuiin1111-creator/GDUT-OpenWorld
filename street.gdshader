shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D ground_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tar : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tar_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tar_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lawn : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lawn_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slabs : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slabs_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int kind = 0;
uniform float wet = 0.;
varying vec3 world;

void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 xz=world.xz;
	vec2 uv=xz*.316;
	vec3 paint=COLOR.rgb;
	float rough=.86;
	vec3 col;
	vec3 nor=vec3(0.);
	float puddle=texture(tar,xz*.044).g;
	float gloss=0.;
	if(kind==0) {
		vec3 c=texture(ground_map, UV).rgb;
		if(c.g>c.r*1.32 && c.g>c.b*1.6){
			vec3 a=texture(lawn,uv*.94).rgb;
			vec3 b=texture(lawn,vec2(uv.y,-uv.x)*.4).rgb;
			col=mix(a,b,.27)*vec3(.68,1.12,.56);
			nor=texture(lawn_n,uv*.94).rgb*2.-1.;
			rough=.96;
		} else if(c.b>c.g*1.34 && c.b>c.r*2.){
			vec2 wave = vec2(sin(world.x*3.8+TIME*.85+world.z*3.),cos(world.z*4.+TIME*1.16+world.x*1.1));
			col=vec3(.025,.112,.124)*(.93+.09*wave.x);
			nor.xy=vec2(.083,.11)*wave;
			rough=.17;
		} else if(c.r>.36 && c.g>.32 && c.b>.28){
			col=mix(texture(slabs,uv).rgb, c,.28)*.79;
			nor=texture(slabs_n,uv).rgb*2.-1.;
			gloss=wet*.39;
		} else {
			col=c*(.77+puddle*.65);
			nor=(texture(tar_n,uv).rgb*2.-1.)*.34;
		}
	} else {
		vec3 a=texture(tar,uv).rgb;
		vec3 b=texture(tar,vec2(-uv.y,uv.x)*.395).rgb;
		nor=texture(tar_n,uv).rgb*2.-1.;
		vec3 packed=texture(tar_arm,uv).rgb;
		float variations=clamp(texture(tar,xz*.013).r*7.+.61,.65,1.26);
		col=kind==1?(mix(a,b,.19)*.886+paint*.14)*variations:paint*clamp(.78+a.r*1.54,.73,1.03);
		rough=clamp(.19+packed.g,.53,1.);
		AO=packed.r;
		nor.xy*=.62;
		if(kind==2){rough=.68;nor*=.6;}
		gloss=wet*(.45+.43*smoothstep(.025,.14,puddle));
	}
	ALBEDO=max(col,vec3(.005))*(1.-gloss*.31);
	NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(nor.x,0.,nor.y,0.)).xyz*.64);
	ROUGHNESS=mix(rough,.12,gloss);
	SPECULAR=.29+gloss*.24;
}
