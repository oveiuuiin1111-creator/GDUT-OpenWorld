extends CharacterBody3D
## Road vehicle with a swept chassis, independent wheel heights, damped steering, rolling
## resistance and a friction-limited single track model. The artwork faces local +Z.
const Model=preload("res://machine.gd")
const Driver=preload("res://seat.gd")
var fleet
var ground
var shell:=Model.new()
var wheel_pose:=Driver.new()
var hull:=CollisionShape3D.new()
var kind:=""
var key:=""
var holder_id:=""
var car:=false
var pedal:=false
var driving:=false
var auto:=false
var moving:=false
var rider
var active_driver
var spacing:=0.
var span:=0.
var yaw:=0.
var speed:=0.
var vel:=Vector3.ZERO
var slip:=.0
var steer:=.0
var pitch:=.0
var lean:=.0
var chassis_pitch:=.0
var chassis_roll:=.0
var position_error:=Vector4.ZERO
var throttle:=0.
var last_horn:=0.
var brakes:=false
var stop_time:=0.
var odometer:=0.
var condition:=100.
var reverse_hold:=0.
var shock:=0.
var cooldown:=0.
var reframe:=0.
var view_range:=5.
var old_yaw:=0.
var old_pitch:=0.
var camera_heading:=0.
var side_tilt:=0.
var track_slope:=0.
var power:=false
var pilot_clock:=0.
var pilot_path:Array=[]
var destination:=0
var pilot_speed:=5.
var alert_pilot:=false
var night:=false

func setup(world,k:String,ident:String,holder:String,point:Vector3,angle:float,paint:Color):
	fleet=world
	ground=fleet.app.physics
	kind=k
	key=ident
	holder_id=holder
	car=k=="car"
	pedal=k=="bicycle"
	spacing=2.70 if car else 1.096 if pedal else 1.333
	span=1.53 if car else 0.
	motion_mode=MOTION_MODE_FLOATING
	collision_layer=4
	collision_mask=2|4
	safe_margin=.012
	var box:=BoxShape3D.new()
	box.size=Vector3(1.753,1.254,4.271) if car else Vector3(.476 if pedal else .554,.821,1.735)
	hull.position.y=.862 if car else .657
	hull.shape=box
	add_child(hull)
	add_child(shell)
	shell.setup(k,paint)
	at(point,angle)

func at(point:Vector3,angle:float)->void:
	position=point
	yaw=angle
	rotation.y=angle
	speed=0.
	steer=0.
	slip=0.
	throttle=0.
	vel=Vector3.ZERO
	pitch=0.
	lean=0.
	chassis_pitch=0.
	chassis_roll=0.
	shock=0.
	reverse_hold=0.
	suspension(.016,0.,0.,true)
	camera_heading=angle
	shell.adjust(0.,0.,false,0.,position_error)
	reset_physics_interpolation()

func load_driver(person)->void:
	rider=person
	driving=true
	auto=false
	person.riding=self
	person.shape.disabled=true
	person.velocity=Vector3.ZERO
	person.avatar.position=Vector3.ZERO
	person.yaw=yaw
	person.pitch=default_pitch()
	person.in_air=0.
	person.fall=0.
	person.avatar.amount=0.
	person.breath.stop()
	person.effort=0.
	person.speed=speed
	camera_heading=yaw
	old_yaw=yaw
	old_pitch=person.pitch
	reframe=.0
	view_range=5.65 if car else 3.7
	wheel_pose.prepare(person.avatar,shell)
	seat_tick(.016)
	person.reset_physics_interpolation()
	reset_physics_interpolation()
	view(.016)

func default_pitch()->float:
	if not rider.first:return -.179
	return -.223 if car else -.355

func unload_driver(where:Vector3)->void:
	var w=rider
	rider=null
	w.riding=null
	w.avatar.override_pose=Callable()
	w.avatar.basis=Basis.IDENTITY
	w.avatar.position=Vector3.ZERO
	w.avatar.update_pose(.03,0.,0.)
	w.shape.disabled=false
	w.speed=0.
	w.effort=0.
	w.walking=0.
	w.place(where,yaw)
	w.pitch=-.106
	w.velocity=Vector3.ZERO
	w.land_shock=0.
	w.was_grounded=false
	driving=false
	speed=0.
	vel=Vector3.ZERO
	throttle=0.
	steer=0.
	shell.lens(false,false,night)
	lean=0.
	suspension(.016,0.,0.,true)
	shell.adjust(0.,0.,false,0.,position_error)

