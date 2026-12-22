shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float dusk=0.;
varying flat float label_type;
void vertex(){
	label_type=round(COLOR.a*255.);
}
void fragment(){
	vec4 label=texture(signs,UV);
	// The wire is in the same alpha-tested pass as direction signs.
	// Keep the campus masonry opaque so it retains early depth testing.
	vec2 wire=UV*vec2(10.,9.5);
	if(label_type>41.5){
		wire=vec2(UV.x+UV.y,UV.y-UV.x)*7.676;
	}
	vec2 w=max(fwidth(wire),vec2(.002));
	if(label_type>40.5){
		vec2 d=abs(fract(wire+.5)-.5);
		vec2 k=(1.-smoothstep(.033-w*.43,.034+w*.43,d))*(1.-smoothstep(.194,.553,w));
		vec3 metal=label_type>41.5&&label_type<42.5?vec3(.054,.091,.076):vec3(.654,.655,.616);
		if(label_type>42.5)k=(1.-smoothstep(.062-w*.47,.063+w*.47,d))*(1.-smoothstep(.263,.685,w));
		label=vec4(metal,max(k.x,k.y));
	}
	ALBEDO=label.rgb;
	ROUGHNESS=.48;
	METALLIC=.19;
	SPECULAR=.38;
	ALPHA=label.a;
	ALPHA_SCISSOR_THRESHOLD=.36;
	EMISSION=label.rgb*dusk*.093;
}
