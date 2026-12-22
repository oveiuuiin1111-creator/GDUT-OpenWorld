extends Node3D
## All poses use the same skinned geometry. Local player head is hidden by a camera layer only.
const Stream=preload("res://archive.gd")
static var libraries: Dictionary={}
static var remote_meshes: Dictionary={}
var remote:MeshInstance3D
var simple:=false
var wardrobes:Array[Node3D]=[]
var bones: Array
var joints: PackedVector3Array
var ids: Dictionary
var clips: Dictionary
var size: float
var eye: Vector3
var rig:=Skeleton3D.new()
var items: Dictionary={}
var phase:=0.
var idle_clock:=0.
var amount:=0.
var effort:=0.
var travel:=0.
var face_yaw:=0.
var face_pitch:=0.
var talking:=0.
var smiling:=0.
var blink_wait:=2.6
var sprint_mix:=0.
var look_at_self:=false
var local:=false
var skin_name: String
var contact:=-1
var override_pose: Callable

static func build_library(key:String,minimum:bool)->Dictionary:
	if libraries.has(key):return libraries[key]
	var db:=Stream.new()
	if not db.open("res://data/"+key+".gdh","HUM1"):return {}
	var meta:Dictionary=db.info
	var map:Dictionary={}
	var indices:Dictionary={}
	var rest:=PackedVector3Array()
	var skin:=Skin.new()
	for i in meta.bones.size():
		indices[meta.bones[i]]=i
		var t:Array=meta.joints[i]
		rest.append(Vector3(t[0],t[1],t[2]))
		skin.add_bind(i,Transform3D(Basis.IDENTITY,-rest[i]))
	var surfaces:={}
	var images:={}
	for e in meta.meshes:
		var tag:String=e.name
		var idx:=int(meta.tex[tag])
		if not images.has(idx):images[idx]=db.texture(idx,1 if minimum else 0)
		var mat:=StandardMaterial3D.new()
		mat.albedo_texture=images[idx]
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness=.84
		mat.metallic_specular=.24
		match tag:
			"exposed","head","collar":
				mat.roughness=.66
				mat.metallic_specular=.29
				mat.albedo_color=Color(.945,.909,.879)
			"eyes":
				mat.roughness=.23
				mat.metallic_specular=.45
			"hair","brows":
				mat.roughness=.63
				mat.metallic_specular=.23
				mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold=.28
				mat.cull_mode=BaseMaterial3D.CULL_DISABLED
				mat.albedo_color=Color(.55,.51,.48)
			"uniform":
				mat.cull_mode=BaseMaterial3D.CULL_DISABLED
				mat.metallic_specular=.17
			"shoe":
				mat.roughness=.72
		var piece:=ArrayMesh.new()
		if tag=="head" and meta.has("expressions"):
			var shapes:Array[Array]=[]
			piece.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
			for expr in meta.expressions:
				piece.add_blend_shape(expr.label)
				var shape:=[]
				shape.resize(Mesh.ARRAY_MAX)
				shape[Mesh.ARRAY_VERTEX]=db.vector(expr.v,TYPE_PACKED_VECTOR3_ARRAY,12)
				shape[Mesh.ARRAY_NORMAL]=db.vector(expr.n,TYPE_PACKED_VECTOR3_ARRAY,12)
				shapes.append(shape)
			piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,db.arrays(e),shapes)
		else:
			piece=db.mesh(e)
		if tag=="shirt":
			var fabric:=ShaderMaterial.new()
			fabric.shader=preload("res://textile.gdshader")
			piece.surface_set_material(0,fabric)
		else:
			piece.surface_set_material(0,mat)
		surfaces[tag]=piece
	var anims:={}
	for name in meta.clips:
		var c:Dictionary=meta.clips[name]
		var raw:=db.read(c.keys).to_float32_array()
		var keys:Array=[]
		for f in int(c.n):
			var row:Array[Transform3D]=[]
			for i in meta.bones.size():
				var a:int=(f*meta.bones.size()+i)*7
				var q:=Quaternion(raw[a+3],raw[a+4],raw[a+5],raw[a+6]).normalized()
				row.append(Transform3D(Basis(q),Vector3(raw[a],raw[a+1],raw[a+2])))
			keys.append(row)
		anims[name]={"frames":keys,"stride":float(c.stride),"n":int(c.n),"seconds":float(c.seconds)}
	map={"skin":skin,"surfaces":surfaces,"bones":meta.bones,"joints":rest,"ids":indices,"clips":anims,"eye":Vector3(0.,meta.eye[1],meta.eye[2]),"height":meta.height}
	libraries[key]=map
	return map

