extends Node3D
## Street additions are prefabricated grouped meshes in campus coordinates.
## No data is read from a player profile, and no object is created as the camera turns.
const Archive=preload("res://archive.gd")
const Finish=preload("res://avenue.gdshader")
const DIST_PC=[177.,83.,36.,20.,114.,56.]
const DIST_MOBILE=[112.,51.,21.,10.,78.,41.]
var material:=ShaderMaterial.new()
var district
var last_wet:=-1.
var active:=false

func _chain(pack, desc:Array, mobile:bool) -> ImageTexture:
	var r:Array=desc[1 if mobile else 0]
	var bytes:PackedByteArray=pack.read([r[2],r[3]])
	var map:=Image.create_from_data(int(r[0]),int(r[1]),true,Image.FORMAT_RGBA8,bytes)
	return ImageTexture.create_from_image(map)

func setup(world,ground) -> void:
	if active:return
	var timer:=Time.get_ticks_msec()
	var pack=Archive.new()
	if not pack.open("res://data/avenue/streets.gdcity","AVN4"):
		push_error("AVN4 street archive unavailable")
		return
	district=world
	var mobile:bool=world.phone
	material.shader=Finish
	material.set_shader_parameter("signs",_chain(pack,pack.info.an,mobile))
	material.set_shader_parameter("aggregate",_chain(pack,pack.info.gn,mobile))
	if pack.info.has("dn"):
		material.set_shader_parameter("displays",_chain(pack,pack.info.dn,mobile))
	material.set_shader_parameter("mobile",mobile)
	var radii:Array=DIST_MOBILE if mobile else DIST_PC
	var total:=0
	for rec in pack.info.parts:
		var tier:=int(rec.lod)
		var mi:=MeshInstance3D.new()
		mi.name=("Ave_"+String(rec.zone)+"_"+str(tier)).replace(".","_")
		mi.mesh=pack.mesh(rec)
		mi.material_override=material
		mi.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if tier>0 or mobile:
			mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The renderer tracks these ranges in its visibility tree, including large camera jumps.
		# Hysteresis avoids reloading or flicker on a slow walk across a distance threshold.
		mi.visibility_range_end=float(radii[tier])+.52*mi.mesh.get_aabb().size.length()
		mi.visibility_range_end_margin=2. if tier>=2 else 5.
		mi.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(mi)
		total+=int(rec.tri)
	for a in pack.info.fixed:
		ground.box(2,Vector3(a[0],a[1],a[2]),Vector3(a[3],a[4],a[5]),float(a[6]))
	# One low-complexity support mesh for each non-rectangular walkable apron.
	# All points are local to the landmark, oriented upward, with no faces crossing door openings.
	for walk in pack.info.get("walks",[]):
		var surface:=ConcavePolygonShape3D.new()
		var p:Array=walk.at
		surface.set_faces(pack.vector(walk.faces,TYPE_PACKED_VECTOR3_ARRAY,12))
		ground.terrain_shapes.append(surface)
		ground.part(int(walk.get("layer",1)),Vector3(p[0],p[1],p[2]),surface)
	active=true
	stream(Vector3.ZERO,0.)
	print("Avenue ",get_child_count()," batches, ",total," triangles, ",pack.info.fixed.size()," static shapes, ",Time.get_ticks_msec()-timer," ms")

func stream(_at:Vector3,_dt:float) -> void:
	if active and absf(last_wet-district.wet)>.004:
		last_wet=district.wet
		material.set_shader_parameter("wet",last_wet)
