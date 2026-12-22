extends CharacterBody3D
const Model=preload("res://avatar.gd")
var model:Model
var body:=CollisionShape3D.new()
var app
var id:=""
var full:=""
var role:=""
var key:=""
var sex:=""
var role_index:=0
var hue:=Color.WHITE
var path:Array[Vector3]=[]
var current:=0
var segment:=1
var wait:=.0
var timer:=.0
var home:=Vector3.ZERO
var glance:=0.
var pace:=1.16
var running:=false
var yaw:=0.
var look:=.0
var fear:=.0
var react:=.0
var concern:=.0
var shock:=.0
var partner
var invited:=false
var hit_timer:=.0
var attention:=0.
var talk:=0.
var smile:=0.
var threat:=Vector3.ZERO
var down:=0.
var free_since:=0.
var last_goal:=Vector3.ZERO
var stuck_time:=.0
var avoid:=Vector3.ZERO
var step_time:=.0
var step_length:=.0
var ready_body:=false
var is_law:=false
var active:=true
var carry:=false
var job:=false
var cue:=""
var cue_left:=0.
var base_body_scale:=1.
var outfit:=""
var student_tag:=""
var circuit:RefCounted
var pose_time:=0.
var pose_distance:=0.
var phase_offset:=0
var look_id:=0

func setup(scene,info:Array):
	app=scene
	id=info[0]
	full=info[1]
	role=info[2]
	key=info[3]
	sex="F" if key in ["zhou","xia"] else "M"
	hue=Color(info[4])
	pace=info[5]
	for a in info[6]:path.append(Vector3(a[0],0.,a[1]))
	home=path[0]
	position=home+Vector3.UP*(app.land.height(home.x,home.z)+.034)
	is_law=role=="巡警"
	job=role in ["店员","志愿者","车主","值班员","巡警","骑手","图书管理员","维修师傅","餐厅阿姨"]
	yaw=PI if not is_law else 0.
	current=1 if path.size()>1 else 0
	timer=float(id.hash()%99)*.233
	phase_offset=absi(id.hash())%1009
	role_index=absi(id.hash())%7
	collision_layer=16
	collision_mask=1|2|4
	body.shape=CapsuleShape3D.new()
	body.shape.radius=.28
	body.shape.height=1.671
	body.position.y=.838
	add_child(body)
	floor_snap_length=.215
	floor_max_angle=.779
	base_body_scale=.966+.012*float(role_index)
	body.disabled=true
	if info.size()>=14:
		circuit=preload("res://street_guest.gd").new()
		circuit.setup(self,info)

func attach():
	if ready_body:return
	ready_body=true
	model=Model.new()
	add_child(model)
	if not is_law:
		look_id=absi((id+"gdut").hash())%3
		if id in ["tang","coach","wu","ji"]:look_id=0
		if id=="mei":look_id=1
		if id=="lane_bridge":look_id=1
		if id=="lane_gallery":look_id=2
	model.dress(key,false,app.mobile,hue,look_id)
	model.scale=Vector3.ONE*base_body_scale
	model.phase=fposmod(timer,.93)
	model.idle_clock=timer
	model.override_pose=gesture
	model.blink_wait=fposmod(timer,2.8)
	if is_law:uniform()
	else:model.make_remote(key,hue)
	if circuit:circuit.equip(self)
	body.disabled=false
	var pt:Vector3=app.physics.floor_point(position.x,position.z,position.y+.59)
	if absf(pt.y-position.y)<.43:position.y=pt.y+.034

func uniform():
	for tag in ["shirt","uniform"]:
		if not model.items.has(tag):continue
		var mat=model.items[tag].material_override
		if mat is StandardMaterial3D:mat.albedo_color=Color(.174,.298,.437)
	var hat:=BoneAttachment3D.new()
	model.rig.add_child(hat)
	hat.bone_name="head"
	var dome:=CylinderMesh.new()
	dome.top_radius=.11
	dome.bottom_radius=.12
	dome.height=.088
	var cover:=MeshInstance3D.new()
	cover.mesh=dome
	cover.position=Vector3(.0,.133,-.019)
	var cloth:=StandardMaterial3D.new()
	cloth.albedo_color=Color("112942")
	cloth.roughness=.79
	cover.material_override=cloth
	hat.add_child(cover)
	var visor:=MeshInstance3D.new()
	visor.mesh=SphereMesh.new()
	visor.scale=Vector3(.222,.017,.208)
	visor.position=Vector3(0.,.092,.087)
	visor.material_override=cloth
	hat.add_child(visor)
	var tag:=Label3D.new()
	tag.text="巡警"
	tag.font=preload("res://data/NotoSansSC-VF.ttf")
	tag.font_size=43
	tag.outline_size=7
	tag.pixel_size=.00172
	tag.no_depth_test=false
	tag.modulate=Color("b7dcff")
	tag.visibility_range_end=27.
	tag.position.y=2.071
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	add_child(tag)

