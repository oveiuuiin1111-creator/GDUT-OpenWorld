extends Node3D
## Campus world. All rendering records originate from the offline authoring conversion.
const Stream = preload("res://archive.gd")
const Urban = preload("res://urban.gdshader")
const Street = preload("res://street.gdshader")
const Canopy = preload("res://canopy.gdshader")
const RANGES = [350.,123.,67.,32.,16.]
var level:=1
var cells:Dictionary={}
var area_key:=Vector2i(9999,9999)
var nearby:Array=[]
var occupants:Array=[]
var touch_id:=0
var evict: Array=[]
const CELL:=72.
const PAD:=24.
const LEAVE:=52.
var pack := Stream.new()
var leaves := Stream.new()
var plates := Stream.new()
var viaduct:=preload("res://overpass.gd").new()
var cooked := false
var detail_meshes := {}
var meshes := {}
var mats := {}
var textures := {}
var grade_tiles := []
var mask: PackedByteArray
var phone := false
var high := true
var loaded := false
var stage := 0.
var total := 0
var shift := 1.0
var wet := 0.
var world_meta: Dictionary
var zones := []
var center := Vector3(-1046.5,1.7,-353.76)
var tracker := Vector3.INF

func _map(key: String) -> Texture2D:
	return load("res://data/maps/" + key + ".jpg")

func plate(i: int) -> Texture2D:
	if not textures.has(i):
		var label:Texture2D=plates.gpu_texture(i,phone) if cooked else null
		textures[i] = label if label else pack.texture(i, 1 if phone else 0)
	return textures[i]