func forward()->Vector3:return Vector3(sin(yaw),0.,cos(yaw))
func left()->Vector3:return Vector3(cos(yaw),0.,-sin(yaw))
func wheel_y(pt:Vector3)->float:
	var h:float=ground.district.drive_surface(pt.x,pt.z,position.y)
	var fixed:Dictionary=ground.ray(Vector3(pt.x,h+.195,pt.z),Vector3(pt.x,h-.012,pt.z),2)
	if not fixed.is_empty() and fixed.normal.y>.71:h=maxf(h,fixed.position.y)
	return h

func suspension(dt:float,ax:float,ay:float,snap:=false)->void:
	var f:=forward()*spacing*.5
	var l:=left()*span*.5
	var lf:=wheel_y(position+f+l)
	var lr:=wheel_y(position-f+l)
	var rf:=wheel_y(position+f-l) if car else lf
	var rr:=wheel_y(position-f-l) if car else lr
	var h:float=(lf+lr+rf+rr)*.25
	if absf(h-position.y)>.036 and not snap:h=move_toward(position.y,h,dt*5.)
	position.y=h
	track_slope=.5*(lf+rf-lr-rr)/spacing
	side_tilt=atan(.5*(lf+lr-rf-rr)/span) if car else .0
	var target_pitch:float=-atan(track_slope)
	var response:=1. if snap else 1.-exp(-dt*15.7)
	pitch=lerpf(pitch,target_pitch,response)
	lean=lerpf(lean,side_tilt if car else clampf(-atan(ay/9.81),-.59,.59),response*.88 if not snap else 1.)
	chassis_pitch=lerpf(chassis_pitch,(.0054 if car else .0071)*ax,response*.48)
	chassis_roll=lerpf(chassis_roll,.009*ay if car else 0.,response*.41)
	shell.position=Vector3(0.,.003 if car else .0,0.)
	shell.basis=Basis(Vector3.RIGHT,pitch-chassis_pitch)*Basis(Vector3.BACK,lean+chassis_roll)
	hull.rotation.x=pitch
	position_error=Vector4.ZERO
	if car:
		var z:=sin(pitch-chassis_pitch)*spacing*.5
		var x:=sin(lean+chassis_roll)*span*.5
		position_error=Vector4(lf-h-x+z,lr-h-x-z,rf-h+x+z,rr-h+x-z).clamp(Vector4.ONE*-.153,Vector4.ONE*.153)

