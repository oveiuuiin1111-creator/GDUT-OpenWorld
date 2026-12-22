extends Node3D
const Machine=preload("res://drivetrain.gd")
var app
var lots:Array[Machine]=[]
var chosen:Machine
var close:Machine
var rings:Array[PackedVector2Array]=[]
var last_crash:=0.
var pulses:=0.
var shade:=[Color("247a7d"),Color("cc6036"),Color("d9d7ce"),Color("264059"),Color("bb3038")]
var borrowed_key:=""
var t:=.0
var speed_total:=.0
var frames:=0
var last_checked:=Vector3.INF
var transfer_pending:=""
var tow_time:=0.
var wheel_distance:=.0
var drive_distance:=.0
signal incident(key:String,at:Vector3,amount:float)
signal contact(key:String,at:Vector3,impact:float)

func setup(game):
	app=game
	for poly in JSON.parse_string(FileAccess.get_file_as_string("res://data/perimeter.geom")):
		var ring:=PackedVector2Array()
		for pt in poly:ring.append(Vector2(pt[0],pt[1]))
		rings.append(ring)
	add("bike","bicycle","share",-1049.2,-350.14,-1.64,0)
	add("sedan","car","guest",-1037.87,-350.52,1.57,1)
	add("rental","car","mine",-1063.54,-356.12,-1.57,0)
	add("hall4","bicycle","share",-1477.61,-346.54,-1.4,0)
	add("can2","bicycle","share",-609.85,-338.7,1.72,0)
	add("lib","bicycle","share",-323.55,149.,1.54,0)
	add("gates","car","guest",-186.,626.,2.75,3)
	add("town","car","guest",-338.63,-155.51,1.689,2)
	refresh()

func add(key:String,k:String,owner_tag:String,x:float,z:float,a:float,paint:int)->Machine:
	var car:=Machine.new()
	add_child(car)
	car.setup(self,k,key,owner_tag,Vector3(x,app.land.height(x,z),z),a,shade[paint])
	if owner_tag!="city":car.set_meta("factory",[car.position,car.yaw,car.holder_id])
	lots.append(car)
	return car

func on_campus(pos:Vector3,angle:float)->bool:
	if app.land.viaduct.upper_road(pos):return false
	var dir:=Vector2(sin(angle),cos(angle))
	var off:=Vector2(pos.x,pos.z)
	for delta in [Vector2.ZERO,dir*.987,-dir*.987,dir.orthogonal()*.387,-dir.orthogonal()*.387]:
		var inside:=false
		for ring in rings:
			if Geometry2D.is_point_in_polygon(off+delta,ring):inside=not inside
		if inside:return true
	return false

func has_room(point:Vector3,angle:float,shape:Shape3D,ignore:RID=RID(),pedestrian:=false)->bool:
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=shape
	q.collision_mask=22 if pedestrian else 6
	q.margin=.032
	q.transform=Transform3D(Basis(Vector3.UP,angle),point)
	if ignore.is_valid():q.exclude=[ignore]
	return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func get_one(name_key:String)->Machine:
	for k in lots:
		if k.key==name_key:return k
	return null

func access_clear(v:Machine,spot:Vector3)->bool:
	if absf(spot.y-v.position.y)>.84:return false
	var from_point:=v.position+Vector3.UP*.872
	var exclude:Array[RID]=[v.get_rid()]
	for h in [.0,.575]:
		var fixed:Dictionary=app.physics.ray(from_point+Vector3.UP*h,spot+Vector3.UP*(.862+h),6,exclude)
		if not fixed.is_empty():return false
	return true

func refresh():
	if app.driving():close=null;return
	close=null
	var best:=3.16
	for m in lots:
		if absf(m.speed)>1.8 or m.holder_id=="city" or m.auto:continue
		var d:=m.position.distance_to(app.player.position)-(.83 if m.car else .0)
		if d<best and access_clear(m,app.player.position):
			close=m
			best=d
	last_checked=app.player.position

func can_take(k:String)->bool:
	if app.atlas.inside(app.player.position):return false
	var x:float=app.player.position.x
	var z:float=app.player.position.z
	if app.player.position.y-app.land.drive_surface(x,z,app.player.position.y)>1.13:return false
	if k=="scooter" and on_campus(app.player.position,app.player.yaw):return false
	return app.land.surface(x,z)>110

