shader_type sky;
uniform sampler2D sky_photo : source_color,filter_linear_mipmap, repeat_enable;
uniform float clouds=0.;
uniform float daylight=1.;
uniform float late=0.;
void sky(){
	vec2 uv=SKY_COORDS;
	vec3 sky_tex=texture(sky_photo,uv).rgb;
	float v=max(0.,EYEDIR.y);
	vec3 day=min(sky_tex,vec3(5.1))*.91;
	day=mix(day,day*vec3(1.21,.88,.68),late*(1.-v));
	day=mix(day,vec3(.32,.37,.41)*(.85+.32*min(day.g,1.5)),clouds*.85);
	vec3 night=mix(vec3(.035,.047,.082),vec3(.003,.01,.028),pow(v,.46));
	COLOR=mix(night,day,daylight);
}