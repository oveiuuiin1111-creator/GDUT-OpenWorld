extends MultiMeshInstance3D
## Camera-local shower. Collision sampling is on the fixed clock and never
## queries the rendering server or the entire world on a frame.
const CELL:=1.21875
const EDGE:=16
const SKY:=128.
var app
var field:=ShaderMaterial.new()
var mask:=Image.create_empty(32,32,false,Image.FORMAT_RF)
var heights:ImageTexture
var previous:=Vector2i(99000,90000)
var to_do:Array[Vector2i]=[]
var offsets:Array[Vector2i]=[]
var clock:=0.
var update_timer:=0.
var coverage:=0.
var closed:=false
var serviced:=false
var ceiling:=0.
var age:=0.
var entered:=true
var last_probe:=Vector3.INF
var last_level:=-1
var rays:=0
var peak:=0
var roof_age:=0.
var probe:=PhysicsRayQueryParameters3D.new()

func setup(game):
	app=game
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin=.76
	mask.fill(Color(SKY,0.,0.))
	heights=ImageTexture.create_from_image(mask)
	field.shader=preload("res://shower.gdshader")
	field.set_shader_parameter("shelter",heights)
	field.set_shader_parameter("cell_size",CELL)
	material_override=field
	probe.collision_mask=3
	probe.hit_back_faces=true
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=QuadMesh.new()
	batch.instance_count=2480 if game.mobile else 8100
	batch.custom_aabb=AABB(Vector3(-19.,-13.,-19.),Vector3(38.,26.,38.))
	var buf:=PackedFloat32Array()
	buf.resize(batch.instance_count*16)
	var state:=RandomNumberGenerator.new()
	state.seed=1402619
	for i in batch.instance_count:
		var base:=16*i
		buf[base]=1.
		buf[base+5]=1.
		buf[base+10]=1.
		for j in range(12,16):buf[base+j]=state.randf()
	batch.buffer=buf
	multimesh=batch
	visible=false
	for i in range(-EDGE,EDGE):
		for j in range(-EDGE,EDGE):offsets.append(Vector2i(i,j))
	offsets.sort_custom(func(a,b):return a.length_squared()>b.length_squared())

func stage(t:Vector2i):
	to_do.append(t)
	mask.set_pixel(t.x&31,t.y&31,Color(SKY,0.,0.))
func advance(center:Vector2i):
	var move:=center-previous
	if move==Vector2i.ZERO:return
	if maxi(absi(move.x),absi(move.y))>3:
		to_do.clear()
		mask.fill(Color(SKY,0.,0.))
		for step in offsets:to_do.append(center+step)
	else:
		# Only replace the entering rows of the toroidal height texture.
		var first:=center.x-EDGE if move.x<0 else previous.x+EDGE
		for i in absi(move.x):
			for z in range(center.y-EDGE,center.y+EDGE):stage(Vector2i(first+i,z))
		first=center.y-EDGE if move.y<0 else previous.y+EDGE
		for j in absi(move.y):
			for x in range(center.x-EDGE,center.x+EDGE):
				if x>=previous.x-EDGE and x<previous.x+EDGE:stage(Vector2i(x,first+j))
	previous=center
func measure(p:Vector3)->float:
	probe.from=Vector3(p.x,77.,p.z)
	probe.to=Vector3(p.x,-7.5,p.z)
	var hit:=get_world_3d().direct_space_state.intersect_ray(probe)
	return float(hit.position.y) if not hit.is_empty() else app.land.height(p.x,p.z)
func fixed(dt:float):
	var p:Vector3=app.camera.global_position
	roof_age-=dt
	if roof_age<=0. or p.distance_squared_to(last_probe)>1.44:
		roof_age=.125
		last_probe=p
		ceiling=measure(p)
		serviced=app.academy.covered(p)
		closed=ceiling>p.y+.08 or serviced or app.homes.in_room(app.player.global_position) or (app.rider_kind()=="car" and app.player.first)
		if closed and not app.driving() and not serviced:
			for site in app.atlas.halls:
				if site.has_point(Vector2(p.x,p.z)):
					serviced=true
					break
	coverage=move_toward(coverage,1. if closed else .0,dt*2.64)
	if app.land.wet<.025:
		visible=false
		entered=true
		return
	var center:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	advance(center)
	var budget:=54 if app.mobile else 85
	var taken:=0
	while not to_do.is_empty() and taken<budget:
		var tile:Vector2i=to_do.pop_back()
		var dif:=tile-center
		if dif.x< -EDGE or dif.x>=EDGE or dif.y< -EDGE or dif.y>=EDGE:continue
		var h:=measure(Vector3((tile.x+.5)*CELL,0.,(tile.y+.5)*CELL))
		mask.set_pixel(tile.x&31,tile.y&31,Color(h,0.,0.))
		taken+=1
	rays+=taken
	peak=maxi(peak,taken)
	if taken>0:heights.update(mask)
	if app.quality!=last_level:
		last_level=app.quality
		multimesh.visible_instance_count=([1220,1840,2480] if app.mobile else [2300,5070,8100])[last_level]
	global_position=p
	if entered:
		age=0.
		entered=false
	age=minf(1.,age+dt*2.67)
	visible=true
	field.set_shader_parameter("amount",app.land.wet*age)
	field.set_shader_parameter("light",clampf(.18+app.light.sun.light_energy*.95,.2,1.))
func animate(dt:float):
	if not visible:return
	clock=fposmod(clock+dt,10000.)
	field.set_shader_parameter("clock",clock)
