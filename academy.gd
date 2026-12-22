extends Node3D
## Academy exterior package, shared static contact geometry and view-dependent detail.
## setup() takes the active Ground renderer and its Jolt owner. The shot position is
## never used as a physics proxy. It is safe to switch camera or quality on any frame.
const Reader=preload("res://archive.gd")
const Finish=preload("res://stone.gdshader")
const Lettering=preload("res://lettering.gdshader")
const Athletics=preload("res://athletics.gdshader")
const PC=[316.,95.,36.,16.]
const MOBILE=[202.,56.,24.,11.]
var sport:=ShaderMaterial.new()
var atlas:=ShaderMaterial.new()
var material:=ShaderMaterial.new()
var district
var running:=false
var shift:=-1.
var last_sky:=Vector2.INF
var batches:Array[Array]=[]
var covers:Dictionary={}
var clock_node:Node

func _texture(data,desc:Array)->ImageTexture:
	var raw:PackedByteArray=data.read([desc[0],desc[1]]).decompress(int(desc[5]),FileAccess.COMPRESSION_ZSTD)
	return ImageTexture.create_from_image(Image.create_from_data(int(desc[2]),int(desc[3]),true,int(desc[4]),raw))

func setup(world,ground) -> void:
	if running:return
	var begin:=Time.get_ticks_usec()
	var data=Reader.new()
	if not data.open("res://data/academy/academy.gdcity","AC04"):
		push_error("AC04 campus exterior archive unavailable")
		return
	district=world
	var vaults:Array=[load("res://data/academy/vault0.res")]
	if not world.phone:vaults.append(load("res://data/academy/vault1.res"))
	atlas.shader=Lettering
	atlas.set_shader_parameter("signs",_texture(data,data.info.atlas_compact if world.phone else data.info.atlas))
	material.shader=Finish
	material.set_shader_parameter("shelter",_texture(data,data.info.occlusion_compact if world.phone else data.info.occlusion))
	material.set_shader_parameter("sky_ref",preload("res://data/maps/day.hdr"))
	material.set_shader_parameter("limestone",preload("res://data/maps/concrete_wall_009.jpg"))
	material.set_shader_parameter("relief",preload("res://data/maps/concrete_wall_009_nor_gl.jpg"))
	material.set_shader_parameter("granite",preload("res://data/maps/floor_pavement.jpg"))
	material.set_shader_parameter("meadow",preload("res://data/maps/leafy_grass.jpg"))
	material.set_shader_parameter("small",world.phone)
	sport.shader=Athletics
	sport.set_shader_parameter("small",world.phone)
	for pair in [["rubber","limestone"],["granular","granite"],["turf","meadow"],["shelter","shelter"]]:
		sport.set_shader_parameter(pair[0],material.get_shader_parameter(pair[1]))
	var stamp:=Time.get_ticks_usec()
	var tris:=0
	for rec in data.info.parts:
		var tier:=int(rec.key[2])
		if int(rec.group)>=vaults.size():continue
		var kind:=int(rec.key[3])
		var item:=MeshInstance3D.new()
		item.name="Academy_"+str(batches.size())
		item.mesh=vaults[int(rec.group)].get_item_mesh(int(rec.item))
		item.material_override=atlas if kind==1 or kind==3 else sport if kind==2 else material
		item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if tier>0 or kind>0:item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.visibility_range_end_margin=1.75 if tier>=2 else 4.
		item.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(item)
		tris+=int(rec.tri)
		var extent:=item.mesh.get_aabb().size
		batches.append([item,tier,.508*Vector2(extent.x,extent.z).length()])
	var after:=Time.get_ticks_usec()
	var boxes:PackedFloat32Array=data.read(data.info.fixed).to_float32_array()
	for k in range(0,boxes.size(),7):
		ground.box(2,Vector3(boxes[k],boxes[k+1],boxes[k+2]),Vector3(boxes[k+3],boxes[k+4],boxes[k+5]),boxes[k+6])
	var slopes:PackedFloat32Array=data.read(data.info.ramps).to_float32_array()
	for k in range(0,slopes.size(),8):
		var size:=Vector3(slopes[k+3],slopes[k+4],slopes[k+5]).snapped(Vector3.ONE*.001)
		if not ground.primitives.has(size):
			var shape:=BoxShape3D.new()
			shape.size=size
			ground.primitives[size]=shape
		var rot:=Basis(Vector3.BACK,slopes[k+6]) if slopes[k+7]==0. else Basis(Vector3.RIGHT,-slopes[k+6])
		ground.part(2,Vector3(slopes[k],slopes[k+1],slopes[k+2]),ground.primitives[size],rot)
	for r in data.info.shelters:
		for i in range(floori(r[0]/28.),floori(r[1]/28.)+1):
			for j in range(floori(r[2]/28.),floori(r[3]/28.)+1):
				var index:=Vector2i(i,j)
				if not covers.has(index):covers[index]=[]
				covers[index].append(r)
	if get_parent() and get_parent().get("time")!=null:clock_node=get_parent()
	running=true
	stream(Vector3.ZERO,0.)
	print("Academy ",batches.size()," batches / ",tris," triangles / ",int(boxes.size()/7)+int(slopes.size()/8)," contacts. Prepare ",(stamp-begin)*.001," ms, mesh ",(after-stamp)*.001," ms, collision ",(Time.get_ticks_usec()-after)*.001," ms")

func covered(at:Vector3)->bool:
	var key:=Vector2i(floori(at.x/28.),floori(at.z/28.))
	if not covers.has(key):return false
	for r in covers[key]:
		if at.x>=r[0] and at.x<=r[1] and at.z>=r[2] and at.z<=r[3] and at.y>=r[4] and at.y<r[5]:return true
	return false

func stream(_at:Vector3,_dt:float)->void:
	if not running:return
	if shift!=district.shift:
		shift=district.shift
		var ranges:Array=MOBILE if district.phone else PC
		var factor:=lerpf(.78,1.,clampf((shift-.48)/.52,0.,1.))
		for r in batches:
			r[0].visibility_range_end=float(ranges[r[1]])*factor+float(r[2])
	var hour:float=float(clock_node.get("time")) if clock_node else 15.
	var dusk:=1.-smoothstep(-.13,.27,sin((hour-6.35)*PI/12.8))
	if absf(last_sky.x-district.wet)>.006 or absf(last_sky.y-dusk)>.01:
		last_sky=Vector2(district.wet,dusk)
		material.set_shader_parameter("clouds",last_sky)
		atlas.set_shader_parameter("dusk",dusk)
		sport.set_shader_parameter("clouds",last_sky)
