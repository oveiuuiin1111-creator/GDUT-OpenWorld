shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform vec4 dye : source_color = vec4(.78,.83,.79,1.);
void fragment(){
	vec2 t=UV*vec2(965.,832.);
	float fibers=.5+.5*sin(t.y*6.283+1.12*sin(3.142*t.x))*sin(t.x*3.142);
	float near=1.-smoothstep(.35,1.65,length(fwidth(t)));
	float marl=.97+.018*sin(t.y*.11+sin(t.x*.046))+.012*sin(t.x*.27+t.y*.3);
	ALBEDO=dye.rgb*marl*(1.+(fibers-.5)*.19*near);
	SPECULAR=.185;
	ROUGHNESS=.83;
	NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}
