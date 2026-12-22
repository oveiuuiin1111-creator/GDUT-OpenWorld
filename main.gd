extends Node3D
const Interface = preload("res://interface.gd")
const Ground = preload("res://district.gd")
const Body = preload("res://ground.gd")
const Fleet = preload("res://fleet.gd")
const Mixer = preload("res://audio.gd")
const Stories=preload("res://stories.gd")
const Neighbors=preload("res://neighbors.gd")
const Dispatch=preload("res://patrol.gd")
const Voices=preload("res://causes.gd")
const Human = preload("res://walker.gd")
const Controls = preload("res://controls.gd")
const Cycle = preload("res://lighting.gd")
var land := Ground.new()
var light := Cycle.new()
var camera := Camera3D.new()
var mobile:=OS.has_feature("mobile")
var physics:=Body.new()
var display:=preload("res://limiter.gd").new()
# High-refresh panels can keep a laptop at its power limit during long visits.
# This is only the first-launch setting. read_options restores the player's choice.
var frame_cap:=60
var adaptive:=true
var atlas:=preload("res://campus_atlas.gd").new()
var guide:=preload("res://waypoints.gd").new()
var room:=preload("res://room.gd").new()
var homes:=preload("res://residence.gd").new()
var avenues:=preload("res://avenue.gd").new()
var halls:=preload("res://halls.gd").new()
var academy:=preload("res://academy.gd").new()
var weatherfield:=preload("res://shower.gd").new()
var player:=Human.new()
var controls:=Controls.new()
var hud:=Interface.new()
var sound:=Mixer.new()
var fleet:=Fleet.new()
var patrol:=Dispatch.new()
var town:=Neighbors.new()
var credits:=preload("res://credits.gd").new()
var lines:=Voices.new()
var tasks:=Stories.new()
var living:=preload("res://campus_life.gd").new()
var company:=preload("res://companions.gd").new()
var state:="loading"
var prev:="menu"
var return_to:="play"
const SaveStore=preload("res://save_store.gd")
var has_save:=false
var recovered_save:=false
var cash:=56
var alert:=0
var volume:=.82
var quality:=2
var hints:=true
var indicators: Array[Vector3]=[]
var time:=16.1
var day:=1
var started:=false
var autosave:=0.
var bearing:=Vector2.ZERO
var equipped:=0
var gear:=["空手","校园卡","相机","泡泡云","回声盒","便携餐"]
var stock:=[1,1,1,0,0,0]
var effects:=[]
var profile:="user://campus_local.save"
var opts:="user://campus_settings.cfg"
var flags:={}
var store_position:=Vector3.INF
var quiet:=false
var stopping:=false
var ready_to_play := false
var start:=Vector3(-1046.5,1.7,-353.76)

func _ready() -> void:
	var t:=Time.get_ticks_msec()
	if OS.has_feature("windows") and not OS.has_feature("editor") and not quiet:
		var save_home=OS.get_executable_path().get_base_dir().path_join("开源存档_040")
		if DirAccess.make_dir_recursive_absolute(save_home)==OK:
			profile=save_home.path_join("本地进度.save")
			opts=save_home.path_join("设置.cfg")
	var canvas:=CanvasLayer.new()
	add_child(canvas)
	canvas.layer=10
	canvas.add_child(hud)
	hud.setup(self,mobile)
	quality=0 if mobile else 1
	has_save=false
	get_tree().auto_accept_quit=false
	camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.near=.054
	camera.far=890.
	camera.fov=58.
	camera.position=start
	camera.look_at(Vector3(-1050.22,3.,-321.03))
	add_child(light)
	light.setup(mobile)
	add_child(land)
	await get_tree().process_frame
	await get_tree().process_frame
	if not land.begin(start,mobile):
		push_error("无法打开场景资源")
		return
	await land.initialize()
	print("Native geometry loaded in %d ms. Batches %d textures %d" % [Time.get_ticks_msec()-t,land.total,land.textures.size()])
	add_child(physics)
	await get_tree().process_frame
	physics.setup(land,true)
	for section in [homes,avenues,halls,academy]:
		add_child(section)
		section.setup(land,physics)
	add_child(room)
	room.position=homes.door
	room.setup(land,physics)
	atlas.setup(self)
	physics.bind_world()
	add_child(player)
	player.setup(physics,camera,mobile)
	player.place(Vector3(start.x,land.height(start.x,start.z)+.056,start.z),-.104)
	player.visible=false
	player.injured.connect(on_injury)
	display.setup(self)
	read_options()
	add_child(weatherfield)
	weatherfield.setup(self)
	add_child(sound)
	sound.setup(self)
	add_child(fleet)
	fleet.setup(self)
	fleet.incident.connect(incident_event)
	add_child(patrol)
	patrol.setup(self)
	await preload("res://avatar.gd").warm_students(self)
	add_child(town)
	town.setup(self)
	add_child(tasks)
	tasks.setup(self)
	living.setup(self)
	add_child(company)
	company.setup(self)
	await patrol.prime_scene()
	if not quiet:scan_save()
	state="menu"
	hud.set_page(state)
	ready_to_play=true
	print("World ready in %d ms" % (Time.get_ticks_msec()-t))