func simulate(dt:float,cmd:Dictionary,weather:float)->void:
	var offset:Vector2=cmd.move
	cooldown=maxf(0.,cooldown-dt)
	last_horn=maxf(0.,last_horn-dt)
	shock=move_toward(shock,0.,dt*1.36)
	night=fleet.app.time>18.81 or fleet.app.time<6.44
	var step:float=offset.y
	var alpha:=absf(speed)
	var turn_ratio:=.578 if car else .553
	var friction:float=lerpf(8.29 if car else 6.03,4.39 if car else 3.74,weather)
	var turn_max:=minf(turn_ratio,atan(spacing*(friction*1.34)/maxf(4.,speed*speed)))
	var desired:float=-offset.x*turn_max
	var easing:=1.43 if car else 2.21
	steer=move_toward(steer,desired,dt*easing*(1.17 if absf(desired)<absf(steer) else 1.))
	var limit:=24.5 if car else 7.67 if pedal else 10.54
	if pedal and driving:
		if cmd.run and rider.stamina>3.:limit=10.2
		elif rider.stamina<6.:limit=5.24
	limit*=clampf(.26+condition*.014,.26,1.)
	if step<-.1 and speed<.05:reverse_hold+=dt
	else:reverse_hold=0.
	brakes=cmd.brake or (speed>.04 and step<-.05) or (speed<-.04 and step>.05)
	var backing:=reverse_hold>.27
	if condition<=1.:step=0.
	if step<-.05 and not backing:step=0.
	throttle=move_toward(throttle,step if not brakes else .0,dt*(2.36 if car else 3.18))
	var old:=speed
	var a:=4.23 if car else 2.34 if pedal else 2.99
	if pedal and cmd.run:a=3.12
	if throttle<0.:a=1.29 if car else .95
	var target:float=limit if throttle>=0. else 4.2 if car else 1.6
	var slope:float=-9.81*track_slope
	var drag:float=(.16 if car else .091)+alpha*alpha*(.00206 if car else .0078)
	var drive:float=a*(1.-minf(1.,pow(alpha/target,1.88)))*throttle
	var motor:=drive+slope
	if brakes:
		speed=move_toward(speed,0.,dt*(friction*(1. if cmd.brake else .856)+drag))
	else:
		if alpha>.1 or absf(throttle)>.02 or absf(slope)>.911:speed+=motor*dt
		speed=move_toward(speed,0.,dt*drag)
		if absf(speed)<.064 and absf(step)<.01:speed=.0
	speed=clampf(speed,-maxf(1.69,4.6 if car else 1.69),limit*1.07)
	power=absf(throttle)>.04 and not brakes
	var accel:float=(speed-old)/dt
	var curvature:=tan(steer)/spacing
	var grip:=maxf(.94,sqrt(maxf(0.,friction*friction-minf(friction,absf(accel))**2)))
	var ay:=clampf(curvature*speed*speed,-grip,grip)
	var yaw_rate:float=ay/speed if absf(speed)>.024 else .0
	var beta:=atan(.5*spacing*curvature)*minf(1.,alpha*1.35)
	slip=lerpf(slip,beta,1.-exp(-dt*(16. if car else 23.)))
	var old_angle:=yaw
	yaw=wrapf(yaw+yaw_rate*dt,-PI,PI)
	rotation.y=yaw
	var v:=Vector3(sin(yaw+slip),0.,cos(yaw+slip))*speed
	vel=vel.move_toward(v,dt*maxf(8.,friction*1.5))
	if alpha<.39:vel=v
	var before:=position
	var next:=before+vel*dt
	if ground.district.surface(next.x,next.z)==20 or (kind=="scooter" and fleet.on_campus(next,yaw)):
		if driving and cooldown<=0.:fleet.limit_warning(kind=="scooter")
		cooldown=2.
		speed=0.
		throttle=0.
		vel=Vector3.ZERO
		yaw=old_angle
		rotation.y=yaw
	if vel.length_squared()>.00001:
		var contact:=move_and_collide(vel*dt,false,.006)
		if contact!=null:
			var normal:=contact.get_normal()
			normal.y=0.
			normal=normal.normalized()
			var impact:=maxf(.0,-normal.dot(vel))
			if impact>.68 and cooldown<=0.:hurt(contact.get_position(),impact,contact.get_collider())
			var remainder:=contact.get_remainder().slide(normal)
			if remainder.length()>.002:move_and_collide(remainder,false,.006)
			vel=(vel.slide(normal)*.86)+normal*minf(1.72,impact*.12)
			speed=vel.dot(forward())
			if impact>2.:throttle=0.
			yaw=old_angle
			rotation.y=yaw
	var dist:=Vector2(position.x-before.x,position.z-before.z).length()
	var ds:=dist*signf(old if old!=0. else speed)
	odometer+=dist
	moving=dist>.0002
	if not moving:stop_time+=dt
	else:stop_time=0.
	suspension(dt,accel,ay)
	shell.adjust(ds,steer,power,speed,position_error)
	shell.lens(brakes,speed<-.16,night)
	if driving:
		if cmd.horn and last_horn<=0.:
			last_horn=.84
			fleet.sound("bell" if pedal else "horn",position)
		seat_tick(dt)

func hurt(where:Vector3,impact:float,other:Object)->void:
	cooldown=.62
	var p:=to_local(where)
	var amount:=clampf(pow(impact,1.53)*.86,0.,72.)
	condition=maxf(0.,condition-amount)
	shock=minf(1.,impact*.106)
	if car:
		var dents:=shell.dents
		var panel:=0 if p.z>1.25 else 1 if p.z< -1.25 else 2 if p.x>0. else 3
		dents[panel]=minf(1.,dents[panel]+amount*.023)
		shell.bend(dents)
	if driving and impact>2.55:
		rider.damage(maxf(0.,pow(impact-2.55,1.54)*(.71 if car else 1.72)))
	if is_instance_valid(other) and other.has_method("receive_bump"):
		other.receive_bump(where,impact)
	fleet.crash(self,where,impact,is_instance_valid(other))