func param_mat(shader: Shader, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func material(e: Dictionary) -> Material:
	var cls: String = e["class"]
	var batch := e.has("count")
	var img := int(e.img)
	var k := "%s.%s.%s.%s" % [cls,img,int(batch),int(e.tree=="bush")]
	if mats.has(k):
		return mats[k]
	var mat: Material
	match cls:
		"ground","road","paint":
			mat = param_mat(Street, {
				"kind":["ground","road","paint"].find(cls), "wet":wet,
				"tar":_map("road"), "tar_n":_map("road_n"),"tar_arm":_map("road_arm"),
				"lawn":_map("leafy_grass"), "lawn_n":_map("leafy_grass_nor_gl"),
				"slabs":_map("floor_pavement"), "slabs_n":_map("floor_pavement_nor_gl")
			})
			if img >= 0: mat.set_shader_parameter("ground_map",plate(img))
		"leaf","palm":
			mat=param_mat(Canopy, {"palm":cls=="palm","low":e.tree=="bush","bark":_map("bark_willow_02")})
			if img>=0: mat.set_shader_parameter("leaves",plate(img))
		"boulevard":
			var tree:=StandardMaterial3D.new()
			tree.albedo_texture=plate(img)
			tree.vertex_color_use_as_albedo=true
			tree.roughness=.87
			tree.metallic_specular=.09
			if int(world_meta.images[img].width)>=512:
				tree.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				tree.alpha_scissor_threshold=.39
				tree.cull_mode=BaseMaterial3D.CULL_DISABLED
			mat=tree
		"sign":
			var p:= StandardMaterial3D.new()
			p.albedo_texture = plate(img)
			p.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			p.roughness=.73
			p.metallic_specular=.24
			p.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			p.alpha_scissor_threshold=.37
			p.cull_mode=BaseMaterial3D.CULL_BACK
			mat=p
		"pane":
			var pane:=StandardMaterial3D.new()
			pane.albedo_color=Color(.28,.42,.46,.34)
			pane.roughness=.175
			pane.metallic=.29
			pane.metallic_specular=.61
			pane.cull_mode=BaseMaterial3D.CULL_DISABLED
			pane.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mat=pane
		_:
			mat=param_mat(Urban, {
				"batch":batch, "surface_type":int(cls=="kerb" or cls=="gutter"),
				"concrete":_map("concrete_wall_009"),"con_n":_map("concrete_wall_009_nor_gl"),
				"granite":_map("floor_pavement"),"stone_n":_map("floor_pavement_nor_gl"),"timber":_map("white_oak_veneer")
			})
	mats[k]=mat
	return mat

static func transform_of(t: Array) -> Transform3D:
	return Transform3D(Vector3(t[0],t[1],t[2]),Vector3(t[4],t[5],t[6]),Vector3(t[8],t[9],t[10]),Vector3(t[12],t[13],t[14]))

func assemble(e: Dictionary) -> GeometryInstance3D:
	var idx := int(e.geo)
	if not meshes.has(idx):
		meshes[idx]=pack.mesh(world_meta.meshes[idx])
	var base: Mesh=meshes[idx]
	var obj: GeometryInstance3D
	var bb: AABB = e.bounds
	if e.has("count"):
		var mesh:=MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.use_custom_data=true
		if not phone and level>=1 and e.tree!="" and leaves.info.has(e.tree):
			if not detail_meshes.has(e.tree):detail_meshes[e.tree]=leaves.mesh(leaves.info[e.tree])
			base=detail_meshes[e.tree] if bb.grow(54.).has_point(tracker if tracker.is_finite() else center) else base
		mesh.mesh=base
		mesh.instance_count=int(e.count)
		mesh.buffer=pack.read(e.b).to_float32_array()
		mesh.custom_aabb=bb.grow(.18)
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=mesh
		obj=batch
	else:
		var single:=MeshInstance3D.new()
		single.mesh=base
		single.transform=transform_of(e.world)
		obj=single
	obj.material_override=material(e)
	if e["class"] in ["ground","road","paint","gutter","pane","sign"] or e.lod>=3:
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if e.get("bike",0) or e.lod>=2 or e.get("near",0.)>0. or e.tree=="bush":
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	apply_visibility(obj,e)
	add_child(obj)
	total+=1
	occupants.append(e)
	return obj

func distance_limit(e: Dictionary) -> float:
	if e.has("far"):return e.far*shift
	match e["class"]:
		"ground":return 585.
		"road","kerb","gutter":return 282.*shift
		"paint":return 210.*shift
		"sign":return 130.*shift if e.lod==0 else minf(106.,RANGES[int(e.lod)])*shift
		"leaf","palm":return 218.*shift if e.tree!="bush" else 91.*shift
		_:return RANGES[clampi(int(e.lod),0,4)]*shift

func apply_visibility(obj:GeometryInstance3D,e:Dictionary)->void:
	var r:float=e.radius
	if e.has("family"):
		# Imported LOD groups were previously drawn in duplicate at the origin.
		obj.visibility_range_begin=float(e.near)*shift
		obj.visibility_range_end=float(e.limit)
		obj.visibility_range_begin_margin=1.25
		obj.visibility_range_end_margin=1.25
	else:
		obj.visibility_range_end=e.limit+r
		obj.visibility_range_end_margin=3.
	if e.has("count") and e.tree!="" and not phone:
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (level>0 and e.tree!="bush") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_quality(next:int)->void:
	level=next
	shift=([.48,.595,.79] if phone else [.63,.83,1.])[next]
	for e in zones:
		e.limit=distance_limit(e)
		if e.alive!=null:apply_visibility(e.alive,e)
	tracker=Vector3.INF
	scan_time=0.

func begin(start: Vector3, handheld: bool) -> bool:
	center=start
	phone=handheld
	set_quality(0 if phone else level)
	if not pack.open("res://data/campus.gdw","GDU1"):return false
	leaves.open("res://data/crowns.gdf","GDF1")
	world_meta=pack.info
	cooked=plates.open("res://data/plates.geom","IM04") and int(plates.info.layout)==pack.end and plates.info.images.size()==world_meta.images.size()
	if cooked:print("Offline texture chains: ",plates.info.images.size())
	mask=pack.read(world_meta.mask)
	for g in world_meta.grades:
		var tile = g.duplicate()
		tile.samples=pack.read(g.ref).to_float32_array()
		grade_tiles.append(tile)
	for e in world_meta.nodes:
		var b:Array=e.box
		var bounds:=AABB(Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5]))
		e.bounds=bounds
		e.origin=bounds.get_center()
		e.radius=Vector2(b[3],b[5]).length()*.5
		e.limit=distance_limit(e)
		e.alive=null
		e.seen=-1
		e.half_x=float(b[3])*.5
		e.half_z=float(b[5])*.5
		zones.append(e)
	return true

func distance2(at:Vector3,e:Dictionary)->float:
	var o:Vector3=e.origin
	var x:=maxf(0.,absf(at.x-o.x)-e.half_x)
	var z:=maxf(0.,absf(at.z-o.z)-e.half_z)
	return x*x+z*z

var pending := []
var scan_time := 0.
var detail_timer:=0.
var tree_cursor:=0

func prepare(at:Vector3)->void:
	var tile:=Vector2i(floori(at.x/CELL),floori(at.z/CELL))
	if tile!=area_key:
		nearby.clear()
		var key:=str(tile.y*128+tile.x)
		if world_meta.has("candidates") and world_meta.candidates.has(key):
			var indices:=pack.read(world_meta.candidates[key]).to_int32_array()
			for id in indices:nearby.append(zones[id])
		else:nearby.assign(zones)
		area_key=tile
	touch_id+=1
	pending.clear()
	tracker=at
	for e in nearby:
		var d2:=distance2(at,e)
		var lim:float=e.limit+(LEAVE if e.alive!=null else PAD)
		if d2>lim*lim:continue
		e.seen=touch_id
		if e.alive==null:
			e.priority=sqrt(d2)-minf(e.limit,72.)+float(e.lod)*3.5
			pending.append(e)
	pending.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.priority>b.priority)
	for i in range(occupants.size()-1,-1,-1):
		var e:Dictionary=occupants[i]
		if e.seen==touch_id:continue
		e.alive.visible=false
		evict.append(e.alive)
		e.alive=null
		if i!=occupants.size()-1:occupants[i]=occupants.back()
		occupants.pop_back()

