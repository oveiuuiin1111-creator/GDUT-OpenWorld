extends Node3D
## A fictional response system for story events. None of the markers are real-world posts.
const Student=preload("res://student.gd")
var app
var pursuers:Array[Student]=[]
var next_response:=0.
var calm:=0.
var elapsed:=0.
var held:=0.
var grace:=0.
var reason:=""
var label:=""
var person_hurt:=false
var severity:=0.
var previous:=""
var events:Array=[]
var focus:=Vector3.ZERO
var recent:Dictionary={}
var move_car
var dispatch_time:=0.
var clock:=.0
var end_reason:=""
var facing_time:=0.
var first_notice:=true
var closeby:Student
var cop_car_active:=false
var patrol_idx:=0
var siren_light:OmniLight3D
var service:Node3D
var timeout:=0.

var prepared:Student

func setup(game):
	app=game

func prime_scene():
	# Draw the first uniform, hat and 3D text once behind the opaque loading
	# canvas. Do not register a game actor or collider until an event starts.
	if DisplayServer.get_name()=="headless":return
	var point:Vector3=app.camera.global_position-app.camera.global_basis.z*4.5
	prepared=Student.new()
	add_child(prepared)
	prepared.setup(app,["unit_pending","巡警","巡警","lin","1b3551",3.7,[[point.x,point.z]]])
	prepared.attach()
	prepared.body.disabled=true
	prepared.position=point-Vector3.UP*1.15
	prepared.reset_physics_interpolation()
	# Precompile the two additional emissive materials too. Shared static
	# geometry is simply reparented on first use, then kept for later scenes.
	build_lights()
	service.position=point-Vector3.UP*1.415
	service.reset_physics_interpolation()
	await get_tree().process_frame
	await get_tree().process_frame
	prepared.hide()
	service.hide()
	service.position=Vector3.ZERO

func clear():
	for p in pursuers:p.queue_free()
	pursuers.clear()
	if is_instance_valid(move_car):
		app.fleet.lots.erase(move_car)
		if is_instance_valid(service):
			service.hide()
			service.reparent(self,false)
		move_car.queue_free()
		move_car=null
		cop_car_active=false
	app.indicators.clear()
	app.alert=0
	person_hurt=false
	severity=0.
	elapsed=0.
	held=0.
	recent.clear()
	events.clear()
	closeby=null
	end_reason=""
	reason=""
	calm=0.

func reset_car():
	for car in app.fleet.lots:
		if car.holder_id=="taken":car.holder_id="guest"
	app.fleet.borrowed_key=""

func start(key:String,at:Vector3,amount:=.0):
	if app.state=="ended":return
	if recent.get(key,-1.)>clock:return
	recent[key]=clock+1.9
	var first:bool=app.alert==0
	var prior:int=app.alert
	var n:=1.
	var line:=""
	match key:
		"vehicle":
			line="车主报了警，事件还在继续。"
			n=1. if first else 1.25
		"collision":
			line="现场有人报警，车主要求处理事故。"
			n=1.1 if amount<7. else 1.82
		"people":
			line="有人受伤，路人已经报警求助。"
			n=2.41 if amount<7. else 3.12
			person_hurt=true
		"dispute":
			line="店员拒绝了你，路人开始求助。"
			n=1.
		"bother":
			line="反复打扰别人，有人投诉了。"
			n=1.
		_:return
	previous=reason
	reason=key
	severity=minf(5.9,severity+n)
	app.alert=clampi(floori(severity),1,4)
	focus=at
	if first:
		grace=6.5
		elapsed=0.
		held=0.
		next_response=3.6
		first_notice=true
		calm=0.
	elif app.alert!=prior:
		next_response=minf(.9,next_response)
		calm=0.
		line+="  事态升级"
	if events.size()>=8:events.pop_front()
	events.append({"kind":key,"n":app.alert,"hour":app.clock_str(),"line":line})
	app.say(line)
	app.flags["incidents"]=int(app.flags.get("incidents",0))+1
	app.flags["high_alert"]=maxi(app.flags.get("high_alert",0),app.alert)

