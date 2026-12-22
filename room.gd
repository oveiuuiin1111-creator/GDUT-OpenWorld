extends Node3D
## West Seven. The parent sits on the threshold, +Z points into the room.
## Physics is persistent even while the room and its detail tiers are culled.
const Bounds=preload("res://bounds.gd")
const Lighting=preload("res://room.gdshader")
const Glass=preload("res://window.gdshader")
const Perforated=preload("res://slots.gdshader")
const Fan=preload("res://data/room/blower.wav")
const Bounce=preload("res://data/room/bounce.png")
const Graphics=preload("res://data/room/details.svg")
const Timber=preload("res://data/maps/white_oak_veneer.jpg")
const GROUPS={
	"street":preload("res://data/room/street.res"),
	"shell":preload("res://data/room/shell.res"),
	"slots":preload("res://data/room/slots.res"),
	"glazing":preload("res://data/room/glazing.res"),
	"joinery":preload("res://data/room/joinery.res"),
	"bedding":preload("res://data/room/bedding.res"),
	"furniture":preload("res://data/room/furniture.res"),
	"cloth":preload("res://data/room/cloth.res"),
	"detail":preload("res://data/room/detail.res"),
	"close":preload("res://data/room/close.res")
}
var sections:Dictionary={}
var surface:=ShaderMaterial.new()
var local_lamp:=OmniLight3D.new()
var mobile:=false
var active_tier:=-1
var previous:=Vector3.INF
var anchor:=Vector3.ZERO
var motor:=AudioStreamPlayer3D.new()
var fan_level:=-72.
var close_enough:=false
var host:Node
# Channels are fan, curtain (one = drawn), and workstations. Owned by the host
# save. The defaults reproduce the reference scene and accept partial updates.
var switches:=Vector3.ONE
var living:=Vector3.ONE

func set_living(settings:Dictionary)->void:
	var next:=switches
	if settings.get("fan") is bool:next.x=1. if settings["fan"] else 0.
	if settings.get("curtain") is bool:next.y=1. if settings["curtain"] else 0.
	if settings.get("desk") is bool:next.z=1. if settings["desk"] else 0.
	if next==switches:return
	switches=next
	if sections.is_empty():
		living=switches
		return
	if not close_enough:
		living=switches
		surface.set_shader_parameter("living",living)
	else:set_process(true)

func advance_switches(dt:float)->void:
	if living==switches:return
	if not close_enough:
		living=switches
	else:
		living.x=move_toward(living.x,switches.x,dt*1.54)
		living.y=move_toward(living.y,switches.y,dt*.72)
		living.z=move_toward(living.z,switches.z,dt*3.76)
	var value:=living
	value.y=smoothstep(0.,1.,living.y)
	surface.set_shader_parameter("living",value)

