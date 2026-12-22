shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaves : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool palm;
uniform bool low;
varying vec3 pos;
varying vec3 tint;
varying float green;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	green=palm?0.:step(.0105,length(UV));
	if(!low && !palm && green<.5 && VERTEX.y<1.38){
		VERTEX.xz*=.73+.27*smoothstep(.0,1.38,VERTEX.y);
	}
	tint=COLOR.rgb*INSTANCE_CUSTOM.rgb;
	VERTEX.xz+=vec2(.021,.016)*green*min(1.,VERTEX.y*.39)*
		(sin(TIME*1.31+pos.x*.64+pos.z*.415)+.43*sin(pos.z*2.4-TIME*2.7));
}
void fragment(){
	vec3 col=tint;
	float a=1.;
	if(green>.5){
		vec4 petal=texture(leaves,UV);
		col*=petal.rgb*vec3(.661,.791,.877);
		float layer=.671+.301*smoothstep(3.1,12.7,pos.y);
		if(!low)col*=layer;
		a=petal.a;
		BACKLIGHT=vec3(.156,.276,.17)*col;
	} else if(!palm) {
		vec3 tex=texture(bark,vec2(pos.x+pos.z*.72,pos.y)*vec2(.89,.54)).rgb;
		col*=vec3(.21,.135,.084)*(.32+3.6*tex.g);
		if(!low&&pos.y<.84+.021*sin(pos.x*19.))col=mix(col,vec3(.436,.437,.404)*(.53+tex.g),.825);
		col*=.651+.349*smoothstep(.03,.55,pos.y);
	}
	ALBEDO=col;
	ALPHA=a;
	ALPHA_SCISSOR_THRESHOLD=.33;
	ROUGHNESS=.91;
	SPECULAR=.16;
}
