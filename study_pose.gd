extends Node3D
## Seated students occupy a chair that is already part of the environment.
## All limb targets are in the local +Z facing frame. World-space seat and desk
## heights come from the generated furniture so a pose never floats up a storey.
const Avatar=preload("res://avatar.gd")
const IK=preload("res://seat.gd")
var model:Avatar
var solver:=IK.new()
var clock:=0.
var step_time:=0.
var step_count:=0
var activity:=""
var key:=""
var seat_h:=.497
var surface_h:=.755
var reach:=.455
var typing:=true
var focus:=0.
var partner:=.0
var hand_error:=0.
var foot_error:=0.
var seated:=true
var tray:Node3D
var initialized:=false
var config:Array=[]
var head_center:=Vector3.ZERO
var origin:=Vector3.ZERO
var identity:=0
var phone_site:=false
var idle_bias:=0.

func bind(row:Array,phone:bool):
	config=row
	key=row[0]
	activity=row[1]
	origin=row[2]
	position=origin
	rotation.y=float(row[3])
	seat_h=float(row[4])
	surface_h=float(row[5])
	reach=float(row[6])
	phone_site=phone
	identity=absi(key.hash())
	idle_bias=(float(identity%101)-50.)*.00057
	clock=fposmod(float(identity%546)*.1237,21.)
	visible=false
	seated=activity!="counter"
	head_center=origin+Vector3.UP*((seat_h+.746) if seated else 1.515)
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF

func awaken():
	if initialized:return
	model=Avatar.new()
	add_child(model)
	model.dress(config[7],false,phone_site,Color(config[8]))
	model.idle_clock=clock
	model.blink_wait=.41+fmod(clock,3.31)
	if seated:
		solver.prepare(model,null)
		model.override_pose=seated_pose
	elif activity=="counter":
		model.override_pose=counter_pose
	initialized=true
	model.update_pose(.016,0.,0.,true)
	if config.size()>10 and config[10]!="":
		tray=preload("res://study_props.gd").make(config[10],reach,surface_h,identity)
		add_child(tray)
		if config.size()>11:tray.position.x=config[11]

func near_update(dt:float,dist:float,viewer:Vector3,addressed:bool,talking:bool,lit:bool):
	if not initialized:awaken()
	visible=true
	step_time+=dt
	var period:=.0 if dist<6.6 or addressed else (.048 if dist<14. else .117)
	if step_time<period:return
	var step:=minf(step_time,.139)
	step_time=0.
	step_count+=1
	clock+=step
	typing=lit
	var interest:=0.
	if dist<3.2 and (sin(clock*.914+idle_bias*19.5)>.43 or not seated):interest=.64
	if addressed:interest=1.
	focus=move_toward(focus,interest,step*(3.4 if interest>0. else 1.82))
	var local_view:=to_local(viewer)
	var pitch:=clampf(-atan2(local_view.y-(seat_h+.746 if seated else 1.515),maxf(.2,Vector2(local_view.x,local_view.z).length())),-.379,.408)
	var mx:=.70 if seated else .85
	var aim:=clampf(atan2(local_view.x,local_view.z),-mx,mx)
	var read_angle:=.097 if activity=="key" and typing else .312 if seated else .064
	var sway:=.047*sin(.81*clock)+.023*sin(2.17*clock)
	model.face_yaw=lerpf(model.face_yaw,lerpf(sway+idle_bias+partner,aim,focus),1.-exp(-step*7.17))
	model.face_pitch=lerpf(model.face_pitch,lerpf(read_angle+sway*.75,pitch,focus),1.-exp(-step*6.63))
	model.talking=move_toward(model.talking,1. if talking else 0.,step*6.)
	model.smiling=move_toward(model.smiling,.91 if addressed else .11,step*2.3)
	model.update_pose(step,0.,0.,true)
	head_center=model.to_global(model.bone_pos("head"))

func twist_bone(row:Array[Transform3D],i:int,pivot:Vector3,change:Basis):
	var t:=row[i]
	row[i]=Transform3D(change*t.basis,pivot+change*(t.origin-pivot))

func counter_pose(a,row:Array[Transform3D],_dt:float):
	# Quiet service gesture. Keep shoes at ground level and pivot forearms
	# about the elbow instead of sliding the whole model sideways.
	var wave:=.5+.5*sin(clock*.953)
	for suffix in ["_l","_r"]:
		var arm:int=a.ids["lowerarm"+suffix]
		var fulcrum:Vector3=row[arm].origin
		var change:=Basis(Vector3.RIGHT,-.554-.362*wave-.36*focus)
		for i in row.size():
			var bone:String=a.bones[i]
			if bone.ends_with(suffix) and (i==arm or bone.begins_with("hand") or bone.contains("_0")):
				twist_bone(row,i,fulcrum,change)