func play() -> void:
	hud.pad.clear(self)
	controls.reset()
	player.visible=true
	started=true
	player.breath.stream_paused=false
	player.active=true
	state="play"
	hud.set_page(state)
	if not mobile and not quiet:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if driving():player.riding.view(.016)
	else:player.camera_tick(.016)

func switch(page:String) -> void:
	if page=="play":play();return
	if state=="play":
		hud.pad.clear(self)
		player.breath.stream_paused=true
	controls.reset()
	state=page
	if page not in ["wheel","play"]:hud.toast_left=0.
	hud.set_page(page)
	if page!="wheel":Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if page=="map":hud.radar.enter(player.position)

func pause_game() -> void:
	if not ready_to_play:return
	switch("pause")
	write_save()

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not quiet and state in ["play","wheel"]:pause_game()
	if what==NOTIFICATION_APPLICATION_PAUSED and ready_to_play:write_save()
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and ready_to_play:
		if state=="play":pause_game()
		elif state!="menu":action("back")

func shutdown()->void:
	if stopping:return
	tasks.album.finish(true)
	if ready_to_play:write_save()
	await prepare_close()
	get_tree().quit()

func prepare_close():
	tasks.album.finish(true)
	stopping=true
	set_process(false)
	set_physics_process(false)
	ready_to_play=false
	for p in find_children("*","AudioStreamPlayer",true,false):
		p.stop()
	for p in find_children("*","AudioStreamPlayer3D",true,false):
		p.stop()
	var start_shutdown:=Time.get_ticks_msec()
	for i in 200:
		await get_tree().process_frame
		if i>=7 and Time.get_ticks_msec()-start_shutdown>164:break

func _input(ev:InputEvent) -> void:
	if not ready_to_play or state=="arriving":return
	if state=="wheel":
		if ev is InputEventKey and ev.keycode==KEY_TAB and not ev.pressed:
			action("equip")
			return
		if ev is InputEventMouseMotion and not mobile:
			bearing=(bearing+ev.screen_relative).limit_length(190.)
			wheel_hover(bearing)
			return
	if state=="credits" and credits.input(ev):return
	if hud.event(ev):return
	if state!="play":return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_ESCAPE:pause_game()
			KEY_V:action("camera")
			KEY_TAB:action("wheel")
			KEY_M:action("map")
			KEY_J:action("journal")
			KEY_K:action("explore")
			KEY_F:action("board")
			KEY_1:action("cycle")
			KEY_2:action("sedan")
			KEY_3:action("scooter")
			KEY_B:action("transport")
			KEY_P:equipped=2;say("按 Q 或左键拍照")
			KEY_T:action("sun")
			KEY_Y:action("rain")
			KEY_E:action("interact")
			KEY_Q:action("use")
			KEY_F3:display.overlay=not display.overlay
			KEY_F11:setting("fullscreen")
	if state!="play":return
	if ev is InputEventKey:controls.key(ev)
	if ev is InputEventMouseMotion and (quiet or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED):
		player.look(ev.screen_relative)
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT and not mobile:action("use")

func _physics_process(dt:float)->void:
	if state=="play":
		var cmd:=controls.intent()
		player.tick(dt,cmd)
		world_tick(dt,cmd)
		weatherfield.fixed(dt)
		time+=dt/228.
		if time>=24.:time-=24.;day+=1
		autosave+=dt
		if autosave>57.:write_save();autosave=0.
	if ready_to_play:company.step(dt)

