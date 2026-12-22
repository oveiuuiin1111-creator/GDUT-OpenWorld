extends Node3D
## Campus-scale walkable residential galleries. Only the photographed room in West Seven
## carries a private interior. All geometry is baked in world coordinates, no door teleport.
const Pack=preload("res://archive.gd")
const Finish=preload("res://courts.gdshader")
const RANGE=[
	[147.,85.,44.,20.,29.,14.,8.,47.],
	[248.,131.,73.,29.,48.,22.,12.,78.],
	[354.,168.,92.,46.,71.,31.,18.,108.]
]
var material:=ShaderMaterial.new()
var bases:Array[Mesh]=[]
var contours:Array[BoxShape3D]=[]
var contours_static:Array[Shape3D]=[]
var plots:Array=[]
var door:=Vector3(-1143.525,10.57,-372.45)
var crossing:Array=[]
var district
var last_wet:=-1.
var last_time:=-1.
var last_level:=-1
var last_at:=Vector3.INF
var chunks:Array=[]
var clean_items:Array[MultiMeshInstance3D]=[]
var lights:=PackedVector3Array()
var luminaires:Array[OmniLight3D]=[]
var active:=false

func folds()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx:=13
	var ny:=5
	for face in [1.,-1.]:
		var start:=0 if face>0. else (nx+1)*(ny+1)
		for j in ny+1:
			var t:=float(j)/ny
			for i in nx+1:
				var k:=float(i)/nx
				var u:=k-.5
				var ripple:=cos(k*PI*6.+t*.85)*.279+sin(k*PI*10.)*.108
				st.add_vertex(Vector3(u*(.94+.06*t),.5-t+.037*t*sin(PI*3.*k),ripple*lerpf(.44,1.,t)+.065*face))
		for j in ny:
			for i in nx:
				var lo:=start+j*(nx+1)+i
				var hi:=lo+nx+1
				var indices:=[lo,lo+1,hi,hi,lo+1,hi+1]
				if face<0.:indices.reverse()
				for k in indices:st.add_index(k)
	st.generate_normals()
	return st.commit()

func terrace_face()->ArrayMesh:
	# Two triangle caps. The projection matrix in the instanced mesh encodes
	# all three corners of a real polygon, including the sloping link surfaces.
	var pts:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for sign_value in [1.,-1.]:
		var face:=[Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(-.5,.5)]
		if sign_value<0.:face.reverse()
		for v in face:
			pts.append(Vector3(v.x,.5*sign_value,v.y))
			normals.append(Vector3.UP*sign_value)
			uv.append(v+Vector2(.5,.5))
	var buffers:=[]
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX]=pts
	buffers[Mesh.ARRAY_NORMAL]=normals
	buffers[Mesh.ARRAY_TEX_UV]=uv
	var surface:=ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	return surface

func plaza_surfaces(desc:Dictionary,ground):
	for s in desc.get("horizontal",[]):
		ground.box(2,Vector3(s[0],s[1],s[2]),Vector3(s[3],s[4],s[5]),float(s[6]))
	if desc.has("slabs"):
		var points:=PackedVector3Array()
		var src:Array=desc.slabs
		for i in range(0,src.size(),3):points.append(Vector3(src[i],src[i+1],src[i+2]))
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(points)
		contours_static.append(shape)
		ground.part(2,Vector3.ZERO,shape)

