extends RefCounted
## Shared street routes. A distant student follows an arclength timetable
## without a skeleton or rigid-body step. Nearby students use live floor
## contact, joint animation, conversations and the existing event system.
const Bike=preload("res://machine.gd")
const Rider=preload("res://seat.gd")
var lengths:=PackedFloat32Array([0.])
var travel_length:=0.
var bounds:=Rect2()
var opening:=0.
var closing:=24.
var home_floor:=0.
var cycling:=false
var pin:=0
var seed_value:=0
var street:=""
var active:=false
var phase:=0.
var shift:=0.
var retry:=-1.
var chassis
var seat
var last_heading:=0.
var ground_angle:=0.
var desired_angle:=0.
var desired_y:=0.
var roll:=0.
var pending_floor:=0.
var first:=true
var visit_clock:=-1.
var crossing_hold:=0.
var yielded:=0

func setup(p,d:Array):
	home_floor=d[7]
	cycling=d[8]
	opening=d[9]
	closing=d[10]
	pin=d[11]
	seed_value=d[12]
	street=d[13]
	bounds=Rect2(Vector2(p.home.x,p.home.z),Vector2.ZERO)
	for i in range(1,p.path.size()):
		var pt:Vector3=p.path[i]
		travel_length+=pt.distance_to(p.path[i-1])
		lengths.append(travel_length)
		bounds=bounds.expand(Vector2(pt.x,pt.z))
	bounds=bounds.grow(73. if not p.app.mobile else 51.)
	phase=(float(seed_value%9773)/9773.)*travel_length*2.
	shift=(seed_value%113)*.007
	reset(p)
func ground(p,x:float,z:float)->float:
	if home_floor>0.:return home_floor
	return p.app.land.height(x,z)
func reset(p):
	active=false
	p.visible=false
	p.body.disabled=true
	p.velocity=Vector3.ZERO
	p.segment=1
	p.wait=0.
	p.talk=0.
	p.attention=0.
	p.current=1
	p.free_since=0.
	p.smile=0.
	p.stuck_time=0.
	p.step_length=0.
	p.pose_time=.0
	p.pose_distance=.0
	retry=-1.
	visit_clock=-1.
	crossing_hold=0.
	p.position=p.home+Vector3.UP*(ground(p,p.home.x,p.home.z)+.046)
	if chassis:
		chassis.visible=false
		seat.support=0.

func stage(p,clock:float)->bool:
	var distance:=fposmod(clock*p.pace+phase,2.*travel_length)
	var reverse:=distance>travel_length
	if reverse:distance=2.*travel_length-distance
	var n:=clampi(lengths.bsearch(distance),1,lengths.size()-1)
	var weight:=(distance-lengths[n-1])/maxf(.001,lengths[n]-lengths[n-1])
	var v:Vector3=p.path[n-1].lerp(p.path[n],weight)
	var player:Vector3=p.app.player.position
	var radius:=47. if p.app.mobile else 66.
	if Vector2(v.x-player.x,v.z-player.z).length_squared()>radius*radius:return false
	v.y=ground(p,v.x,v.z)
	if home_floor==0.:
		var f:Vector3=p.app.physics.floor_point(v.x,v.z,v.y+.54)
		if absf(f.y-v.y)<.49:v.y=f.y
	if absf(v.y-player.y)>6.1:return false
	# Never materialise a new person on top of the player or a driven vehicle.
	if v.distance_squared_to(player)<(19. if p.app.driving() else 3.8):return false
	p.position=v+Vector3.UP*.033
	p.segment=-1 if reverse else 1
	p.current=n-1 if reverse else n
	p.velocity=Vector3.ZERO
	var dir:Vector3=p.path[n]-p.path[n-1]
	p.yaw=atan2(dir.x,dir.z)+(PI if reverse else 0.)
	p.timer=fposmod(phase+clock,679.)
	p.wait=.0
	p.pose_time=.0
	p.pose_distance=.0
	p.stuck_time=.0
	p.free_since=.0
	p.reset_physics_interpolation()
	last_heading=p.yaw
	desired_angle=0.
	ground_angle=0.
	active=true
	first=true
	retry=-1.
	visit_clock=clock
	return true

func available(p,clock:float,can_add:bool)->bool:
	var game=p.app
	var pos:Vector3=game.player.position
	var hour:float=game.time
	var open:bool=hour>=opening and hour<closing
	if active:
		if p.invited:return true
		var d:float=p.position.distance_squared_to(pos)
		var far:=54. if game.mobile else 73.
		if d<far*far and absf(pos.y-p.position.y)<7.95:
			if open or d<225. or p.down>0. or p.attention>0.:return true
			if d<900. and not game.camera.is_position_behind(p.position):return true
		reset(p)
		retry=clock+.81
		return false
	if not open or clock<retry or not can_add:return false
	if not bounds.has_point(Vector2(pos.x,pos.z)):
		retry=clock+.44+shift
		return false
	if not stage(p,clock):
		retry=clock+.21+.41*shift
		return false
	return true

func equip(p):
	if not cycling:return
	if not chassis:
		chassis=Bike.new()
		p.add_child(chassis)
		chassis.setup("bicycle",Color.from_hsv(fposmod(p.hue.h+.147,1.),.69,.72))
		seat=Rider.new()
		seat.prepare(p.model,chassis)
		p.model.override_pose=Callable(self,"pedal_pose").bind(p)
		p.model.scale=Vector3.ONE
	chassis.visible=true
	chassis.rotation.y=p.yaw
	pending_floor=0.
	seat.support=0.

func cooldown(p)->float:
	if (p.current==1 and p.segment==1) or (p.current==p.path.size()-2 and p.segment==-1):
		return (.48 if cycling else 1.63)+(.56 if cycling else 1.78)*(.5+.5*sin(p.timer+phase))
	return .0

