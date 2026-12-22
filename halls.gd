extends Node3D
## Static walkable surfaces and authored, spatially batched interiors.
## Assets are local numeric archives. No save files, downloads, nodes per prop,
## per-frame geometry creation or runtime interior generation are required.
const Pack = preload("res://archive.gd")
const HALLS = "res://data/halls/public.geom"
var archive = Pack.new()
var slopes: Array[BoxShape3D] = []
var mounted := false
var mobile := false

func setup(district, ground) -> void:
	if mounted:
		return
	if not archive.open(HALLS, "HL04"):
		push_error("Hall archive unavailable")
		return
	var data := archive.read(archive.info.solids).to_float32_array()
	if data.size() != int(archive.info.solids_count) * 8:
		push_error("Incomplete hall surfaces")
		return
	var started := Time.get_ticks_usec()
	for i in range(0, data.size(), 8):
		var pos := Vector3(data[i], data[i + 1], data[i + 2])
		var size := Vector3(data[i + 3], data[i + 4], data[i + 5])
		var yaw := data[i + 6]
		var pitch := data[i + 7]
		if absf(pitch) < 0.00001:
			ground.box(2, pos, size, yaw)
		else:
			var box := BoxShape3D.new()
			box.size = size
			slopes.append(box)
			ground.part(2, pos, box, Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch))
	mobile = district.phone
	mounted = true
	prepare(district)
	print("Hall surfaces ", int(archive.info.solids_count), " in ", Time.get_ticks_usec() - started, " us")


const Interior = preload("res://interior.gdshader")
var hall_material: ShaderMaterial
var pages := []
var cells := []
var queue := []
var models := {}
var last := Vector3.INF
var alive := 0
var peak := 0
var active_cells := 0
var scan := 0.
var world
var last_quality := -1

# Index world-space cell bounds once. A player outside all five buildings
# pays only two integer coordinate conversions on a streaming scan.
const SECTOR_SIZE := 96.
var regions := {}
var region := Vector2i(1000000,1000000)
var shortlist: Array = []

func surface_texture(id: int) -> Texture2D:
	var item: Dictionary = archive.info.images[id]
	var size := 2 if mobile else 1
	var data: PackedByteArray = archive.read(item.half if mobile else item.ref)
	var fmt := Image.FORMAT_L8 if item.mono else (Image.FORMAT_RG8 if item.get("pair", false) else Image.FORMAT_RGB8)
	var img := Image.create_from_data(int(item.w) / size, int(item.h) / size, true, fmt, data)
	return ImageTexture.create_from_image(img)

func prepare(district) -> void:
	world = district
	if archive.info.cells.is_empty():return
	hall_material = ShaderMaterial.new()
	hall_material.shader = Interior
	hall_material.set_shader_parameter("cards", surface_texture(0))
	hall_material.set_shader_parameter("irradiance", surface_texture(1))
	hall_material.set_shader_parameter("oak",preload("res://data/maps/white_oak_veneer.jpg"))
	hall_material.set_shader_parameter("aggregate",preload("res://data/maps/concrete_wall_009.jpg"))
	for coords in archive.info.get("pages", []):
		var mat: ShaderMaterial = hall_material.duplicate()
		mat.set_shader_parameter("field_uv",Vector4(coords[0],coords[1],coords[2],coords[3]))
		mat.set_shader_parameter("field_clip",Vector4(coords[4],coords[5],coords[6],coords[7]))
		pages.append(mat)
	for e in archive.info.cells:
		var b: Array = e.b
		e.bb = AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]))
		e.cx = b[0] + b[3] * .5
		e.cz = b[2] + b[5] * .5
		e.rx = b[3] * .5
		e.rz = b[5] * .5
		e.item = null
		e.actual = -1
		e.goal = -1
		e.live = false
		e.up = e.y + e.h
		e.core = e.get("core", false)
		cells.append(e)
		var margin := maxf(12.,e.far)+68.01
		var lo := Vector2i(floori((b[0]-margin)/SECTOR_SIZE),floori((b[2]-margin)/SECTOR_SIZE))
		var hi := Vector2i(floori((b[0]+b[3]+margin)/SECTOR_SIZE),floori((b[2]+b[5]+margin)/SECTOR_SIZE))
		e.lo = lo
		e.hi = hi
		for u in range(lo.x,hi.x+1):
			for v in range(lo.y,hi.y+1):
				var tile := Vector2i(u,v)
				if not regions.has(tile):regions[tile] = []
				regions[tile].append(e)

func retire(e: Dictionary) -> void:
	e.live = false
	if e.item == null:return
	e.item.visible = false
	e.item.queue_free()
	e.item = null
	e.actual = -1
	alive -= 1