func receive_bump(point:Vector3,force:float):
	if cooldown<=0.:hurt(point,force*.68,null)
	if auto:speed=0.;stop_time=2.

func seat_tick(dt:float):
	if not driving:return
	var w=rider
	w.global_position=position
	w.avatar.global_basis=shell.global_basis
	w.avatar.global_position=shell.global_position
	w.speed=speed
	w.walking=0.
	w.running=false
	w.avatar.update_pose(dt,0.,0.)
	if pedal:
		var load_factor:float=(.62 if speed<6. else 1.48) if power else -1.46
		w.stamina=clampf(w.stamina-dt*load_factor,0.,100.)
		w.effort=move_toward(w.effort,clampf(speed*.058,.01,.65),dt*.21)
		w.breathe(dt)
	else:w.stamina=minf(100.,w.stamina+dt*3.)

func view(dt:float)->void:
	if not driving:return
	var w=rider
	var cam:Camera3D=w.view
	if not is_equal_approx(old_yaw,w.yaw) or not is_equal_approx(old_pitch,w.pitch):
		reframe=1.52
	reframe=maxf(0.,reframe-dt)
	var auto_center:float=(1.-exp(-dt*5.8)) if reframe<=0. and absf(speed)>.68 else 0.
	var drawn:=get_global_transform_interpolated() if not Engine.is_in_physics_frame() else global_transform
	if drawn.origin.distance_squared_to(position)>1.44:drawn=global_transform
	var display_yaw:=atan2(drawn.basis.z.x,drawn.basis.z.z)
	var angle_diff:float=angle_difference(camera_heading,display_yaw)
	camera_heading=display_yaw
	w.yaw=wrapf(w.yaw+angle_diff,-PI,PI)
	w.yaw=lerp_angle(w.yaw,display_yaw,auto_center)
	w.pitch=lerpf(w.pitch,default_pitch(),auto_center*.42)
	old_yaw=w.yaw
	old_pitch=w.pitch
	cam.set_cull_mask_value(2,not w.first)
	var shake:float=shock*float(w.bob)*sin(w.clock*75.)*.058
	if w.first:
		var eye:Vector3=wheel_pose.eye+Vector3(0.,-.032,-.048 if car else -.092)
		var target:Vector3=shell.get_global_transform_interpolated()*eye if not Engine.is_in_physics_frame() else shell.to_global(eye)
		var horizon:float=pitch-chassis_pitch
		var pitch_value:float=w.pitch-horizon*.85
		cam.near=.029
		cam.position=target+Vector3.UP*shake
		cam.fov=clampf(w.lens+(6. if car else 17.)+minf(absf(speed)*.126,3.),56.,91.)
		cam.basis=Basis.from_euler(Vector3(pitch_value,w.yaw+PI,0.))*Basis(Vector3.BACK,-lean*.26-chassis_roll*.41)
	else:
		var dir:=Basis.from_euler(Vector3(w.pitch,w.yaw+PI,0.))
		var anchor:=drawn.origin+Vector3.UP*(1.14 if car else 1.248)
		var arm:Vector3=dir.z*(5.89 if car else 3.84)+Vector3.UP*(.61 if car else .31)
		var desired:=arm.length()
		var ignored:Array[RID]=[get_rid()]
		for v in [Vector3.ZERO,dir.x*.28,-dir.x*.28]:
			var hit:Dictionary=ground.ray(anchor+v,anchor+v+arm,6,ignored)
			if not hit.is_empty():desired=minf(desired,maxf(.51,(anchor+v).distance_to(hit.position)-.2))
		view_range=desired if desired<view_range else lerpf(view_range,desired,1.-exp(-dt*7.4))
		cam.near=.112
		cam.position=anchor+arm.normalized()*view_range+Vector3.UP*shake
		cam.basis=dir
		cam.fov=clampf(w.lens-7.+absf(speed)*.236,52.,76.)