func speak(label:String,sample:String="",direct:=false):
	cue=label
	cue_left=3.8
	talk=2.79
	if sample!="":app.sound.speak(sample,position,direct)

func engage(reason:String,at:Vector3):
	if is_law:return
	threat=at
	var side:=int(timer*10.)%2
	fear=maxf(fear,3.1+fposmod(timer,2.81))
	react=.08+.19*side
	concern=6.7
	smile=0.
	if reason=="struck":
		shock=1.
		hit_timer=4.07
		down=4.02
		fear=0.
	elif reason=="startled":fear=1.69
	else:attention=2.

func face(delta:Vector3,dt:float):
	if delta.length_squared()>.005:yaw=lerp_angle(yaw,atan2(delta.x,delta.z),1.-exp(-dt*6.84))

func body_step(dt:float,target:Vector3,rate:float,face_point:Vector3=Vector3.INF):
	attach()
	timer+=dt
	talk=maxf(0.,talk-dt)
	smile=maxf(0.,smile-dt)
	cue_left-=dt
	var request:=target-position
	request.y=0.
	var dist:=request.length()
	var desired:=request.normalized()*minf(rate,maxf(0.,dist-.08)*3.9)
	if free_since>0.:
		free_since-=dt
		desired=(desired+avoid*minf(rate,1.65)).limit_length(rate)
	if circuit and circuit.cycling:
		# Hands stay on the handlebars when chatting. Only steer to travel.
		if not face_point.is_finite() and request.length_squared()>.07:
			var aim:=desired if desired.length_squared()>.031 else request
			var steer:=angle_difference(yaw,atan2(aim.x,aim.z))
			yaw+=clampf(steer*(1.-exp(-dt*6.2)),-2.18*dt,2.18*dt)
			var forward:=Vector3(sin(yaw),0.,cos(yaw))
			desired=forward*maxf(.0,forward.dot(desired))
	elif face_point.is_finite():face(face_point-position,dt)
	elif desired.length()>.15:face(desired,dt)
	var before:=position
	var horizontal:=Vector3(velocity.x,0.,velocity.z).move_toward(desired,dt*(10. if rate>1.8 else 6.4))
	velocity=horizontal
	if not is_on_floor() and velocity.y<=0.:velocity.y=-minf(4.8,1.1+absf(position.y-app.land.height(position.x,position.z))*4.)
	else:velocity.y=-.08
	move_and_slide()
	if app.land.surface(position.x,position.z)==20:
		position=before
		velocity=Vector3.ZERO
	if position.y< -3.:
		position=home
		position.y=(circuit.ground(self,home.x,home.z) if circuit else app.land.height(home.x,home.z))+.063
	var travel:=Vector2(position.x-before.x,position.z-before.z).length()
	var speed:=travel/maxf(.0001,dt)
	if speed<.31 and desired.length()>.67:
		stuck_time+=dt
		if stuck_time>.365:
			avoid=desired.normalized().cross(Vector3.UP)*(1. if role_index%2 else -1.)
			free_since=.61
			stuck_time=.0
			if not is_law and not invited and path.size()>1:segment=-segment;current=clampi(current+segment,0,path.size()-1)
	else:stuck_time=.0
	model.rotation.y=yaw
	if circuit and circuit.cycling:circuit.roll_bike(self,travel,speed,dt)
	var dir:Vector3=app.player.position-position
	var gaze:=atan2(dir.x,dir.z)
	if is_instance_valid(partner) and dir.length()>3.8 and sin(.983*timer)>.38:
		var pair:Vector3=partner.position-position
		gaze=atan2(pair.x,pair.z)
	elif dir.length_squared()>45. and not is_law:gaze=yaw+.126*sin(timer*1.38)
	model.face_yaw=lerpf(model.face_yaw,clampf(angle_difference(yaw,gaze),-.52,.52),minf(1.,dt*5.2))
	model.face_pitch=.041*sin(timer*1.48)+.174*shock
	model.talking=move_toward(model.talking,1. if talk>0. else .0,dt*5.)
	model.smiling=move_toward(model.smiling,1. if smile>0. else .0,dt*3.1)
	# Retain 60 Hz physics and social interactions. Only thin the distant skeleton work.
	pose_time+=dt
	pose_distance+=travel
	var stride:=1
	var d2:=dir.length_squared()
	if model.remote:
		var threshold:float=(15.8 if app.mobile else 23.4)+(.0 if model.simple else 3.5)
		model.detail(d2>threshold*threshold and down<=.0 and attention<=.0)
	if d2>100. and not is_law and down<=0. and fear<=0.:
		var away:bool=dir.dot(app.camera.global_transform.basis.z)<0.
		if away:stride=5 if d2>625. else 3
		elif d2>2116.:stride=5
		elif d2>900.:stride=3
		elif d2>289.:stride=2
	if (Engine.get_physics_frames()+phase_offset)%stride==0 or pose_time>.091:
		model.update_pose(pose_time,pose_distance,pose_distance/maxf(pose_time,.0001),is_on_floor())
		pose_distance=0.
		pose_time=0.
	step_length+=travel
	look+=dt
	if step_length>.94 and dir.length_squared()<29. and look>.27 and (not circuit or not circuit.cycling):
		step_length=.0
		look=0.
		app.sound.emit_fx("step0"+str(1+int(timer*3.)%6),position,-25. if not is_law else -15.)