func request(k:String):
	if app.driving():app.say("先停稳下车，再换乘。");return
	if not can_take(k):
		if k=="scooter" and on_campus(app.player.position,app.player.yaw):limit_warning(true)
		else:app.say("请到室外的路旁用车。")
		return
	var who:Machine
	if k=="bicycle":
		var dist:=INF
		for v in lots:
			if v.kind==k and v.holder_id=="share" and v.position.distance_to(app.player.position)<dist:
				dist=v.position.distance_to(app.player.position)
				who=v
	else:who=get_one("rental" if k=="car" else "ebike")
	if who and who.position.distance_to(app.player.position)<4.5 and access_clear(who,app.player.position):mount(who);return
	if app.alert>0:app.say("事件尚未处理，暂时无法调车。");return
	var pt:Vector3=app.player.position
	var angle:float=app.player.yaw
	var collision:=BoxShape3D.new()
	collision.size=Vector3(2.04,1.43,4.692) if k=="car" else Vector3(.785,1.29,2.06)
	var goal:=Vector3.INF
	for dist in [2.94,4.,5.7,8.4,10.5]:
		if goal.is_finite():break
		for bias in [0.,1.57,-1.57,PI,.785,-.785,2.36,-2.36]:
			var p:Vector3=pt+Vector3(sin(angle+bias),0.,cos(angle+bias))*dist
			var code:int=app.land.surface(p.x,p.z)
			if code<130 or (k=="car" and code<211) or app.atlas.inside(p):continue
			p.y=app.land.drive_surface(p.x,p.z,pt.y)
			if absf(p.y-pt.y)>1.27:continue
			if k=="scooter" and on_campus(p,angle):continue
			if k=="car":
				if app.land.surface(p.x+sin(angle)*1.95,p.z+cos(angle)*1.95)<130:continue
				if app.land.surface(p.x-sin(angle)*1.95,p.z-cos(angle)*1.95)<130:continue
			if has_room(p+Vector3.UP*.882,angle,collision,who.get_rid() if who else RID(),true):
				goal=p
				break
	if not goal.is_finite():app.say("附近没有够宽的空位。到宽一点的路面再试。");return
	if not who:who=add("ebike","scooter","mine",goal.x,goal.z,angle,3)
	who.at(goal,angle)
	if goal.distance_to(pt)<5.9:
		mount(who)
	else:
		app.play()
		app.mark("路边取车",goal)
		app.say("车已停在附近路边，走近后上车。")

func board():
	if app.driving():leave();return
	refresh()
	if close:
		chosen=close
		if chosen.holder_id=="guest" and chosen.key!=borrowed_key:app.switch("borrow")
		else:mount(chosen)
	else:app.switch("transport")

func mount(v:Machine):
	if v==null or app.driving():return
	if v.kind=="scooter" and on_campus(v.position,v.yaw):limit_warning(true);return
	if v.condition<=1.:app.say("车辆已无法继续行驶，打开用车菜单报修。");app.switch("transport");return
	if v.car:sound("door_close",v.position)
	app.play()
	v.load_driver(app.player)
	close=null
	if app.hud.radar.selected=="路边取车":app.hud.radar.focus=Vector2.INF
	if v.car:app.say("驾驶位  ·  留意路口和过街行人" if app.mobile else "W 前进    S 刹停后倒车    空格 急刹    H 喇叭")
	else:app.say("滑动左侧摇杆控制方向" if app.mobile else "W 蹬踏    Shift 加速    空格 刹车    H 车铃" if v.pedal else "电动车只能在校外行驶")

func leave(force:=false)->bool:
	if not app.driving():return false
	var car:Machine=app.player.riding
	if absf(car.speed)>.91 and not force:app.say("先刹车停稳再下车。");return false
	var ok:=false
	# The door corridor must be free all the way out. Do not teleport across
	# a thin wall, through the bonnet or into an adjacent pedestrian.
	var offsets:=[Vector2(1,0),Vector2(-1,0),Vector2(1,.5),Vector2(-1,.5),Vector2(1,-.5),Vector2(-1,-.5)]
	if not car.car:offsets.append_array([Vector2(0,-1.82),Vector2(0,1.82)])
	for offset in offsets:
		var spot:Vector3=car.position+(car.left()*offset.x+car.forward()*offset.y)*(1.58 if car.car else .971)
		spot.y=app.physics.floor_point(spot.x,spot.z,car.position.y+.616).y+.046
		if app.land.surface(spot.x,spot.z)==20:continue
		if absf(spot.y-car.position.y)>.714:continue
		if access_clear(car,spot) and has_room(spot+Vector3.UP*.884,car.yaw,app.player.shape.shape,RID(),true):
			car.unload_driver(spot);ok=true
			break
	if not ok and force:car.unload_driver(app.player.recovery+Vector3.UP*.06);ok=true
	if ok:
		if car.car:sound("door_open",car.position)
		refresh()
		app.player.camera_tick(.016)
		return true
	app.say("两边都被挡住了，移到空一点的地方。")
	return false

func sound(k:String,g:Vector3)->void:app.sound.emit_fx(k,g)

func limit_warning(electric:bool):
	app.say("校内禁骑电动车，换脚踏单车吧。" if electric else "前面临水，换一条路吧。")