func crossing(p,rate:float,target:Vector3,dt:float)->float:
	# Evaluate the current velocity of the player's vehicle against a short
	# prediction of our own route. Only wait on the approach side. Stopping
	# someone already in the road would trap them in moving traffic.
	crossing_hold=maxf(0.,crossing_hold-dt)
	var vehicle=p.app.player.riding
	if vehicle==null or p.fear>0. or p.down>0. or p.invited:return rate
	var diff:Vector3=p.position-vehicle.position
	if absf(diff.y)>1.53 or diff.length_squared()>1704.:return rate
	var path:Vector3=target-p.position
	path.y=0.
	if path.length_squared()<.085:return rate
	var speed:float=absf(vehicle.speed)
	if speed<1.02:return rate
	var ahead:Vector3=vehicle.forward()*signf(vehicle.speed)
	var right:=Vector3(ahead.z,0.,-ahead.x)
	var to:=path.normalized()
	var crossing_rate:=to.dot(right)*rate
	var side:=right.dot(diff)
	var front:=ahead.dot(diff)
	var clear:=1.48 if vehicle.car else .856
	if cycling:clear+=.46
	var until:float=maxf(0.,front)/maxf(1.,speed-rate*to.dot(ahead))
	var span:float=2.49 if vehicle.car else 1.18
	var towards:bool=side*crossing_rate<-.21
	if front>-.55 and until<2.54 and towards and absf(side)>clear-.137:
		var enter:float=(absf(side)-clear)/maxf(.08,absf(crossing_rate))
		var out:float=enter+(2.*clear)/maxf(.08,absf(crossing_rate))
		var buffer:=.26+span/speed
		if enter<until+buffer and out>until-buffer and absf(side)<clear+3.2:
			if crossing_hold<=0.:yielded+=1
			crossing_hold=.41
	if crossing_hold>.0:
		var margin:=absf(side)-clear-.29
		return minf(rate,maxf(0.,margin*1.53))
	return rate

func pace(p,distance:float,rate:float,target:Vector3,dt:float)->float:
	var actual:=rate
	var fwd:=Vector3(sin(p.yaw),0.,cos(p.yaw))
	var to_player:Vector3=p.app.player.position-p.position
	var close:=distance<5.31 and absf(to_player.y)<1.37
	if close and to_player.dot(fwd)>.3 and not p.invited:
		var lateral:=absf(to_player.x*fwd.z-to_player.z*fwd.x)
		if lateral<(.78 if not p.app.driving() else 1.14):
			var gap:=2.32 if cycling else 1.37
			actual=minf(actual,maxf(0.,(distance-gap)*1.47))
	if cycling:
		var to:Vector3=target-p.position
		if to.x*to.x+to.z*to.z>.07:
			var diff:=absf(angle_difference(p.yaw,atan2(to.x,to.z)))
			actual*=1.-smoothstep(.314,1.662,diff)*.976
			if diff>1.4:actual=0.
		var wet:float=p.app.land.wet
		actual*=1.-.17*wet
		if p.fear>0. or p.react>0.:actual=minf(actual,1.39)
		if p.down>0.:actual=0.
	if p.app.driving() and distance<42.:actual=crossing(p,actual,target,dt)
	elif crossing_hold>0.:crossing_hold=0.
	return actual

func pedal_pose(model,row:Array[Transform3D],dt:float,p):
	if p.down<=0. and p.shock<.18:seat.ride(model,row,dt)
	else:p.gesture(model,row,dt)

func roll_bike(p,dist:float,speed:float,dt:float):
	if not cycling or not chassis:return
	var spin:=angle_difference(last_heading,p.yaw)
	last_heading=p.yaw
	var yaw_rate:=clampf(spin/maxf(.002,dt),-2.43,2.43)
	var turn:=clampf(atan(yaw_rate*1.096/maxf(speed,1.4)),-.425,.425)
	var tip:=clampf(-yaw_rate*speed*.087,-.267,.267)
	var near:bool=p.position.distance_squared_to(p.app.player.position)<310.
	pending_floor-=dt
	if first or pending_floor<=0.:
		pending_floor=.042 if near else .17
		var head:=Vector3(sin(p.yaw),0.,cos(p.yaw))*.548
		var a:Vector3=p.position+head
		var b:Vector3=p.position-head
		var g=p.app.physics
		var h0:float=g.floor_point(a.x,a.z,a.y+.36).y
		var h1:float=g.floor_point(b.x,b.z,b.y+.36).y
		desired_angle=clampf(-atan((h0-h1)/1.096),-.221,.221)
		desired_y=clampf((h0+h1)*.5-p.position.y,-.092,.094)
	var follow:=1. if first else 1.-exp(-dt*19.)
	var held:float=1.-smoothstep(.113,.855,speed)
	seat.support=lerpf(seat.support,held,follow)
	ground_angle=lerpf(ground_angle,desired_angle,follow)
	roll=lerpf(roll,tip-.043*held,follow)
	var fallen:bool=p.shock>.18 or p.down>0.
	chassis.position=Vector3(0.,lerpf(chassis.position.y,desired_y,follow),0.)
	chassis.basis=Basis(Vector3.UP,p.yaw)*Basis(Vector3.RIGHT,ground_angle)*Basis(Vector3.BACK,roll)
	chassis.adjust(dist,lerpf(chassis.steer,turn,follow),speed>.49,speed)
	if fallen:
		chassis.rotation.z=lerpf(roll,-1.28,p.shock)
		chassis.position+=chassis.basis.x*.426*p.shock+Vector3.UP*.157*p.shock
	else:
		p.model.position=chassis.position
		p.model.basis=chassis.basis
	first=false