func seated_pose(a,row:Array[Transform3D],_dt:float):
	var laptop:=activity=="key"
	var idle:=activity=="study"
	var writing:bool=idle or (laptop and typing)
	var ease:=.009*sin(clock*.783)+.003*sin(clock*2.06)
	var bend:float=(.156 if laptop else .232 if idle else .121)-focus*.138+ease+idle_bias
	var glance:float=model.face_yaw*focus*.34
	var anchor:=Vector3(.007*cos(clock*.81),seat_h+.081,.006)
	var basis:=Basis(Vector3.UP,glance)*Basis(Vector3.RIGHT,bend)*Basis(Vector3.BACK,ease*.57)
	var basis_lap:=Basis(Vector3.RIGHT,.069)
	var hips:Vector3=row[a.ids.pelvis].origin
	var shift:Vector3=anchor-basis*hips
	for tag in ["pelvis","spine_01","spine_02","spine_03","clavicle_l","clavicle_r","neck_01","head"]:
		var i:int=a.ids[tag]
		var old:=row[i]
		var bone_basis:Basis=basis_lap if tag=="pelvis" else (Basis(Vector3.UP,glance) if tag=="head" else basis)
		row[i]=Transform3D(bone_basis*old.basis,basis*old.origin+shift)
	solver.joint_error=0.
	hand_error=0.
	foot_error=0.
	for k in 2:
		var sign_value:=1. if k==0 else -1.
		var f:Dictionary=solver.slots[k]
		var foot_tap:=.006*maxf(0.,sin(clock*5.4)) if k==0 else 0.
		var target:=Vector3(sign_value*(.132+idle_bias),.098+foot_tap,.368+sign_value*.046)
		var thigh:Vector3=anchor+basis_lap*(row[f.thigh].origin-hips)
		var foot:Vector3=solver.limb(row,f.thigh,f.calf,f.foot,thigh,target,Vector3(.179*sign_value,0.,1.))
		var toe:Vector3=row[f.ball].origin-row[f.foot].origin
		var tilt:=Basis(Vector3.UP,.12*sign_value)
		row[f.foot]=Transform3D(tilt*row[f.foot].basis,foot)
		row[f.ball]=Transform3D(tilt*row[f.ball].basis,foot+tilt*toe)
		foot_error=maxf(foot_error,foot.distance_to(target))
		var tap:float=maxf(.0,sin(clock*(4.82 if k==1 else 8.12)))*float(writing)*(1.-focus)
		var hand:Vector3
		if laptop and typing:
			var z:=reach+.019*sin(clock*.941+1.71*k)
			hand=Vector3(.121 if k==0 else -.206,surface_h+(.062 if k==0 else .073)+tap*.015,z-.085 if k==0 else z-.076)
		elif activity=="eat":
			hand=Vector3(.165*sign_value,surface_h+.056+ease,reach-.19+.052*sign_value)
		elif idle:
			hand=Vector3(.115*sign_value,surface_h+.052+tap*.007,reach-.134+sign_value*.035+tap*.022)
		else:
			hand=Vector3(.133*sign_value,seat_h+.202,.294)
		var shoulder:Vector3=basis*row[f.upperarm].origin+shift
		var wrist:Vector3=solver.limb(row,f.upperarm,f.lowerarm,f.hand,shoulder,hand,Vector3(sign_value*.36,-.904,-.274))
		hand_error=maxf(hand_error,wrist.distance_to(hand))
		var palm:Vector3=row[f.hand].origin
		var middle:Vector3=row[f.middle_01].origin-palm
		var outer:Vector3=row[f.index_01].origin-row[f.pinky_01].origin
		var desired:=Vector3(sign_value*(-.09 if laptop else -.47),-.148-.085*tap,1.)
		var turn:Basis=solver.orient_forward(desired,Vector3(-sign_value,0.,0.))*solver.orient_forward(middle,outer).transposed()
		row[f.hand]=Transform3D(turn*row[f.hand].basis,wrist)
		for j in f.digits:
			var joint:=row[j]
			row[j]=Transform3D(turn*joint.basis,wrist+turn*(joint.origin-palm))
		for j in 4:
			var ids:Array=f.knuckles[j]
			var push:=.23+.254*maxf(.0,sin(17.*clock+1.77*j))*float(laptop and typing)*(1.-focus)
			var curl:=Basis(Vector3.RIGHT,push)
			for n in range(1,3):twist_bone(row,ids[n],row[ids[0]].origin,curl)