func setup(district,ground)->void:
	if sections.size()>0:return
	mobile=district.phone
	host=get_parent()
	set_process(false)
	anchor=to_global(Vector3(0.,1.5,2.58))
	surface.shader=Lighting
	surface.set_shader_parameter("bounce",Bounce)
	surface.set_shader_parameter("graphics",Graphics)
	surface.set_shader_parameter("oak",Timber)
	surface.set_shader_parameter("living",living)
	var glass:=ShaderMaterial.new()
	glass.shader=Glass
	var guards:=ShaderMaterial.new()
	guards.shader=Perforated
	guards.set_shader_parameter("bounce",Bounce)
	for tag in GROUPS:
		var piece:=MeshInstance3D.new()
		piece.name=tag
		piece.mesh=GROUPS[tag]
		match tag:
			"glazing":piece.material_override=glass
			"slots":piece.material_override=guards
			_:piece.material_override=surface
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		piece.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		sections[tag]=piece
		add_child(piece)
	for rec in Bounds.BOXES:
		ground.box(2,to_global(rec[0]),rec[1],global_rotation.y)
	# Keep the third-person spring arm outside the upper beds, rail, high shelf and
	# AC. Their undersides clear the player's standing capsule and the same aisle.
	for side in [-1.,1.]:
		ground.box(2,to_global(Vector3(side*1.205,2.304,2.457)),Vector3(1.032,1.05,4.408),global_rotation.y)
	ground.box(2,to_global(Vector3(0.,2.77,4.851)),Vector3(3.436,.682,.623),global_rotation.y)
	ground.box(2,to_global(Vector3(0.,2.648,4.413)),Vector3(.89,.365,.26),global_rotation.y)
	ground.box(2,to_global(Vector3(-.485,2.321,5.031)),Vector3(1.988,.078,.16),global_rotation.y)
	# Low-profile soles keep a steep upward camera clear of the slides while
	# preserving the open path. The soft straps do not impede movement.
	for slide in [Vector3(.327,-.29,2.98),Vector3(-.131,3.42,3.59),Vector3(.237,-.129,4.209),Vector3(.416,.431,4.449)]:
		ground.box(2,to_global(Vector3(slide.x,.008,slide.z)),Vector3(.09,.016,.25),global_rotation.y+slide.y)
	# Illuminates the player while the room's own lighting is precomputed.
	local_lamp.position=Vector3(0.,2.47,2.63)
	local_lamp.light_color=Color("fff6ec")
	local_lamp.light_energy=1.19
	local_lamp.omni_range=2.68
	local_lamp.omni_attenuation=.78
	local_lamp.shadow_enabled=false
	local_lamp.light_specular=.25
	add_child(local_lamp)
	local_lamp.visible=false
	motor.stream=Fan
	motor.position=Vector3(.0,2.58,4.326)
	motor.volume_db=fan_level
	motor.max_db=-15.
	motor.unit_size=2.1
	motor.max_distance=7.25
	motor.attenuation_filter_cutoff_hz=4200.
	add_child(motor)
	stream(district.center,0.)

func _process(dt:float)->void:
	# Sound is audible only locally in play, respects the master mute and fades
	# off in menus. Never restart a stream once the parent starts shutting down.
	if host.get("stopping")==true:
		motor.stop()
		set_process(false)
		return
	advance_switches(minf(dt,.08))
	var sounding:bool=close_enough and switches.x>.5 and host.get("state")=="play"
	fan_level=move_toward(fan_level,-15.5 if sounding else -72.,minf(.08,dt)*(86. if sounding else 145.))
	motor.volume_db=fan_level
	if sounding and not motor.playing:motor.play()
	elif not sounding and fan_level<=-71.:
		if motor.playing:motor.stop()
		if living==switches and (not close_enough or switches.x==0.):set_process(false)

func stream(at:Vector3,_dt:float)->void:
	if previous.distance_squared_to(at)<(.0016 if active_tier>=3 else .25):return
	previous=at
	var offset:=at-anchor
	var d2:=offset.length_squared()
	var limit:=54. if mobile else 94.
	var tier:=0
	if d2<limit*limit:
		tier=1
		if absf(offset.y)<5.5 and d2<(13.*13. if mobile else 22.*22.):tier=2
		if absf(offset.y)<3.36 and d2<(7.5*7.5 if mobile else 12.*12.):tier=3
		if absf(offset.y)<2.66 and d2<(5.7*5.7 if mobile else 9.*9.):tier=4
	if tier!=active_tier:
		active_tier=tier
		visible=tier>0
		sections.street.visible=tier==1
		sections.shell.visible=tier>=2
		sections.slots.visible=tier>=2
		sections.joinery.visible=tier>=2
		sections.bedding.visible=tier>=2
		sections.furniture.visible=tier>=2
		sections.cloth.visible=tier>=3
		sections.detail.visible=tier>=3
		sections.close.visible=tier>=4
	if tier>=3:
		var local:=to_local(at)
		surface.set_shader_parameter("visitor",local)
		var indoor:=local.y>-.31 and local.y<2.24 and absf(local.x)<1.84
		local_lamp.visible=indoor and local.z>-.15 and local.z<5.29
		close_enough=indoor and local.z>-.31 and local.z<5.52
		if close_enough and not is_processing() and (switches.x>.5 or living!=switches):set_process(true)
	else:
		close_enough=false
		local_lamp.visible=false
