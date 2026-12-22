extends CharacterBody3D
const Student=preload("res://avatar.gd")
const Steps=[
	preload("res://data/audio/step01.ogg"),preload("res://data/audio/step02.ogg"),
	preload("res://data/audio/step03.ogg"),preload("res://data/audio/step04.ogg"),
	preload("res://data/audio/step05.ogg"),preload("res://data/audio/step06.ogg")]
const Exert=preload("res://data/audio/exertion.wav")
var player_id:=1
var avatar:=Student.new()
var shape:=CollisionShape3D.new()
var track:Node
var view:Camera3D
var feet:Array[AudioStreamPlayer]=[]
var breath:=AudioStreamPlayer.new()
var breath_cycle:=0.
var step_count:=0
var stride_phase:=0.
var yaw:float=-.103
var pitch:float=-.084
var first:=true
var lens:=66.
var bob:=.86
var look_gain:=.00213
var stamina:=100.
var health:=100.
var effort:=0.
var walking:=0.
var exhausted:=false
var running:=false
var clock:=0.
var speed:=0.
var planted:=false
var fall:=0.
var jump_window:=0.
var jump_buffer:=0.
var was_grounded:=false
var old_phase:=0.
var old_elevation:=0.
var old_clock:=0.
var old_walking:=0.
var old_shock:=0.
var land_shock:=0.
var vertical:=0.
var behind:=3.54
var transiting:=false
var previous:=Vector3.ZERO
var walk_meters:=0.
var recovery:=Vector3.ZERO
var seated:=false
var damage_cooldown:=0.
var active:=false
var tick_count:=0
var last_step_kind:=0
var in_air:=0.
var riding:Node3D
signal injured(amount:float)
signal footfall(key:int)

func setup(ground:Node,camera:Camera3D,mobile:bool) -> void:
	track=ground
	view=camera
	collision_layer=8
	collision_mask=1|2|4|16
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.294
	capsule.height=1.741
	shape.shape=capsule
	shape.position=Vector3(0.,.874,0.)
	add_child(shape)
	add_child(avatar)
	avatar.dress("lin",true,mobile)
	floor_snap_length=.256
	floor_stop_on_slope=true
	floor_max_angle=deg_to_rad(43.)
	floor_constant_speed=false
	safe_margin=.004
	for i in 3:
		var s:=AudioStreamPlayer.new()
		add_child(s)
		feet.append(s)
	add_child(breath)
	breath.stream=Exert
	breath.volume_db=-60.

func place(where:Vector3,heading:float) ->void:
	global_position=where
	previous=where
	recovery=where
	vertical=where.y
	yaw=heading
	avatar.rotation.y=yaw
	velocity=Vector3.ZERO
	behind=3.54
	land_shock=0.
	old_phase=avatar.phase
	old_elevation=where.y
	old_clock=clock
	old_walking=walking
	old_shock=0.
	reset_physics_interpolation()

func forward()->Vector3:
	return Vector3(sin(yaw),0.,cos(yaw))

func look(delta:Vector2,touch:=false)->void:
	var scale_value:=look_gain*(1.66 if touch else 1.)
	yaw=wrapf(yaw-delta.x*scale_value,-PI,PI)
	pitch=clampf(pitch-delta.y*scale_value,deg_to_rad(-84. if first else -63.),deg_to_rad(78. if first else 53.))

func damage(value:float) -> void:
	if value<=.1 or damage_cooldown>0.:return
	var amount:=minf(health,value)
	health=maxf(0.,health-amount)
	damage_cooldown=.7
	injured.emit(amount)

func step_up(dt:float) ->void:
	var go:=Vector3(velocity.x,0.,velocity.z)*dt
	if not is_on_floor() or velocity.y>.1 or go.length()<.001:return
	var hit:=KinematicCollision3D.new()
	if not test_move(global_transform,go,hit):return
	if hit.get_normal().y>cos(floor_max_angle):return
	var lift:=Vector3.UP*.205
	if test_move(global_transform,lift):return
	var higher:=global_transform.translated(lift)
	if test_move(higher,go):return
	var next:=higher.translated(go)
	if not test_move(next,-lift-Vector3.UP*.054,hit):return
	var rise:=.205+hit.get_travel().y
	# A rounded capsule can contact the lip before the centre reaches the tread.
	# Probe the leading toe only when the sweep stopped on an unwalkable edge.
	if hit.get_normal().y<.735 or rise<.012:
		var toe:=global_position+go+go.normalized()*.295+lift
		var tread:Dictionary=track.ray(toe,toe-Vector3.UP*.236,3)
		if tread.is_empty() or tread.normal.y<.735:return
		rise=tread.position.y-global_position.y
	if rise>.012 and rise<.204:position.y+=rise+.004

