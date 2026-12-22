extends Node3D
var sun:=DirectionalLight3D.new()
var env:=Environment.new()
var sky:=ShaderMaterial.new()
var hour:=16.1
var overcast:=0.
var compact:=false
var sky_state:=Vector3.INF

func setup(mobile:bool) -> void:
	compact=mobile
	var skybox:=Sky.new()
	sky.shader=preload("res://weather.gdshader")
	sky.set_shader_parameter("sky_photo",preload("res://data/maps/day.hdr"))
	skybox.sky_material=sky
	env.sky=skybox
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.17
	env.tonemap_white=5.8
	env.fog_enabled=true
	env.fog_density=.00115
	env.fog_light_color=Color(.71,.813,.87)
	env.fog_sun_scatter=.16
	env.fog_sky_affect=.19
	env.ssao_enabled=not mobile and RenderingServer.get_current_rendering_method()=="forward_plus"
	env.ssao_radius=1.62
	env.ssao_intensity=2.35
	env.ssao_power=1.34
	env.ssao_light_affect=.49
	env.ssil_enabled=false
	env.ssil_radius=3.1
	env.ssil_intensity=.9
	env.glow_enabled=not mobile
	env.glow_intensity=.33
	env.glow_bloom=.035
	env.glow_hdr_threshold=1.52
	var light:=WorldEnvironment.new()
	light.environment=env
	add_child(light)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=83. if mobile else 157.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.29
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_pancake_size=75.
	sun.shadow_bias=.073
	sun.shadow_normal_bias=1.92
	sun.shadow_reverse_cull_face=true
	sun.light_angular_distance=0.
	sun.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(sun)
	time_of_day(hour,overcast)

func time_of_day(h:float, cloud:float) -> void:
	hour=h
	overcast=cloud
	var a:float=(h-6.35)*PI/12.8
	var day:=smoothstep(-.12,.205,sin(a))
	var warm:=1.-smoothstep(.12,.78,sin(a))
	sun.rotation=Vector3(-maxf(.077,sin(a)*1.21),-a+1.12,.0)
	sun.light_energy=lerpf(.09,2.18,day)*(1.-cloud*.81)
	sun.light_color=Color(.54,.66,.93).lerp(Color(1.,.966,.904).lerp(Color(1.,.658,.382),warm),day)
	env.ambient_light_energy=lerpf(.3,.63,day)+cloud*.125
	env.fog_light_energy=lerpf(.11,1.09,day)
	# Updating unchanged sky uniforms forces a refresh of the environment map.
	if cloud!=sky_state.x or absf(day-sky_state.y)>.009 or absf(warm-sky_state.z)>.014:
		sky_state=Vector3(cloud,day,warm)
		sky.set_shader_parameter("clouds",cloud)
		sky.set_shader_parameter("daylight",day)
		sky.set_shader_parameter("late",warm)
	env.tonemap_exposure=lerpf(1.8,1.12,day)
