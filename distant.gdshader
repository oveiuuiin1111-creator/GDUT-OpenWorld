shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform vec4 dye : source_color = vec4(.77,.81,.83,1.);
void fragment(){
 vec3 base=COLOR.rgb;
 vec3 linear=mix(base/12.92,pow((base+.055)/1.055,vec3(2.4)),step(vec3(.04045),base));
 ALBEDO=linear*mix(vec3(1.),dye.rgb,COLOR.a);
 SPECULAR=.22;
 ROUGHNESS=.78;
 NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}