func initialize() -> void:
	prepare(center)
	var tick:=Time.get_ticks_usec()
	var count:=pending.size()
	while not pending.is_empty():
		var e:Dictionary=pending.pop_back()
		e.alive=assemble(e)
		if Time.get_ticks_usec()-tick>19000:
			stage=1.-float(pending.size())/count
			await get_tree().process_frame
			tick=Time.get_ticks_usec()
	stage=1.
	loaded=true
	tracker=center

func stream(at: Vector3,dt: float) -> void:
	if not loaded:return
	scan_time-=dt
	if at.distance_squared_to(tracker)>484. or (scan_time<=0. and at.distance_squared_to(tracker)>52.):
		prepare(at)
		scan_time=.17
	var begin_usec:=Time.get_ticks_usec()
	var budget:=1350 if not phone else 930
	while not pending.is_empty() and Time.get_ticks_usec()-begin_usec<budget:
		var e:Dictionary=pending.pop_back()
		e.alive=assemble(e)
	while not evict.is_empty() and Time.get_ticks_usec()-begin_usec<budget+170:
		evict.pop_back().queue_free()
	if not phone and not occupants.is_empty():
		# Rotate through the near tree set. Avoid inspecting every crown every frame.
		for j in mini(38,occupants.size()):
			tree_cursor=posmod(tree_cursor+1,occupants.size())
			var e:Dictionary=occupants[tree_cursor]
			if e.tree=="" or not e.has("count") or not leaves.info.has(e.tree):continue
			var d2:=distance2(at,e)
			if level>0 and not detail_meshes.has(e.tree) and d2<2550.:
				detail_meshes[e.tree]=leaves.mesh(leaves.info[e.tree])
			if not detail_meshes.has(e.tree):continue
			var batch:MultiMesh=e.alive.multimesh
			var detail:Mesh=detail_meshes[e.tree]
			var lim:=41. if level==1 else 54.
			if batch.mesh==detail:lim+=10.
			var want:Mesh=detail if level>0 and d2<lim*lim else meshes[int(e.geo)]
			if batch.mesh!=want:batch.mesh=want

func surface(x: float,z: float)->int:
	var i:=floori(x)+1664
	var j:=floori(z)+832
	if i<0 or j<0 or i>=2560 or j>=2048:return 20
	return mask[j*2560+i]

# Upper faces of overlapping plaza finishes, tactile strips and warning pads in eastsecondcourt.js.
# Ordered from the highest pavers down to the two permeable concrete pads.
const COURT_PAVING:=[
	[-605.724,-605.216,-341.283,-340.777,.1045],
	[-563.254,-562.746,-292.943,-292.437,.1045],
	[-563.254,-562.746,-264.753,-264.247,.1045],
	[-669.12,-605.74,-341.177,-340.897,.089],
	[-563.14,-562.86,-342.555,-256.805,.089],
	[-619.02,-598.93,-339.702,-329.27,.075],
	[-605.214,-598.93,-342.74,-339.702,.075],
	[-598.93,-588.98,-342.74,-325.231,.073],
	[-669.16,-605.214,-342.74,-339.702,.073],
	[-564.24,-561.76,-342.74,-256.58,.073],
	[-588.98,-564.24,-342.74,-322.734,.071],
	[-577.55,-564.24,-322.734,-267.62,.070],
	[-618.94,-561.76,-342.74,-256.58,.064],
	[-669.16,-618.94,-342.74,-336.84,.063],
]
func paving(x:float,z:float)->float:
	for r in COURT_PAVING:
		if x>=r[0] and x<=r[1] and z>=r[2] and z<=r[3]:return r[4]
	return -INF
func height(x: float,z: float) -> float:
	if x>=-669.16 and x<=-561.76 and z>=-342.74 and z<=-256.58:
		var slab:=paving(x,z)
		if slab>-.1:return maxf(slab,ground_height(x,z))
	return ground_height(x,z)
func ground_height(x:float,z:float)->float:
	for e in grade_tiles:
		var i:float=(x-e.x)*4.
		var j:float=(z-e.z)*4.
		if i<0. or j<0. or i>=e.w-1. or j>=e.h-1.:continue
		var w:=int(e.w)
		var k:=floori(j)*w+floori(i)
		var a:PackedFloat32Array=e.samples
		return lerpf(lerpf(a[k],a[k+1],i-floorf(i)),lerpf(a[k+w],a[k+w+1],i-floorf(i)),j-floorf(j))
	return 0.

func drive_surface(x:float,z:float,ref:float)->float:
	var terrain:=height(x,z)
	if x< -342. and x> -569. and z> -196. and z< -129.:return viaduct.floor_y(x,z,ref,terrain)
	return terrain

func rain(level:float)->void:
	wet=level
	for m in mats.values():
		if m is ShaderMaterial and m.shader==Street:m.set_shader_parameter("wet",level)