static var student_looks:Dictionary={}
static var hair_atlas:Dictionary={}
static var style_data:Stream
static func student_style(key:String,choice:int,phone:bool)->Dictionary:
	var code:=key+str(choice)
	if choice<1:return {}
	if student_looks.has(code):return student_looks[code]
	if not style_data:
		style_data=Stream.new()
		if not style_data.open("res://data/styles.gdh","STY1"):return {}
	if not style_data.info.looks.has(code):return {}
	var db:=style_data
	var copy:Dictionary=db.info.looks[code]
	var lib:Dictionary=build_library(key,phone)
	var entries:Dictionary={}
	var clip_index:=int(copy.hair)
	if not hair_atlas.has(clip_index):hair_atlas[clip_index]=db.texture(clip_index,2 if phone else 1)
	for e in copy.meshes:
		var tag:String=e.name
		var mesh:=ArrayMesh.new()
		if tag=="head":
			var shapes:Array[Array]=[]
			mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
			for expr in copy.expressions:
				mesh.add_blend_shape(expr.label)
				var shape:=[]
				shape.resize(Mesh.ARRAY_MAX)
				shape[Mesh.ARRAY_VERTEX]=db.vector(expr.v,TYPE_PACKED_VECTOR3_ARRAY,12)
				shape[Mesh.ARRAY_NORMAL]=db.vector(expr.n,TYPE_PACKED_VECTOR3_ARRAY,12)
				shapes.append(shape)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,db.arrays(e),shapes)
		else:mesh=db.mesh(e)
		var mat:Material=lib.surfaces[tag].surface_get_material(0)
		if tag=="hair":
			var variation:StandardMaterial3D=mat.duplicate()
			variation.albedo_texture=hair_atlas[clip_index]
			variation.albedo_color=Color(.468,.401,.368) if choice==1 else Color(.631,.567,.532)
			mat=variation
		if tag in ["head","collar"]:
			var tone:StandardMaterial3D=mat.duplicate()
			tone.albedo_color=Color(.892,.834,.777) if choice==1 else Color(.977,.931,.907)
			mat=tone
		mesh.surface_set_material(0,mat)
		entries[tag]=mesh
	student_looks[code]=entries
	return entries

static func warm_students(scene):
	# Inflate each shared appearance once during loading, never on a turn.
	for key in ["lin","xia","yu","zhou"]:
		for style in [1,2]:
			student_style(key,style,scene.mobile)
		await scene.get_tree().process_frame
	if style_data and style_data.file:style_data.file.close()

func dress(key:String,player:=false,phone:=false,tint:=Color.WHITE,look_id:=0)->void:
	skin_name=key
	var lib:=build_library(key,phone)
	var styled:=student_style(key,look_id,phone)
	local=player
	size=lib.height
	eye=lib.eye
	bones=lib.bones
	joints=lib.joints
	ids=lib.ids
	clips=lib.clips
	add_child(rig)
	# Global fitted transforms are stored in model space to support shared motion clips and reach targets.
	for i in bones.size():
		rig.add_bone(bones[i])
		rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,joints[i]))
	rig.reset_bone_poses()
	for tag in lib.surfaces:
		var section:=MeshInstance3D.new()
		section.name=tag
		section.mesh=styled.get(tag,lib.surfaces[tag])
		section.skin=lib.skin
		section.skeleton=NodePath("..")
		if player and tag in ["head","hair","eyes","brows","collar"]:section.layers=2
		if tag=="shirt":
			var t:ShaderMaterial=section.mesh.surface_get_material(0).duplicate()
			t.set_shader_parameter("dye",tint if tint!=Color.WHITE else Color("dde0d2") if key=="lin" else Color("566a87"))
			section.material_override=t
		if tag=="uniform" and tint!=Color.WHITE and not lib.surfaces.has("shirt"):
			var mat:StandardMaterial3D=section.mesh.surface_get_material(0).duplicate()
			mat.albedo_color=tint
			section.material_override=mat
		section.custom_aabb=AABB(Vector3(-1.,-.32,-1.),Vector3(2.,2.7,2.))
		section.visibility_range_end=0. if local else 67.
		rig.add_child(section)
		items[tag]=section
	update_pose(0.,0.,0.)

