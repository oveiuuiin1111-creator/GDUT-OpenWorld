extends Node3D
## Static Jolt surfaces. Landscape and constructed surfaces have separate physics layers.
const SouthSteps=preload("res://south_steps.gd")
const FLOOR=1
const FIXED=2
const TRAFFIC=4
const PEDESTRIAN=8
var district
var primitives:Dictionary={}
var batches:Dictionary={}
var shape_count:=0
var rid_list:Array[RID]=[]
var terrain_shapes:Array[Shape3D]=[]
var extra:Array[Array]=[]
var registered:=false

func setup(world,defer_binding:=false) -> void:
	district=world
	var t:=Time.get_ticks_msec()
	terrain()
	var floor_bodies:=rid_list.size()
	var surface_time:=Time.get_ticks_msec()-t
	for r in world.world_meta.blocks:
		if r[4]>.05:wall([r[0],r[1],r[2],r[3],-.6,r[4]])
	SouthSteps.bind(self)
	for r in world.COURT_PAVING:
		box(FLOOR,Vector3((r[0]+r[1])*.5,r[4]-.13,(r[2]+r[3])*.5),Vector3(r[1]-r[0],.26,r[3]-r[2]))
	for r in world.world_meta.solids:
		if SouthSteps.platform(r):
			var upper:Array=r.duplicate()
			upper[5]=5.874
			wall(upper)
			continue
		if r[2]<=.009 or r[3]<=.009 or r[5]<=r[4]+.008:continue
		# Restore the clearance under the two fascia panels at the north yellow stair.
		if absf(r[0]+616.309)<.001 and (absf(r[1]+335.709)<.001 or absf(r[1]+332.291)<.001) and absf(r[2]-5.745)<.001 and absf(r[4]-2.205)<.001:
			var fascia:Array=r.duplicate()
			fascia[4]=2.39
			wall(fascia)
		else:wall(r)
	for p in world.world_meta.obstacles:
		var h:float=world.height(p[0],p[1])
		var radius:=snappedf(maxf(.085,p[2]),.025)
		var key:=Vector3(radius,-1.,radius)
		if not primitives.has(key):
			var c:=CylinderShape3D.new()
			c.radius=radius
			c.height=3.16
			primitives[key]=c
		part(FIXED,Vector3(p[0],h+1.5,p[1]),primitives[key])
	var bound:Array=world.world_meta.boundary
	for x in [bound[0]-1.,bound[2]+1.]:box(FIXED,Vector3(x,2.,0.),Vector3(2.,9.,2400.))
	for z in [bound[1]-1.,bound[3]+1.]:box(FIXED,Vector3(-420.,2.,z),Vector3(2800.,9.,2.))
	var placement_time:=Time.get_ticks_msec()-t-surface_time
	print("terrain setup ",surface_time," ms plus placement ",placement_time," ms")
	set_meta("floor_bodies",floor_bodies)
	if not defer_binding:bind_world()

func bind_world()->void:
	if registered:return
	var floor_bodies:int=get_meta("floor_bodies",1)
	var active_space:=get_world_3d().space
	var bind_started:=Time.get_ticks_msec()
	var bind_floor:=0
	for body in rid_list:
		PhysicsServer3D.body_set_space(body,active_space)
		if body==rid_list[floor_bodies-1]:bind_floor=Time.get_ticks_msec()-bind_started
	print("heightmaps ",bind_floor)
	registered=true
	print("Jolt bound %d shapes / %d bodies in %d ms" % [shape_count,rid_list.size(),Time.get_ticks_msec()-bind_started])