func _process(dt:float) -> void:
	if ready_to_play:
		display.record()
		weatherfield.animate(dt)
		sound.tick(minf(.08,dt))
		tasks.tick_menu(minf(.1,dt))
	if state=="play":
		if driving():player.riding.view(dt)
		else:player.camera_tick(dt)
	if ready_to_play:
		land.stream(camera.position,dt)
		homes.stream(camera.position,dt,time)
		avenues.stream(camera.position,dt)
		halls.stream(camera.position,dt)
		academy.stream(camera.position,dt)
		room.stream(player.global_position,dt)
	if state=="talk" and town.peer:town.conversation(dt)
	if state=="study_talk":company.frame(dt)
	if state=="menu":
		camera.global_position=Vector3(-1106.82+.56*cos(hud.elapsed*.107),12.177,-376.39+sin(hud.elapsed*.091)*.451)
		camera.look_at(Vector3(-1128.54,11.728,-372.621))
		camera.fov=62.

func say(line:String)->void:hud.say(line)
func driving()->bool:return is_instance_valid(player.riding)
func rider_kind()->String:return player.riding.kind if driving() else ""
func ride_caption()->String:return "单车" if rider_kind()=="bicycle" else ("电动车" if rider_kind()=="scooter" else "车况 %d%%"%roundi(player.riding.condition))
func board_label()->String:return fleet.ride_text()
func has_tool()->bool:return equipped>=2
func can_act()->bool:return alert>0 or town.near!=null or activity_available()
func alert_label()->String:return patrol.short_label()
func clock_str()->String:return "第 %d 天   %02d:%02d"%[day,int(time),int(fposmod(time*60.,60.))]
func destination()->Vector2:return hud.radar.focus
func objective_line()->String:return hud.radar.selected
func context_tip()->String:
	if alert>0:return "处理事件" if mobile else "E  处理事件"
	var prompt:=activity_tip()
	if prompt!="":return prompt
	if company.can_talk():return ("" if mobile else "E  ")+"和"+company.person_name()+"聊聊"
	if not driving() and town.near:return ("" if mobile else "E  ")+town.near.full+"  ·  "+town.near.role
	if hud.handheld:return ""
	if driving():return ""
	if fleet.close:return "F  "+fleet.ride_text()+"      B  全部车辆"
	if has_tool():return "Q  "+gear[equipped]
	if homes.on_walkway(player.position):
		if int(living.data.collect)==1:return "往西七走，在晾衣架旁按 E"
		if int(living.data.collect)==2:return "沿走廊回西七寝室，把衣物归位"
		return "沿桥走到对面宿舍    ·    K  选地点"
	if not homes.building(player.position).is_empty():return "WASD 行走    ·    K  选地点"
	if player.clock<15.:return "WASD 行走     Shift 跑步     F 用车"
	return ""

func location_name()->String:return atlas.where(player.position)

func on_injury(_amount:float)->void:
	hud.flash=1.
	if player.health<=0.:
		patrol.end_reason="身体状况耗尽"
		flags["closed_round"]=true
		write_save()
		has_save=false
		switch("ended")

func setting(k:String,d:=1) -> void:
	match k:
		"sway":
			var n:=[0.,.25,.55,.86,1.]
			player.bob=n[posmod(n.find(player.bob)+d,n.size())]
		"fov":player.lens=50.+2.*posmod(int((player.lens-50.)/2.)+d,17)
		"sens":player.look_gain=.00213*(.5+.1*posmod(roundi((player.look_gain/.00213-.5)*10.)+d,16))
		"level":quality=posmod(quality+d,3)
		"adaptive":adaptive=not adaptive
		"cap":display.cycle(d)
		"audio":volume=.1*posmod(roundi(volume*10.)+d,11)
		"hints":hints=not hints
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:return
	apply_options()
	if not quiet:
		var c:=ConfigFile.new()
		for field in ["look_gain","lens","bob"]:c.set_value("camera",field,player.get(field))
		for field in ["volume","quality","hints","frame_cap","adaptive"]:c.set_value("system",field,get(field))
		c.save(opts)