func make_remote(key:String,tint:Color):
	# A single tinted draw, skinned to the same rig. The reduced surfaces
	# are generated offline and shared by students with the same base body.
	if remote_meshes.is_empty():
		var disk:=Stream.new()
		if disk.open("res://data/distant.gdh","DST1"):
			for name_key in disk.info:remote_meshes[name_key]=disk.mesh(disk.info[name_key])
	if not remote_meshes.has(key):return
	remote=MeshInstance3D.new()
	remote.mesh=remote_meshes[key]
	remote.skin=libraries[key].skin
	remote.skeleton=NodePath("..")
	var cloth:=ShaderMaterial.new()
	cloth.shader=preload("res://distant.gdshader")
	cloth.set_shader_parameter("dye",tint)
	remote.material_override=cloth
	remote.custom_aabb=AABB(Vector3(-1.,-.32,-1.),Vector3(2.,2.7,2.))
	remote.visibility_range_end=67.
	remote.hide()
	rig.add_child(remote)

func detail(distant:bool):
	if not remote or simple==distant:return
	simple=distant
	for key in items:items[key].visible=not distant
	for item in wardrobes:item.visible=not distant
	remote.visible=distant

func bone_pos(key:String)->Vector3:
	return rig.get_bone_pose_position(ids[key])

func poses_for(clip: Dictionary,alpha:float)->Array[Transform3D]:
	var p:float=alpha*clip.n
	var k:=floori(p)%int(clip.n)
	var u:float=p-floorf(p)
	var a:Array=clip.frames[k]
	var b:Array=clip.frames[(k+1)%int(clip.n)]
	var row:Array[Transform3D]=[]
	for i in bones.size():row.append(a[i].interpolate_with(b[i],u))
	return row

func update_pose(dt:float,distance:float,speed:float,grounded:=true,rev:=false) -> void:
	idle_clock+=dt
	contact=-1
	amount=move_toward(amount,smoothstep(.015,.86,speed),dt*7.1)
	effort=move_toward(effort,smoothstep(1.7,2.6,speed),dt*4.2)
	sprint_mix=move_toward(sprint_mix,smoothstep(2.63,3.44,speed),dt*4.8)
	var tempo:=smoothstep(1.03,1.55,speed)
	var slow:Dictionary=clips.walk if speed<1.63 else clips.brisk
	var fast:Dictionary=clips.brisk if speed<1.63 else clips.run
	var mix_amount:=tempo if speed<1.63 else effort
	if speed>2.63:
		slow=clips.run
		fast=clips.sprint
		mix_amount=sprint_mix
	var stride:=lerpf(slow.stride,fast.stride,mix_amount)
	var old:=phase
	if grounded and distance>0.00001:
		travel+=distance
		phase=fposmod(phase+( -distance if rev else distance)/maxf(.6,stride),1.)
		if floori(phase*2.)!=floori(old*2.) and speed>.42:contact=floori(phase*2.)
	var base:Array=clips.idle.frames[0]
	var row:Array[Transform3D]=[]
	if amount>.0001:
		row=poses_for(fast if mix_amount>=.99999 else slow,phase)
		if mix_amount>.00001 and mix_amount<.99999:
			var b:=poses_for(fast,phase)
			for i in bones.size():row[i]=row[i].interpolate_with(b[i],mix_amount)
		if amount<.99999:
			for i in bones.size():row[i]=base[i].interpolate_with(row[i],amount)
	else:
		row.assign(base)
	var drift:float=.0051*sin(1.96*idle_clock)*(1.-amount)
	var chest:float=.0047*sin((2.14+effort*1.64)*idle_clock)
	for i in row.size():
		var h:float=clampf((row[i].origin.y-.28)/.84,0.,1.)
		row[i].origin+=Vector3(drift*h,chest*h,0.)
	var head:Transform3D=row[ids.head]
	head.basis=Basis(Vector3.UP,face_yaw)*head.basis*Basis(Vector3.RIGHT,face_pitch)
	head.origin.y+=talking*.006*sin(10.4*idle_clock)
	row[ids.head]=head
	blink_wait-=dt
	if blink_wait<-.18:blink_wait=2.55+1.52*(1.+sin(idle_clock*3.17))
	if not simple:
		var head_mesh:MeshInstance3D=items.head
		head_mesh.set_blend_shape_value(0,clampf(1.-absf(blink_wait+.078)/.087,0.,1.))
		head_mesh.set_blend_shape_value(1,smiling*.44)
		head_mesh.set_blend_shape_value(2,talking*(.28+.23*sin(idle_clock*22.4)+.16*sin(idle_clock*37.)))
	if override_pose.is_valid():override_pose.call(self,row,dt)
	for i in row.size():rig.set_bone_pose(i,row[i])