func wander(dt:float):
	if not active:return
	var distance:=position.distance_to(app.player.position)
	if distance>76. and not invited:
		if ready_body and visible:
			visible=false
			body.disabled=true
			pose_time=0.
			pose_distance=0.
		return
	if not ready_body:attach()
	if circuit and circuit.cycling and not circuit.chassis.visible:circuit.equip(self)
	if not visible:visible=true
	if body.disabled:body.disabled=false
	attention-=dt
	hit_timer-=dt
	concern-=dt
	down-=dt
	react-=dt
	fear-=dt
	wait-=dt
	shock=move_toward(shock,1. if down>0. else 0.,dt*1.4)
	var target:Vector3=path[current]
	var facing:=Vector3.INF
	var velocity_goal:=pace
	if down>0. or react>0.:
		target=position
		facing=threat
	elif fear>0.:
		var out:=position-threat
		out.y=0.
		if out.length()<.1:out=Vector3.LEFT
		target=position+out.normalized()*2.4
		velocity_goal=3.14
	elif attention>0. or (not app.driving() and distance<2.65 and not invited):
		target=position
		facing=app.player.position
	elif invited:
		target=app.player.position-app.player.forward()*1.4+Vector3(.42,0.,.26)
		velocity_goal=1.48 if distance<3.7 else 3.84
		if distance<1.72:target=position;facing=app.player.position
	elif wait>0. or path.size()==1:
		target=position
		if is_instance_valid(partner):facing=partner.position
		elif distance<4.8:facing=app.player.position
	elif Vector2(position.x-target.x,position.z-target.z).length()<.37:
		if current==path.size()-1 or current==0:segment=1 if current==0 else -1
		current=clampi(current+segment,0,path.size()-1)
		wait=(1.6+2.53*(1.+sin(timer*.75))) if not circuit else circuit.cooldown(self)
		target=position
	else:
		if is_instance_valid(partner):
			if partner.position.distance_to(position)>1.84:
				var ahead:Vector3=target-position
				if ahead.dot(partner.position-position)<0.:velocity_goal*=.44
				else:velocity_goal*=1.17
	if not job and concern<=0. and app.time>21. and not invited:velocity_goal*=1.16
	if circuit:velocity_goal=circuit.pace(self,distance,velocity_goal,target,dt)
	body_step(dt,target,velocity_goal,facing)

func gesture(a,row:Array[Transform3D],delta:float):
	if is_law:return
	var effect:float=clampf(minf(1.-a.amount,smile),0.,1.)
	var alarm:float=clampf(maxf(shock,minf(1.,maxf(0.,react)*8.)),0.,1.)
	if effect<.005 and alarm<.005:return
	if alarm>.01:
		var pivot:Vector3=row[a.ids.pelvis].origin
		var lean:=Basis(Vector3.RIGHT,alarm*.457)
		for i in row.size():
			var n:String=a.bones[i]
			if n.begins_with("thigh") or n.begins_with("calf") or n.begins_with("foot") or n.begins_with("ball") or n=="Root":continue
			var body:=row[i]
			body.origin=pivot+lean*(body.origin-pivot)
			body.basis=lean*body.basis
			row[i]=body
	var s:float=.68*effect+.84*alarm
	for side in ["_r","_l"]:
		if side=="_l" and alarm<.02:continue
		var elbow:Vector3=row[a.ids["lowerarm"+side]].origin
		var move:=Basis(Vector3.RIGHT,-s*1.066)*Basis(Vector3.BACK,(.376 if side=="_l" else -.376)*s)
		for i in row.size():
			var n:String=a.bones[i]
			if not n.ends_with(side) or not (n.begins_with("hand") or n.begins_with("lowerarm") or n.contains("_0")):continue
			var part:=row[i]
			part.origin=elbow+move*(part.origin-elbow)
			part.basis=move*part.basis
			row[i]=part