func setup(world,ground)->void:
	if active:return
	var start:=Time.get_ticks_msec()
	var pack=Pack.new()
	if not pack.open("res://data/courts.gdcity","QU04"):
		push_error("Courtyard geometry unavailable")
		return
	district=world
	plots=pack.info.dorms
	var portal:Array=pack.info.description.door
	door=Vector3(portal[0],portal[1],portal[2])
	crossing=pack.info.description.crossing
	world.viaduct.setup(pack.info.description.get("overpass",[]),ground)
	material.shader=Finish
	material.set_shader_parameter("asphalt",preload("res://data/maps/road.jpg"))
	material.set_shader_parameter("signs",pack.texture(0,int(world.phone)))
	material.set_shader_parameter("surface",pack.texture(1,int(world.phone)))
	if pack.info.images.size()>2:material.set_shader_parameter("bridge_surface",pack.texture(2,int(world.phone)))
	material.set_shader_parameter("compact",world.phone)
	bases.append(BoxMesh.new())
	for ring in [7,16]:
		var m:=CylinderMesh.new()
		m.radial_segments=ring
		m.rings=0
		m.top_radius=.5
		m.bottom_radius=.5
		m.height=1.
		bases.append(m)
	bases.append(folds())
	bases.append(terrace_face())
	var coords:Dictionary={}
	for plot in plots:
		var span:float=plot[2]-5.4
		coords[plot[4]]=Vector4(plot[0],plot[1],plot[2]*.5,span/roundf(span/3.65))
	# Use an explicit AABB instead of asking the renderer to read back the instance buffer.
	for g in pack.info.parts:
		var kind:=int(g[2])
		var level:=int(g[1])
		var a:Array=g[4]
		var bounds:=AABB(Vector3(a[0],a[1],a[2]),Vector3(a[3],a[4],a[5]))
		var batch:=MultiMesh.new()
		batch.mesh=bases[kind]
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_custom_data=true
		batch.custom_aabb=AABB(-bounds.size*.5,bounds.size)
		batch.instance_count=int(g[3][1])/64
		batch.buffer=pack.read(g[3]).to_float32_array()
		var node:=MultiMeshInstance3D.new()
		node.multimesh=batch
		node.position=bounds.get_center()
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		node.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		node.material_override=material
		if coords.has(g[0]):node.set_instance_shader_parameter("court_area",coords[g[0]])
		node.name=g[0]+"_"+str(chunks.size())
		add_child(node)
		if g[0]=="drying":clean_items.append(node)
		chunks.append([node,level,.5*bounds.size.length(),kind])
	# Physics remains connected when a distant façade is culled.
	var geometry_time:=Time.get_ticks_msec()-start
	var params:PackedFloat32Array=pack.read(pack.info.shapes).to_float32_array()
	for i in range(0,params.size(),7):
		var p:=Vector3(params[i],params[i+1],params[i+2])
		var s:=Vector3(params[i+3],params[i+4],params[i+5])
		if absf(params[i+6])<.000001:
			ground.box(2,p,s)
		else:
			var shape:=BoxShape3D.new()
			shape.size=s
			contours.append(shape)
			ground.part(2,p,shape,Basis(Vector3.BACK,params[i+6]))
	plaza_surfaces(pack.info.description,ground)
	for p in pack.info.lights:lights.append(Vector3(p[0],p[1],p[2]))
	for i in (2 if world.phone else 5):
		var lamp:=OmniLight3D.new()
		lamp.light_color=Color(1.,.89,.736)
		lamp.light_energy=.0
		lamp.omni_range=4.82
		lamp.omni_attenuation=1.23
		lamp.shadow_enabled=false
		lamp.light_specular=.29
		lamp.visible=false
		add_child(lamp)
		luminaires.append(lamp)
	active=true
	stream(Vector3(-1046.5,1.7,-353.76),.01)
	print("Residences ",plots.size()," bodies   ",chunks.size()," groups   ",geometry_time," ms geometry   ",params.size()/7," contacts in ",Time.get_ticks_msec()-start-geometry_time," ms")

func set_linen(on_rack:bool)->void:
	for item in clean_items:item.visible=on_rack

func set_quality(tier:int)->void:
	last_level=tier
	for q in chunks:
		var node:MultiMeshInstance3D=q[0]
		var kind:int=q[1]
		var limit:float=RANGE[tier][kind]
		var extra:float=q[2]
		node.visibility_range_end=limit+extra
		node.visibility_range_end_margin=minf(4.,limit*.081)
		var cast:bool=kind==0 or kind==7 or (tier>0 and kind==1 and q[3]==0) or (tier==2 and kind==4 and q[3]==0)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func relight(at:Vector3)->void:
	var spots:Array[Vector3]=[]
	var scores:Array[float]=[]
	if absf(at.z+376.75)<25. and at.x< -1010. and at.x> -1252.:
		for lamp in lights:
			var delta:=lamp-at
			if delta.y<-.25 or delta.y>4.756:continue
			var dist:=delta.length_squared()
			if dist>115.:continue
			var i:=scores.bsearch(dist)
			if i<luminaires.size():
				scores.insert(i,dist)
				spots.insert(i,lamp)
				if scores.size()>luminaires.size():
					scores.pop_back()
					spots.pop_back()
	for k in luminaires.size():
		var light:=luminaires[k]
		light.visible=k<spots.size()
		if light.visible:
			light.position=spots[k]
			light.light_energy=(1.34+.41*last_time)*(1.-smoothstep(28.,112.,scores[k]))
	last_at=at

func stream(at:Vector3,_dt:float,hour:=16.1)->void:
	if not active:return
	if last_level!=district.level:set_quality(district.level)
	if absf(last_wet-district.wet)>.008:
		last_wet=district.wet
		material.set_shader_parameter("wet",last_wet)
	var night:=1.-smoothstep(-.098,.146,sin((hour-6.35)*PI/12.8))
	if absf(last_time-night)>.012:
		last_time=night
		material.set_shader_parameter("night",night)
		last_at=Vector3.INF
	if last_at.distance_squared_to(at)>.25:relight(at)

func building(p:Vector3)->Array:
	if p.z> -210. or p.z< -538. or p.x> -147.:return []
	for g in plots:
		if absf(p.z-g[1])<11.3 and absf(p.x-g[0])<g[2]*.5+.07:return g
	return []

func on_walkway(p:Vector3)->bool:
	return crossing.size()>=5 and p.x>=float(crossing[0])-.138 and p.x<=float(crossing[1])+.138 and absf(p.z-float(crossing[3]))<float(crossing[4])+.064 and absf(p.y-float(crossing[2]))<1.25

func in_room(p:Vector3)->bool:
	var q:=p-door
	return absf(q.x)<1.83 and absf(q.y)<1.89 and q.z>=.031 and q.z<5.344

func label(p:Vector3)->String:
	if on_walkway(p):return "西一  ↔  西七   ·   四楼天桥"
	if in_room(p):return "西七   ·   四楼寝室"
	var g:=building(p)
	if g.is_empty():return ""
	if p.y>22.6:return g[3]+"   ·   屋面"
	var level:=1 if p.y<1.976 else clampi(roundi((p.y-3.95)/3.31)+2,2,7)
	return "%s   ·   %d 层"%[g[3],level]