func apply_options()->void:
	var vp:=get_viewport()
	display.reset()
	vp.msaa_3d=Viewport.MSAA_DISABLED
	vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED if mobile and quality==0 else Viewport.SCREEN_SPACE_AA_FXAA
	light.sun.directional_shadow_max_distance=([34.,51.,68.] if mobile else [48.,78.,104.])[quality]
	land.set_quality(quality)
	light.env.ssao_enabled=quality>=1 and not mobile and RenderingServer.get_current_rendering_method()=="forward_plus"
	light.env.ssil_enabled=false
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.0001,volume)))
	AudioServer.set_bus_mute(0,volume==0.)

func read_options()->void:
	var c:=ConfigFile.new()
	if not quiet and c.load(opts)==OK:
		for field in ["look_gain","lens","bob"]:player.set(field,c.get_value("camera",field,player.get(field)))
		for field in ["volume","quality","hints","frame_cap","adaptive"]:set(field,c.get_value("system",field,get(field)))
	player.look_gain=clampf(player.look_gain,.0007,.007)
	player.lens=clampf(player.lens,50.,82.)
	player.bob=clampf(player.bob,0.,1.)
	quality=clampi(quality,0,2)
	volume=clampf(volume,0.,1.)
	apply_options()

func scan_save():
	var path:=SaveStore.choose(profile)
	var disk:=SaveStore.read(path) if not path.is_empty() else null
	has_save=disk!=null and not disk.get_value("game","flags",{}).get("closed_round",false)
	recovered_save=has_save and path!=profile

func write_save()->void:
	if not started or not ready_to_play or quiet or state=="ended":return
	var cfg:=ConfigFile.new()
	cfg.set_value("game","version",3)
	for k in ["cash","equipped","stock","day","time","flags"]:cfg.set_value("game",k,get(k))
	for k in ["health","stamina","first","yaw","pitch","walk_meters"]:cfg.set_value("person",k,player.get(k))
	cfg.set_value("person","spot",player.position if not driving() and player.is_on_floor() else player.recovery)
	cfg.set_value("garage","vehicles",fleet.capture())
	cfg.set_value("garage","current",player.riding.key if driving() else "")
	cfg.set_value("garage","dist",Vector2(fleet.wheel_distance,fleet.drive_distance))
	cfg.set_value("sky","rain",land.wet)
	cfg.set_value("story","alert",{"n":alert,"reason":patrol.reason,"hurt":patrol.person_hurt,"severity":patrol.severity,"log":patrol.events})
	var result:=SaveStore.commit(profile,cfg)
	if result!=OK:
		say("进度保存失败，请检查游戏目录可用空间")
	else:has_save=true

func read_save()->bool:
	if not has_save or quiet:return false
	var path:=SaveStore.choose(profile)
	if path.is_empty():return false
	var c:=SaveStore.read(path)
	if not c or c.get_value("game","flags",{}).get("closed_round",false):return false
	recovered_save=path!=profile
	for k in ["cash","equipped","stock","day","time","flags"]:set(k,c.get_value("game",k,get(k)))
	for k in ["health","stamina","first","yaw","pitch","walk_meters"]:player.set(k,c.get_value("person",k,player.get(k)))
	var spot:Vector3=c.get_value("person","spot",player.recovery)
	if spot.is_finite():player.place(spot+Vector3.UP*.04,player.yaw)
	fleet.restore(c.get_value("garage","vehicles",[]))
	var dist:Vector2=c.get_value("garage","dist",Vector2.ZERO)
	fleet.wheel_distance=dist.x
	fleet.drive_distance=dist.y
	var ride=fleet.get_one(c.get_value("garage","current",""))
	if ride and ride.condition>1. and not driving():ride.load_driver(player)
	land.rain(clampf(float(c.get_value("sky","rain",0.)),0.,1.))
	light.time_of_day(time,land.wet)
	var report=c.get_value("story","alert",{})
	patrol.clear()
	if report.get("n",0)>0:
		alert=clampi(report.n,0,4)
		patrol.severity=float(report.severity)
		patrol.person_hurt=bool(report.hurt)
		patrol.events=report.log
		patrol.reason=str(report.reason)
		patrol.grace=4.1
		patrol.next_response=1.5
	return true