func terrain()->void:
	# Preserve the photographed elevation profiles and avoid a second flat floor underneath.
	var xs:Array[float]=[-1720.,962.]
	var zs:Array[float]=[-886.,1288.]
	for tile in district.grade_tiles:
		var x:float=tile.x
		var z:float=tile.z
		var dx:float=(tile.w-1.)*.25
		var dz:float=(tile.h-1.)*.25
		xs.append_array([x,x+dx])
		zs.append_array([z,z+dz])
		if district.world_meta.has("height_patches"):continue
		var ground:=HeightMapShape3D.new()
		ground.map_width=int(tile.w)
		ground.map_depth=int(tile.h)
		# Uniform scale in all axes keeps the contact normals correct.
		var v:PackedFloat32Array=tile.samples.duplicate()
		for i in v.size():v[i]*=4.
		ground.map_data=v
		terrain_shapes.append(ground)
		part(FLOOR,Vector3(x+.5*dx,0.,z+.5*dz),ground,Basis.IDENTITY.scaled(Vector3.ONE*.25))
	# Square heightfields let Jolt retain its native, compressed height tree.
	for rec in district.world_meta.get("height_patches",[]):
		var cw:=int(rec[2])
		if rec[4]==null:
			box(FLOOR,Vector3(rec[0],rec[3]-.51,rec[1]),Vector3(cw*.25,1.02,cw*.25))
			continue
		var patch:=HeightMapShape3D.new()
		patch.map_width=cw+1
		patch.map_depth=cw+1
		patch.map_data=district.pack.read(rec[4]).to_float32_array()
		terrain_shapes.append(patch)
		part(FLOOR,Vector3(rec[0],0.,rec[1]),patch,Basis.IDENTITY.scaled(Vector3.ONE*.25))
	xs.sort()
	zs.sort()
	for ix in xs.size()-1:
		for iz in zs.size()-1:
			var x:float=(xs[ix]+xs[ix+1])*.5
			var z:float=(zs[iz]+zs[iz+1])*.5
			var exists:=false
			for tile in district.grade_tiles:
				if x>=tile.x and z>=tile.z and x<=tile.x+(tile.w-1)*.25 and z<=tile.z+(tile.h-1)*.25:
					exists=true
					break
			if not exists:
				box(FLOOR,Vector3(x,-.51,z),Vector3(xs[ix+1]-xs[ix],1.02,zs[iz+1]-zs[iz]))

func wall(r:Array) -> void:
	var size:=Vector3(r[2],r[5]-r[4],r[3])
	var pos:=Vector3(r[0],.5*(r[4]+r[5]),r[1])
	box(FIXED,pos,size)

func box(layer:int,pos:Vector3,size:Vector3,angle:=0.) -> void:
	var key:=size.snapped(Vector3.ONE*.001)
	if minf(key.x,minf(key.y,key.z))<=0.:return
	if not primitives.has(key):
		var shape:=BoxShape3D.new()
		shape.size=key
		primitives[key]=shape
	part(layer,pos,primitives[key],Basis(Vector3.UP,angle))

func part(layer:int,pos:Vector3,shape:Shape3D,basis:=Basis.IDENTITY)->void:
	var key:=Vector3i(floori(pos.x/44.),layer,floori(pos.z/44.))
	if not batches.has(key):
		var body:=PhysicsServer3D.body_create()
		batches[key]=body
		rid_list.append(body)
		PhysicsServer3D.body_set_mode(body,PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_collision_layer(body,layer)
		PhysicsServer3D.body_set_collision_mask(body,0)
		PhysicsServer3D.body_set_param(body,PhysicsServer3D.BODY_PARAM_FRICTION,.78)
		if registered:PhysicsServer3D.body_set_space(body,get_world_3d().space)
	PhysicsServer3D.body_add_shape(batches[key],shape.get_rid(),Transform3D(basis,pos))
	shape_count+=1

func ray(a:Vector3,b:Vector3,mask:=3,except:Array[RID]=[])->Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(a,b,mask,except)
	return get_world_3d().direct_space_state.intersect_ray(q)

func floor_point(x:float,z:float,y:float=1.55)->Vector3:
	var hit:=ray(Vector3(x,y,z),Vector3(x,y-6.,z))
	return hit.position if not hit.is_empty() else Vector3(x,district.height(x,z),z)

func _exit_tree()->void:
	for body in rid_list:PhysicsServer3D.free_rid(body)
	rid_list.clear()
	batches.clear()
