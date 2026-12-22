shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D shelter : filter_nearest,repeat_disable;
uniform float amount = 0.;
uniform float clock = 0.;
uniform float light = 1.;
uniform vec2 wind = vec2(1.15,.34);
uniform float cell_size = 1.21875;
varying float strength;
varying flat float flake;
varying flat float flash;
float roof(vec2 v) {
 vec2 cell=mod(floor(v/cell_size),vec2(32.));
 return textureLod(shelter,(cell+.5)/32.,0.).r;
}
void vertex(){
 vec4 key=INSTANCE_CUSTOM;
 vec3 eye=INV_VIEW_MATRIX[3].xyz;
 float speed=9.44+key.w*4.3;
 float period=12.7;
 float spread=34.;
 vec2 origin=eye.xz;
 // A stable periodic field moves independently of the view and the character.
 // The dry halo around the nearest glass suppresses drops inside the car.
 float splash=step(.82,key.w);
 vec2 drift=wind*(1.-splash);
 vec2 v=mod(key.xy*spread+drift*clock-origin+spread*.5,vec2(spread))-spread*.5;
 vec2 pos=origin+v;
 float h=roof(pos);
 float d=length(v);
 float ground_time=fract(key.z*41.7+clock*(1.81+1.6*key.x));
 float y=eye.y-4.+mod(key.z*period-clock*speed-eye.y+4.,period);
 float half_size=.057+key.x*.056;
 float fade=(1.-smoothstep(11.,16.9,d))*smoothstep(.75,2.86,d);
 vec3 right=INV_VIEW_MATRIX[0].xyz;
 vec3 delta=vec3(-wind.x/speed,1.,-wind.y/speed);
 vec3 offset=delta*(VERTEX.y*half_size*2.)+right*VERTEX.x*clamp(.0087+.00186*d,.009,.033);
 strength=fade*smoothstep(h+.05,h+.36,y)*amount*(.132+.221*key.y);
 flake=splash;
 flash=ground_time;
 if(splash>.5){
  y=h+.022;
  float r=.03+.195*ground_time;
  offset=vec3(VERTEX.x,0.,VERTEX.y)*r;
  strength=(1.-ground_time)*.39*fade*amount*(1.-smoothstep(5.,9.,abs(eye.y-y)))*step(y,eye.y+.1);
 }
 // Convert the world-space particle position into the local multimesh basis.
 VERTEX=vec3(pos.x,y,pos.y)+offset-MODEL_MATRIX[3].xyz;
}
void fragment(){
 float shape=1.-smoothstep(.065,.5,abs(UV.x-.5));
 shape*=smoothstep(.0,.28,UV.y)*(1.-smoothstep(.53,1.,UV.y));
 if(flake>.5){
  float r=length(UV-.5);
  shape=1.-smoothstep(.018,.118,abs(r-.326));
 }
 ALBEDO=mix(vec3(.28,.42,.56),vec3(.71,.82,.91),light);
 ALPHA=strength*shape;
}