func fresh()->void:
	if driving():fleet.leave(true)
	patrol.reset_car()
	patrol.clear()
	town.restart()
	fleet.restart()
	cash=56
	day=1
	time=16.1
	flags.clear()
	land.rain(0.)
	light.time_of_day(time,0.)
	tasks.initialize()
	living.reset()
	recovered_save=false
	autosave=0.
	player.walk_meters=0.
	alert=0
	equipped=0
	stock=[1,1,1,0,0,0]
	player.health=100.
	player.stamina=100.
	player.effort=0.
	player.first=true
	player.pitch=-.084
	player.clock=0.
	player.place(Vector3(start.x,land.height(start.x,start.z)+.06,start.z),-.104)
	hud.radar.focus=Vector2.INF
	play()

func wheel_hover(delta:Vector2)->void:
	var n:=gear.size()
	if delta.length()<31.:hud.wheel_choice=-1
	else:hud.wheel_choice=posmod(roundi((delta.angle()+PI*.5)/TAU*n),n)

func action(k:String)->void:
	if guide.moving:return
	if k.begins_with("arrive") and state=="explore":
		guide.choose(self,int(k.trim_prefix("arrive")))
		return
	match k:
		"explore":guide.open(self)
		"book_next":
			if state=="explore":guide.flip(hud)
		"credits_prev":credits.move(-credits.n)
		"credits_next":credits.move(credits.n)
		"export_map":
			var out_path:=profile.get_base_dir().path_join("OpenStreetMap_大学城.json")
			var out:=FileAccess.open(out_path,FileAccess.WRITE)
			if out:
				out.store_buffer(FileAccess.get_file_as_bytes("res://data/roads.geom"))
				out.close()
				say("地图数据已写入本地存档目录。")
			else:say("无法写入地图数据。")
		"begin":
			if has_save:
				if not read_save():
					has_save=false
					switch("menu")
					say("未能恢复进度，原文件保留。")
					return
				tasks.initialize()
				living.reset()
				play()
				if recovered_save:say("进度已从上一次完整存档恢复。")
			else:fresh()
		"resume":play()
		"new":switch("confirm")
		"restart":fresh()
		"home":
			tasks.album.finish(true)
			write_save()
			if driving():fleet.leave(true)
			started=false
			player.active=false
			player.visible=false
			switch("menu")
		"quit":shutdown()
		"pause":pause_game()
		"camera":
			player.first=not player.first
			if driving():
				player.pitch=player.riding.default_pitch()
				player.riding.reframe=.0
		"map","journal","options","credits":
			return_to=state
			switch(k)
		"back":
			if state=="explore":switch(guide.back_page)
			elif state=="pause":play()
			elif state=="card" and return_to=="play" and equipped==1:play()
			elif state in ["card","journal_tasks","outings"]:switch("journal")
			elif state=="album":
				tasks.album.displayed=null
				switch(tasks.album.previous_page)
			elif state=="keepsake":switch("roomdesk")
			elif state=="rush":tasks.rush_active=false;play()
			elif state=="pitch":switch("journal_tasks")
			elif state in ["confirm","credits"]:switch("menu")
			elif state=="ended":
				started=false
				player.visible=false
				switch("menu")
			elif state in ["map","journal","options"]:switch(return_to if return_to in ["play","menu","pause"] else "play")
			else:play()
		"locate":hud.radar.center=Vector2(player.position.x,player.position.z);hud.radar.zoom=2.6
		"clear_pin":hud.radar.focus=Vector2.INF
		"in":hud.radar.zoom=minf(4.1,hud.radar.zoom*1.32)
		"out":hud.radar.zoom=maxf(.45,hud.radar.zoom/1.32)
		"wheel":
			bearing=Vector2.ZERO
			hud.wheel_choice=equipped
			switch("wheel")
		"equip":
			var next:=hud.wheel_choice
			if next>=0 and stock[next]>0:equipped=next
			elif next>=0:say("还没有这件物品")
			play()
		"sway","fov","sens","level","cap","adaptive","audio","hints","fullscreen":setting(k)
		_:world_action(k)