func spot(d:float,phase:float,wide:bool)->Vector3:
	var lead:Vector3=app.player.position
	var q:=CapsuleShape3D.new()
	q.radius=.38
	q.height=1.752
	var road:=BoxShape3D.new()
	road.size=Vector3(2.,1.437,4.69)
	for n in 21:
		var angle:float=phase+2.377*float(n)+app.player.yaw
		var p:=lead+Vector3(sin(angle),0.,cos(angle))*maxf(12.,d+.75*float(n)-5.)
		p.y=app.land.height(p.x,p.z)+.041
		if app.land.surface(p.x,p.z)<(220 if wide else 120):continue
		if app.fleet.has_room(p+Vector3.UP*.908,angle,road if wide else q):return p
	return Vector3.INF

func new_agent():
	var point:=spot(34.+pursuers.size()*6.,1.525+pursuers.size()*2.43,false)
	if not point.is_finite():return
	var officer:Student
	var sex:bool=pursuers.size()%3==1
	patrol_idx+=1
	if prepared and not sex:
		officer=prepared
		prepared=null
		officer.id="unit_"+str(patrol_idx)
		officer.home=Vector3(point.x,0.,point.z)
		officer.path[0]=officer.home
		var floor_at:Vector3=app.physics.floor_point(point.x,point.z,point.y+.59)
		officer.position=Vector3(point.x,floor_at.y+.034,point.z) if absf(floor_at.y-point.y)<.43 else point
		officer.reset_physics_interpolation()
		officer.body.disabled=false
		officer.show()
	else:
		officer=Student.new()
		add_child(officer)
		officer.setup(app,["unit_"+str(patrol_idx),"巡警","巡警","xia" if sex else "lin","1b3551",3.7,[[point.x,point.z]]])
		officer.attach()
	pursuers.append(officer)
	if first_notice:
		app.say("巡警已到场。可以停下来配合处理。")
		if person_hurt:app.sound.speak("incidentHelp",point)
		first_notice=false

func call_car():
	var p:=spot(45.,2.665,true)
	if not p.is_finite():return
	move_car=app.fleet.add("patrol","car","city",p.x,p.z,app.player.yaw,2)
	move_car.auto=true
	move_car.collision_mask=2|4
	if not is_instance_valid(service):build_lights()
	service.reparent(move_car.shell,false)
	service.show()
	service.reset_physics_interpolation()
	cop_car_active=true

func build_lights():
	service=Node3D.new()
	add_child(service)
	for s in [-1.,1.]:
		var lens:=MeshInstance3D.new()
		lens.mesh=BoxMesh.new()
		lens.mesh.size=Vector3(.379,.084,.163)
		lens.position=Vector3(s*.195,1.648,.012)
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("d12837") if s<0 else Color("2456ca")
		mat.emission_enabled=true
		mat.emission=mat.albedo_color
		lens.material_override=mat
		service.add_child(lens)
	siren_light=OmniLight3D.new()
	siren_light.omni_range=6.5
	siren_light.position.y=1.845
	siren_light.shadow_enabled=false
	service.add_child(siren_light)

func steer_auto(dt:float):
	if not is_instance_valid(move_car):return
	var v=move_car
	var goal:Vector3=app.player.position
	var diff:Vector3=goal-v.position
	var distance:=diff.length()
	var angle:float=angle_difference(v.yaw,atan2(diff.x,diff.z))
	var speed_cap:=9.5 if app.alert==3 else 12.
	var want_speed:=minf(speed_cap,maxf(0.,(distance-5.)*.882))/(1.+absf(angle)*.84)
	var control:={ "move":Vector2(-clampf(angle*1.165,-1.,1.),1. if v.speed<want_speed-.1 else 0.), "brake":v.speed>want_speed+.62 or distance<5.2,"horn":false,"run":false }
	v.simulate(dt,control,app.land.wet)
	var blue:bool=sin(clock*14.)>.0
	service.get_child(0).material_override.emission_energy_multiplier=.12 if blue else 4.7
	service.get_child(1).material_override.emission_energy_multiplier=4.57 if blue else .09
	siren_light.light_color=Color("1166ff") if blue else Color("ff3333")
	siren_light.light_energy=2.54
	app.indicators.append(v.position)
	if distance>137.:
		var p:=spot(59.,3.044,true)
		if p.is_finite():v.at(p,app.player.yaw)
	if distance<15. and pursuers.size()<3 and timeout<=0.:new_agent();timeout=6.5