func crash(v:Machine,point:Vector3,impact:float,dynamic:bool):
	if last_crash<=0.:
		sound("bump",point)
		last_crash=.37
	if not v.driving:return
	contact.emit(v.key,point,impact)
	if impact>2. and v.car:app.say("发生碰撞    车况 %d%%     身体状况 %d%%"%[roundi(v.condition),roundi(app.player.health)])
	if dynamic and impact>3.4:incident.emit("collision",point,impact)

func tick(dt:float,cmd:Dictionary):
	t+=dt
	if last_crash>0.:last_crash-=dt
	if app.driving():
		var v:Machine=app.player.riding
		var n:=v.odometer
		v.simulate(dt,cmd,app.land.wet)
		if v.pedal:wheel_distance+=v.odometer-n
		else:drive_distance+=v.odometer-n
	elif last_checked.distance_squared_to(app.player.position)>.04:refresh()
	frames+=1

func ride_text()->String:
	if app.driving():return "下车"
	if not close:return "用车"
	return "骑车" if close.pedal else "上车"

func handle(k:String)->bool:
	match k:
		"board":board()
		"cycle","sedan","scooter":request("bicycle" if k=="cycle" else "car" if k=="sedan" else "scooter")
		"hire":
			if not chosen:return true
			if app.cash<8:app.say("还差 %d 元。试试附近的兼职。"%(8-app.cash));return true
			app.cash-=8
			borrowed_key=chosen.key
			chosen.holder_id="rent"
			mount(chosen)
			app.sound.speak("lendF",chosen.position)
		"ask":
			if app.flags.get("driver_trust",false):
				borrowed_key=chosen.key
				chosen.holder_id="friend"
				mount(chosen)
				app.sound.speak("lendM",chosen.position)
			else:
				app.flags["asked_car"]=true
				app.say("车主  ·  我还有事。帮我送完图纸，下回直接借你。")
		"snatch":
			if chosen==null or chosen.condition<=1.:app.say("这辆车目前无法开动。");return true
			chosen.holder_id="taken"
			mount(chosen)
			app.sound.speak("takenM",chosen.position)
			incident.emit("vehicle",chosen.position,1.)
		"repair":
			var target=repair_target()
			if not target or target.condition>=99.:app.say("车况良好，不需要维修。");return true
			var fee:=ceili((100.-target.condition)*.32)
			if app.cash<fee:app.say("还差 %d 元。"%(fee-app.cash));return true
			app.cash-=fee
			target.condition=100.
			target.shell.bend(Vector4.ZERO)
			app.sound.speak("repairDone",target.position)
			app.say("修好了  ·  支付 %d 元"%fee)
		_:return false
	return true

func repair_target()->Machine:
	if close and close.condition<99.:return close
	var worst:Machine
	for m in lots:
		if m.condition<99. and (not worst or m.condition<worst.condition):worst=m
	return worst

func view(ui,page:String)->bool:
	if page=="transport":
		var m=repair_target()
		var fee:="车况良好" if not m else "¥ %d"%ceili((100.-m.condition)*.32)
		var options=[["cycle","共享单车","校内可用"],["sedan","小型汽车","自用"],["scooter","电动车","仅限校外"],["repair","维修车辆",fee]]
		ui.sheet("出行","路边用车","在附近的空位取车。若路边已有车，靠近后可以直接上车。",options)
	elif page=="borrow":
		ui.sheet("车主","有事吗？","车主正准备出发。你可以开口借，也可以商量一段短租。",[["ask","问问能不能借","有交情更容易"],["hire","付费短租","¥ 8"],["snatch","强行开走","车主将会报警"]])
	else:return false
	return true

func restart():
	chosen=null
	close=null
	borrowed_key=""
	drive_distance=0.
	wheel_distance=0.
	for car in lots.duplicate():
		if car.key=="ebike":
			lots.erase(car)
			car.queue_free()
			continue
		if not car.has_meta("factory"):continue
		var init:Array=car.get_meta("factory")
		car.holder_id=init[2]
		car.condition=100.
		car.shell.bend(Vector4.ZERO)
		car.at(init[0],init[1])
		car.odometer=0.
	last_checked=Vector3.INF

func capture()->Array:
	var records:=[]
	for v in lots:
		if not v.has_meta("factory"):continue
		records.append([v.key,v.position,v.yaw,v.holder_id,v.condition,v.shell.dents,v.odometer])
	return records

func restore(records:Array):
	for item in records:
		if not item is Array or item.size()!=7:continue
		var car:=get_one(item[0])
		if not item[1] is Vector3 or not item[1].is_finite():continue
		if not car and item[0]=="ebike" and not on_campus(item[1],item[2]):car=add("ebike","scooter","mine",item[1].x,item[1].z,item[2],3)
		if not car:continue
		if car.kind=="scooter" and on_campus(item[1],item[2]):continue
		car.at(item[1],item[2])
		car.holder_id=item[3]
		car.condition=clampf(item[4],0.,100.)
		car.shell.bend(item[5])
		car.odometer=maxf(0.,item[6])