func tick(dt:float,cmd:Dictionary)->void:
	old_clock=clock
	old_phase=avatar.phase
	old_elevation=vertical
	old_walking=walking
	old_shock=land_shock
	tick_count+=1
	clock+=dt
	damage_cooldown=maxf(0.,damage_cooldown-dt)
	if seated or is_instance_valid(riding):return
	var before_body:=global_position
	var axes:Vector2=cmd.get("move",Vector2.ZERO)
	axes=axes.limit_length()
	if stamina<.4:exhausted=true
	if stamina>23.:exhausted=false
	running=cmd.get("run",false) and axes.length()>.04 and not exhausted and axes.y>-.4
	var requested_speed:=3.82 if running else (1.16 if cmd.get("slow",false) else 1.57)
	if axes.y<-.16:requested_speed*=.77
	if health<36.:requested_speed*=.77
	var want:Vector3=Basis(Vector3.UP,yaw)*Vector3(-axes.x,0.,axes.y)*requested_speed
	var accel:=12.6 if want.length()>.01 else 16.45
	var vel:=Vector3(velocity.x,0.,velocity.z).move_toward(want,accel*dt*(1. if is_on_floor() else .29))
	velocity.x=vel.x
	velocity.z=vel.z
	if is_on_floor():jump_window=.083
	else:jump_window=maxf(0.,jump_window-dt)
	if cmd.get("jump",false):jump_buffer=.135
	else:jump_buffer=maxf(0.,jump_buffer-dt)
	if jump_buffer>0. and jump_window>0. and stamina>9.:
		velocity.y=3.38
		jump_buffer=0.
		jump_window=0.
		stamina-=7.6
	else:
		if not is_on_floor():velocity.y-=9.81*dt
		elif velocity.y<0.:velocity.y=-.03
	# The short east stair has a steep final half-flight.
	floor_max_angle=deg_to_rad(48.) if position.z>625. and position.z<633. and absf(position.x+49.8)<5.12 else deg_to_rad(43.)
	step_up(dt)
	fall=minf(fall,velocity.y)
	move_and_slide()
	if track.district.surface(position.x,position.z)==20:
		global_position=before_body
		velocity=Vector3.ZERO
	if global_position.y < -5.:
		place(recovery+Vector3.UP*.06,yaw)
	planted=is_on_floor()
	if planted:
		if not was_grounded and fall< -1.94:
			land_shock=minf(.105,-.016*fall)
			if fall< -5.6:damage(pow(-fall-5.5,1.5)*4.25)
			step_sound(true)
		fall=0.
		in_air=0.
		if tick_count%60==0:recovery=global_position
	else:
		in_air+=dt
	was_grounded=planted
	var delta:=global_position-before_body
	var ds:=Vector2(delta.x,delta.z).length()
	speed=minf(ds/dt,5.)
	if planted:walk_meters+=ds
	var reverse:=first and axes.y<-.25
	var goal:=yaw if first else avatar.rotation.y
	if speed>.18:
		var a:=atan2(delta.x,delta.z)
		if reverse:a+=PI
		goal=yaw+clampf(angle_difference(yaw,a),-1.16,1.16) if first else a
	avatar.rotation.y=lerp_angle(avatar.rotation.y,goal,1.-exp(-17.*dt))
	avatar.face_yaw=clampf(angle_difference(avatar.rotation.y,yaw),-.62,.62) if first else 0.
	avatar.face_pitch=clampf(-pitch*.46,-.44,.41) if first else 0.
	avatar.update_pose(dt,ds,speed,planted,reverse)
	if planted and avatar.contact>=0:step_sound()
	running=running and speed>1.84
	stamina=clampf(stamina+dt*(-3.85 if running else (4.6 if speed>.21 else 6.55)),0.,100.)
	effort=move_toward(effort,1. if running else clampf((100.-stamina)*.0047,0.,.56),dt*(.26 if running else .112))
	walking=move_toward(walking,clampf(speed/1.3,0.,1.) if planted else 0.,dt*6.)
	land_shock=move_toward(land_shock,0.,dt*.38)
	vertical=lerpf(vertical,position.y,1.-exp(-dt*(22. if planted else 32.)))
	breathe(dt)
	previous=global_position

