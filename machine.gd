extends Node3D
const Data=preload("res://archive.gd")
const COAT=preload("res://coach.gdshader")
static var library: Dictionary={}
static var metal_mats: Dictionary={}
var parts:Dictionary={}
var surface:Array[ShaderMaterial]=[]
var lamps:Dictionary={}
var kind:=""
var crank:=0.
var spin:=0.
var steer:=0.
var tint:Color=Color("187b91")
var dents:=Vector4.ZERO
var front_turn:=0.
var last_light:=-1
var dashboard:Label3D
var shadow:MeshInstance3D
var visible_speed:=-1
var car:=false

static func load_objects():
	if not library.is_empty():return
	var file:=Data.new()
	if not file.open("res://data/transit.gda","GDV1"):push_error("Missing transit data");return
	for key in file.info.kinds:
		var row:Array=file.info.kinds[key]
		for r in row:
			if r.has("geo"):
				var g:Dictionary=file.info.meshes[int(r.geo)]
				if not g.has("mesh"):g.mesh=file.mesh(g)
				r.mesh=g.mesh
		library[key]=row

func paint(slot:String)->Material:
	if slot=="window":
		if not metal_mats.has(slot):
			var glass:=StandardMaterial3D.new()
			glass.albedo_color=Color(.099,.201,.207,.252)
			glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.cull_mode=BaseMaterial3D.CULL_DISABLED
			glass.roughness=.084
			glass.metallic=.37
			glass.metallic_specular=.71
			metal_mats[slot]=glass
		return metal_mats[slot]
	var static_mat:=slot in ["cycle","rim","inside","mirror","dash"]
	if static_mat and metal_mats.has(slot):return metal_mats[slot]
	var mat:=ShaderMaterial.new()
	mat.shader=COAT
	var rough:=.39
	var reflect:=.09
	match slot:
		"body":
			rough=.263
			reflect=.43
			mat.set_shader_parameter("paint",tint)
			mat.set_shader_parameter("lacquer",true)
		"alloy","plate":
			rough=.264
			reflect=.71
		"inside":
			rough=.73
			reflect=.018
		"rim":
			rough=.527
			reflect=.226
		"cycle":
			rough=.36
			reflect=.291
		"mirror":
			rough=.057
			reflect=.89
		"lamp","tail","brake","reverse","dash":
			rough=.182
			if slot!="dash":lamps[slot]=mat
			else:mat.set_shader_parameter("lights",.67)
	mat.set_shader_parameter("gloss",rough)
	mat.set_shader_parameter("metal",reflect)
	if static_mat:metal_mats[slot]=mat
	elif car:surface.append(mat)
	return mat

func setup(k:String,color:Color):
	kind=k
	car=k=="car"
	tint=color
	load_objects()
	var hierarchy:Array[Node3D]=[]
	for r in library[k]:
		var n:Node3D
		if r.has("mesh"):
			var m:=MeshInstance3D.new()
			m.mesh=r.mesh
			m.material_override=paint(r.mat)
			if r.mat in ["window","lamp","dash","plate"]:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n=m
		else:n=Node3D.new()
		n.name=r.name
		n.position=Vector3(r.pos[0],r.pos[1],r.pos[2])
		n.rotation=Vector3(r.rot[0],r.rot[1],r.rot[2])
		if r.parent<0:add_child(n);n.rotation.y=PI
		else:hierarchy[int(r.parent)].add_child(n)
		hierarchy.append(n)
		parts[r.name]=n
	if car:
		dashboard=Label3D.new()
		dashboard.text="0"
		dashboard.font=preload("res://data/NotoSansSC-VF.ttf")
		dashboard.font_size=44
		dashboard.outline_size=0
		dashboard.pixel_size=.00128
		dashboard.shaded=false
		parts.car.add_child(dashboard)
		dashboard.position=Vector3(-.381,.951,-.565)
		dashboard.rotation.x=-.086
		dashboard.visibility_range_end=4.
	lens(false,false,false)

func bend(next:Vector4)->void:
	dents=next.clamp(Vector4.ZERO,Vector4.ONE)
	for m in surface:m.set_shader_parameter("dents",dents)

func lens(brake:bool,back:bool,night:bool)->void:
	var key:=int(brake)+int(back)*2+int(night)*4
	if last_light==key:return
	last_light=key
	for s in lamps:
		var value:=0.
		match s:
			"brake":value=4.84 if brake else .17
			"lamp":value=3.24 if night else .4
			"tail":value=2.51 if night else .4
			"reverse":value=3.83 if back else 0.
		lamps[s].set_shader_parameter("lights",value)

func adjust(ds:float,turn:float,pedal:bool,speed:float,travel:=Vector4.ZERO)->void:
	steer=turn
	spin=fposmod(spin-ds/(.239 if kind=="scooter" else .333),TAU)
	if car:
		var idx:=0
		for s in [-1.,1.]:
			var adj:=atan(tan(turn)/(1.+s*.765/2.7*tan(turn)))
			for w in ["front","rear"]:
				var n:Node3D=parts[w+("Left" if s<0. else "Right")]
				n.position.y=.333+travel[idx]
				n.basis=Basis(Vector3.UP,(PI if s<0. else 0.)+(adj if w=="front" else .0))*Basis(Vector3.RIGHT,s*spin)
				idx+=1
		front_turn=clampf(turn*10.1,-4.5,4.5)
		parts.helm.rotation.z=front_turn
		var next_speed:=roundi(absf(speed)*3.6)
		if visible_speed!=next_speed:
			visible_speed=next_speed
			dashboard.text=str(visible_speed)
	else:
		parts.rear.rotation.x=spin
		parts.front.rotation.x=spin
		if kind=="bicycle":
			parts.fork.rotation.y=turn
			if pedal:crank=fposmod(crank-ds/.726,TAU)
			parts.crank.rotation.x=crank
			parts.pedal0.rotation.x=-crank
			parts.pedal1.rotation.x=-crank
		else:
			parts.front.rotation.y=turn
