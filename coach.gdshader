shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 paint: source_color = vec4(1.);
uniform vec4 dents = vec4(0.);
uniform float gloss = .25;
uniform float metal = .12;
uniform float lights = .0;
uniform bool lacquer = false;
varying float damage;
varying vec3 local;
void vertex(){
 local=VERTEX;
 vec4 w=vec4(smoothstep(1.28,2.16,-local.z),smoothstep(1.31,2.14,local.z),smoothstep(.55,.92,-local.x),smoothstep(.55,.92,local.x))*dents;
 w*=1.-smoothstep(.87,1.48,local.y);
 damage=clamp(dot(w,vec4(1.)),0.,1.);
 VERTEX.z+=.46*(w.x-w.y);
 VERTEX.x+=.192*(w.z-w.w);
 VERTEX.y+=damage*(.029*sin(local.x*23.+local.y*8.)+.018*sin(local.z*21.+local.x*11.)+.043);
}
void fragment(){
 vec3 normal=FRONT_FACING?NORMAL:-NORMAL;
 float grain=fract(sin(dot(floor(local*2100.),vec3(14.298,7.277,74.409)))*3181.12);
 float scuff=damage*smoothstep(.87,1.04,.29*grain+.6*sin(local.y*128.+local.z*11.)+.32);
 vec3 base=COLOR.rgb*paint.rgb;
 NORMAL=normal;
 ALBEDO=mix(base,vec3(.098,.091,.08),scuff);
 METALLIC=metal;
 ROUGHNESS=clamp(gloss+scuff*.57+.018*grain,.06,1.);
 SPECULAR=.47;
 if(lacquer){
  CLEARCOAT=.84;
  CLEARCOAT_ROUGHNESS=.126;
  ALBEDO*=1.+.32*pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.);
 }
 EMISSION=base*lights;
}