func step_sound(land:=false)->void:
	var s:=feet[step_count%feet.size()]
	last_step_kind=track.district.surface(position.x,position.z)
	var soft:bool=last_step_kind==80
	s.stream=Steps[(step_count*5+int(clock*1.39))%Steps.size()]
	s.volume_db=(-15. if speed<1.8 else -10.)+(-4. if soft else 0.)+(2.6 if land else 0.)
	s.pitch_scale=.89+minf(.16,speed*.048)+.033*sin(clock*16.)-(.076 if soft else 0.)
	s.play()
	step_count+=1
	footfall.emit(step_count)

func breathe(dt:float) ->void:
	breath_cycle-=dt
	breath.volume_db=linear_to_db(maxf(.0001,smoothstep(.12,.75,effort)*(.122+.106*effort)))
	if effort>.13 and not breath.playing and breath_cycle<=0.:
		breath.pitch_scale=.90+.135*effort+.028*sin(clock)
		breath.play()
		breath_cycle=3.17/breath.pitch_scale+(.13 if running else .56)
	elif effort<.085 and breath.playing:breath.stop()

func camera_tick(dt:float)->void:
	if not active or is_instance_valid(riding):return
	var direction:=Basis.from_euler(Vector3(pitch,yaw+PI,0.))
	var look_dir:Vector3=-direction.z
	var front:=forward()
	var axis:=Vector3(front.z,0.,-front.x)
	# Match the displayed body at high refresh rates; mouse rotation still samples each drawn frame.
	var f:=Engine.get_physics_interpolation_fraction() if not Engine.is_in_physics_frame() else 1.
	var here:=get_global_transform_interpolated().origin if f<1. else global_position
	if here.distance_squared_to(global_position)>1.1:here=global_position
	var a:=lerp_angle(old_phase*TAU,avatar.phase*TAU,f)
	var stride:=lerpf(old_walking,walking,f)*bob
	var run:=smoothstep(1.64,3.58,speed)
	var down:=smoothstep(.31,1.45,-pitch)
	var z0:=avatar.eye.z-.018+down*.146
	var stable_y:=lerpf(here.y,lerpf(old_elevation,vertical,f),.79)
	var breath_osc:=sin(lerpf(old_clock,clock,f)*(2.3+effort*1.25))
	var side:float=cos(a-.5)*lerpf(.014,.028,run)*stride
	var rise:float=-cos(2.*a-.52)*lerpf(.011,.036,run)*stride
	var eye:=Vector3(here.x,stable_y+avatar.eye.y-.017-down*.065,here.z)
	eye.y+=rise+breath_osc*(.0021+.005*effort)*bob-lerpf(old_shock,land_shock,f)*bob
	view.set_cull_mask_value(2,not first)
	view.near=.043 if first else .098
	if first:
		view.fov=lens
		var goal:=eye+front*z0+axis*side
		var hit:Dictionary=track.ray(eye,goal+front*.09,6)
		if not hit.is_empty():goal=hit.position-front*.09
		view.global_position=goal
		view.global_basis=direction*Basis(Vector3.BACK,side*.199)
	else:
		view.fov=clampf(lens-7.,48.,76.)
		var target:=Vector3(here.x,stable_y+1.365,here.z)
		var offset:Vector3=-look_dir*3.68+Vector3.UP*.32+direction.x*.46
		var distance:=offset.length()
		for test in [Vector3.ZERO,direction.x*.19,-direction.x*.19,Vector3.UP*.16]:
			var hit:Dictionary=track.ray(target+test,target+test+offset,6)
			if not hit.is_empty():distance=minf(distance,maxf(.27,(target+test).distance_to(hit.position)-.22))
		behind=distance if distance<behind else lerpf(behind,distance,1.-exp(-dt*9.2))
		view.global_position=target+offset.normalized()*behind
		view.global_basis=direction
		view.set_cull_mask_value(2,behind>.64)

func snapshot()->Dictionary:
	return {"id":player_id,"tick":tick_count,"at":[position.x,position.y,position.z],"yaw":yaw,"pitch":pitch,"hp":health,"stamina":stamina,"walk":walk_meters}