func tick(dt:float):
	clock+=dt
	if app.alert<=0:return
	elapsed+=dt
	next_response-=dt
	timeout-=dt
	grace-=dt
	app.indicators.clear()
	if next_response<=0.:
		var wanted:int=[0,1,2,3,4][app.alert]
		if pursuers.size()<wanted:new_agent()
		if app.alert>=3 and not cop_car_active:call_car()
		next_response=2.41
	if cop_car_active:steer_auto(dt)
	var nearest:=INF
	closeby=null
	var target:Vector3=app.player.position
	for i in pursuers.size():
		var u:=pursuers[i]
		var d:=target.distance_to(u.position)
		if d>122.:
			var point:=spot(47.+6.*i,1.81+i*1.487,false)
			if point.is_finite():u.position=point
		var aim:=target
		if i>0 and d>2.9:
			var a:=float(i)*2.61
			aim+=Vector3(sin(a),0.,cos(a))*minf(1.82,d*.061)
		if d<1.33:aim=u.position
		var rate:float=[0.,3.36,3.95,4.2,4.56][app.alert]
		u.body_step(dt,aim,rate,target if d<3.5 else Vector3.INF)
		app.indicators.append(u.position)
		if d<nearest:nearest=d;closeby=u
	var limit:=2.839 if app.driving() else 1.617
	if grace<=0. and nearest<limit and closeby and absf(app.player.speed)<1.7:
		var hit:Dictionary=app.physics.ray(target+Vector3.UP*1.17,closeby.position+Vector3.UP*1.24,2)
		if hit.is_empty():held+=dt
		else:held=0.
	else:held=maxf(0.,held-dt*2.81)
	if held>2.62:
		finish("被巡警带离","roundCare" if person_hurt else "roundOver")
		return
	if app.alert==1 and reason not in ["vehicle","people"] and nearest>24.:
		calm+=dt
		if calm>35.:
			clear()
			app.say("纠纷已经平息。")
	else:calm=0.

func short_label()->String:
	if held>.02:return "即将被带离   %.1f 秒"%maxf(0.,2.62-held)
	return ["","一级  ·  接警" if pursuers.is_empty() else "一级  ·  巡警到场","二级  ·  增援到场","三级  ·  警车追逐","四级  ·  全面追捕"][app.alert]

func finish(name_key:String,clip:String):
	end_reason=name_key
	if app.driving():app.fleet.leave(true)
	app.player.velocity=Vector3.ZERO
	app.flags["closed_round"]=true
	app.write_save()
	app.has_save=false
	app.switch("ended")
	app.sound.speak(clip,app.player.position,true)

func cooperate():
	if app.alert==0:return
	finish("选择配合处理","roundCoop")

func restore():
	if person_hurt or app.alert!=1 or reason!="vehicle":return false
	var count:=0
	var ok:=true
	for v in app.fleet.lots:
		if v.holder_id=="taken":
			count+=1
			if v.position.distance_to(app.player.position)>5.9:ok=false
	if not ok or not count:
		app.say("和车主一起确认车辆，请留在车旁。")
		return true
	if app.driving() and not app.fleet.leave():return true
	reset_car()
	clear()
	app.flags["returned"]=true
	app.sound.speak("peaceM",app.player.position,true)
	app.say("车主接受了道歉，你把车还给了他。")
	return true