func select_region(at: Vector3) -> void:
	var next := Vector2i(floori(at.x/SECTOR_SIZE),floori(at.z/SECTOR_SIZE))
	if next==region:return
	region = next
	for e in shortlist:
		if next.x<e.lo.x or next.y<e.lo.y or next.x>e.hi.x or next.y>e.hi.y:
			retire(e)
	shortlist = regions.get(next,[])

# The camera sees the next room while still on the first flight.
# Keep both storeys in view inside each stairwell and near its landings.
func in_opening(at: Vector3) -> bool:
	if at.z > 0.:
		return absf(at.x+333.) < 13.7 and absf(at.z-204.) < 10.7
	if at.x < -1300.:
		return absf(at.x+1489.592)<4.45 and absf(at.z+326.75)<10.3
	if at.x < -900.:
		return absf(absf(at.x+1066.)-26.2)<4.48 and absf(at.z+307.7)<9.4
	if at.x < -500.:
		return absf(at.x+614.26)<10.9 and absf(at.z+334.)<4.26
	return absf(at.x+378.)<4.57 and absf(at.z+463.89)<9.3

func rescan(at: Vector3, quality: int) -> void:
	last = at
	last_quality = quality
	scan = .136
	queue.clear()
	var factor: float = ([.51,.65,.8] if mobile else [.68,.85,1.])[quality]
	active_cells = 0
	select_region(at)
	if shortlist.is_empty():return
	var crossing := in_opening(at)
	var gallery := at.z > 0.
	var adjacent_range := 14.*14. if gallery else 39.*39.
	for e in shortlist:
		var dx := maxf(0., absf(e.cx - at.x) - e.rx)
		var dz := maxf(0., absf(e.cz - at.z) - e.rz)
		var d2 := dx * dx + dz * dz
		var far: float = maxf(12., e.far * factor)
		var same: bool = e.core or (at.y > e.y - 1.93 and at.y < e.up - .19)
		var h_ok: bool = same or (crossing and d2 < adjacent_range and at.y >= e.y-6. and at.y <= e.up+1.34)
		# The near field warms up before the player reaches a door or upper landing.
		if d2 > (far + 27.) * (far + 27.) or (not e.core and (at.y < e.y-6. or at.y > e.up+5.)):
			if e.item != null:
				if d2 > (far + 68.) * (far + 68.):
					retire(e)
				elif e.live:
					e.item.visible = false
			e.live = false
			continue
		var required: bool = h_ok and d2 < (far + (2.4 if e.live else .0))**2
		if required != e.live:
			e.live = required
			if e.item != null:e.item.visible = e.live
		if e.live: active_cells += 1
		var target := int(e.m)
		if e.has("low"):
			var cut: float = e.lod * factor + (1.95 if e.actual==target else .0)
			if not h_ok or d2 > cut*cut or (gallery and not same):
				target = int(e.low)
		e.goal = target
		if e.goal != e.actual:
			e.sort = d2 + (0. if e.live else 1462.)
			queue.append(e)
	if queue.size()>1:
		queue.sort_custom(func(a,b):return a.sort>b.sort)

func mount(e: Dictionary) -> void:
	var i: int = e.goal
	if not models.has(i):
		models[i] = archive.mesh(archive.info.meshes[i])
	var model: Mesh = models[i]
	if e.item == null:
		var obj: GeometryInstance3D
		if e.has("rows"):
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = model
			batch.instance_count = int(e.count)
			batch.buffer = archive.read(e.rows).to_float32_array()
			batch.custom_aabb = e.bb.grow(.42)
			obj = MultiMeshInstance3D.new()
			obj.multimesh = batch
		else:
			obj = MeshInstance3D.new()
			obj.mesh = model
		if not e.get("cast", false):
			obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		obj.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		obj.material_override = pages[int(e.page)] if e.has("page") else hall_material
		obj.visible = e.live
		e.item = obj
		add_child(obj)
		alive += 1
		peak = maxi(peak, alive)
	elif e.has("rows"):
		e.item.multimesh.mesh = model
	else:
		e.item.mesh = model
	e.actual = i

func stream(at: Vector3, dt: float) -> void:
	if not mounted or cells.is_empty(): return
	scan -= dt
	var travel := at.distance_squared_to(last)
	if travel > 16. or (scan <= 0. and (travel > .82 or absf(at.y-last.y) > .36 or last_quality!=world.level)):
		rescan(at,world.level)
	if queue.is_empty():return
	var deadline := Time.get_ticks_usec() + (515 if mobile else 775)
	while not queue.is_empty():
		mount(queue.pop_back())
		if Time.get_ticks_usec()>=deadline:break

func activity_spots() -> Array:
	return archive.info.get("spots", []) if mounted else []
