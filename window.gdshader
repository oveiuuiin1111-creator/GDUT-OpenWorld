shader_type spatial;
render_mode cull_disabled;
void fragment(){
	ALBEDO=vec3(.065,.085,.107);
	ALPHA=.43+pow(1.-abs(dot(NORMAL,VIEW)),3.)*.31;
	METALLIC=.36;
	SPECULAR=.39;
	ROUGHNESS=.132;
	NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}
