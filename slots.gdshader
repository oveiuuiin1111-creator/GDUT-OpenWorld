shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D bounce : filter_linear,repeat_disable;
varying vec3 metal;

// Three rows of rounded through-slots. Coordinates are in metres, so the holes
// retain their size as the viewer walks around and above the frame.
void vertex(){
	metal=COLOR.rgb*COLOR.rgb*(.62+.38*COLOR.rgb);
}
void fragment(){
	vec2 uv=UV2-vec2(.9085,.106);
	vec2 p=vec2(uv.x+.304*uv.y,uv.y);
	vec2 spacing=vec2(.0312,.066);
	vec2 cell=mod(p+.5*spacing,spacing)-.5*spacing;
	float d=length(vec2(cell.x,max(abs(cell.y)-.015,0.)))-.00282;
	d=max(d,abs(uv.x)-.895);
	float width=max(.0003,fwidth(p.x)*.57);
	float fade=1.-smoothstep(.0025,.0075,width);
	float edge=mix(.947, .125+.875*smoothstep(-width*.15,width*1.1+.0016,d),fade);
	float signed_hole=mix(.0002,d,fade);
	vec3 irr=texture(bounce,UV).rgb;
	if(signed_hole<-.0002)discard;
	irr=irr*irr*4.;
	vec3 lit=metal*(irr*vec3(.746,.798,.865)+vec3(.012,.014,.020));
	ALBEDO=lit*edge;
}