func content(ui:Control,page:String)->void:
	var s:Vector2=ui.size
	var c:=s*.5
	if page=="wheel":
		ui.draw_rect(Rect2(Vector2.ZERO,s),Color(.016,.047,.048,.58))
		ui.wheel_center=c
		var arm:=200.
		ui.draw_circle(c,268.,Color(.009,.041,.057,.76))
		var n:=gear.size()
		for i in n:
			var a:=i*TAU/n-PI*.5
			var active:bool=ui.wheel_choice==i
			var color:Color=ui.GOLD if active else Color(.89,.96,.94,.83 if stock[i]>0 else .33)
			ui.draw_arc(c,arm,a-PI/n+.036,a+PI/n-.036,24,Color(color,.24 if active else .061),119.,true)
			ui.draw_arc(c,261.,a-PI/n+.036,a+PI/n-.036,24,color,5.,true)
			ui.center_text(gear[i],c+Vector2.from_angle(a)*arm,25,color,true)
		ui.center_text(gear[ui.wheel_choice] if ui.wheel_choice>=0 else "随身物品",c-Vector2(0.,13.),28,ui.WHITE,true)
		ui.center_text("轻点选择" if mobile else "松开 Tab 确认",c+Vector2(0.,33.),18,ui.SOFT)
		return
	if page!="talk" and page!="study_talk":ui.draw_rect(Rect2(Vector2.ZERO,s),Color(.017,.057,.062,.914))
	var head:=Vector2(ui.inset+54.,112.)
	match page:
		"explore","arriving":guide.draw(ui,page)
		"keyboard":return
		"confirm","ended":
			ui.center_text("开始新故事？" if page=="confirm" else "本局结束",c-Vector2(0.,83.),54,ui.WHITE,true)
			ui.center_text("新存档会替代当前进度" if page=="confirm" else patrol.end_reason+"   ·   回到西区，重新出发",c,25,ui.SOFT)
			ui.flat_button("back","返回",Rect2(c.x-243.,c.y+75.,216.,72.),false)
			ui.flat_button("restart","重新开始",Rect2(c.x+23.,c.y+75.,216.,72.),true)
		"credits":credits.draw(ui)
		_:world_view(ui,page)

func mark(name_key:String,where:Vector3):
	hud.radar.focus=Vector2(where.x,where.z)
	hud.radar.selected=name_key

func incident_event(key:String,where:Vector3,amount:float):
	patrol.start(key,where,amount)
	town.witness(where)

func world_tick(dt:float,cmd:Dictionary)->void:
	fleet.tick(dt,cmd)
	if state!="play":return
	town.tick(dt)
	patrol.tick(dt)
	if state=="play":tasks.tick(dt)

func world_action(key:String)->void:
	if key=="transport" and not driving():switch("transport");return
	if company.action(key):return
	if living.handle(key):return
	if fleet.handle(key):return
	if town.handle(key):return
	match key:
		"interact":
			if alert>0:switch("incident")
			elif tasks.can_act():tasks.press()
			elif living.can_act():living.activate()
			elif company.can_talk():company.begin_chat(company.close)
			elif town.near:town.discuss(town.near)
			else:activity_press()
		"cooperate":patrol.cooperate()
		"give_back":
			play()
			patrol.restore()
		"help_now":
			flags["helped_person"]=true
			flags["hurt_id"]=""
			play()
			say("同学正在照应伤者，仍需配合处理。")
		_:activity_action(key)

func world_view(ui:Control,page:String)->void:
	if company.panel(ui,page):return
	if living.view(ui,page):return
	if fleet.view(ui,page):return
	if town.panel(ui,page):return
	if page=="incident":
		var buttons:Array=[]
		if alert==1 and patrol.reason=="vehicle":buttons.append(["give_back","停好车辆并道歉","和车主沟通"])
		if patrol.person_hurt and not flags.get("helped_person",false):buttons.append(["help_now","留下求助","先照应伤者"])
		buttons.append(["cooperate","配合带离","结束本局"])
		var note:String=patrol.events.back().line if not patrol.events.is_empty() else "有一件事需要你处理。"
		ui.sheet("虚构事件   /   "+str(alert)+" 级",patrol.short_label(),note,buttons,"继续游玩")
		return
	activity_view(ui,page)

func spoken_text(key:String)->String:return lines.caption(key)
func offer_for(id:String)->String:return tasks.offer(id)
func activity_available()->bool:return tasks.can_act() or living.can_act() or company.can_talk()
func activity_tip()->String:
	var goal:=tasks.hint()
	return goal if goal!="" else living.tip()
func activity_press():say("走近同学或店铺再互动。")
func activity_action(key:String):tasks.handle(key)
func activity_view(ui,page:String):tasks.view(ui,page)


