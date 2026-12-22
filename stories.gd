extends Node3D
## Optional free-roam stories. Locations belong to the fiction and use the campus coordinate system.
const CONTRACTS=[
	["tang","少一份双拼","三饭门前的同学没等到晚饭，帮她把订单带到生活街。","去三饭接单",18,[
		[-1061.37,-333.18,"三饭门前","拿到装好的双拼，别把汤洒了。"],
		[-1167.52,-340.04,"生活街便利店","纸袋有点湿，店员递来一个干净的袋子。"],
		[-1139.28,-342.12,"西七附近","阿炜核对了尾号，收下晚饭。"]]],
	["coach","最后一张图纸","借车的事，等你把图纸送到，再跟车主商量。","取走图筒",32,[
		[-1139.28,-342.12,"生活街取图","最后一张图印完了。纸卷好，别折。"],
		[-981.,-68.,"体育馆碰头","师兄接过图纸，给车主回了电话。"]]],
	["mei","留个背影","小满想和小伍在三饭前留张合照。站远一点，让两个人都进画面。","帮忙拍照",0,[[-1058.,-347.,"三饭 · 合照","两个人收到了照片。"]]],
	["wu","两种晚霞","从情侣身边出发，给小伍收集三处傍晚的颜色。","带上相机",32,[
		[-981.,-68.,"体育馆 · 相片","第一张收好。下一张去操场。"],
		[-675.,-8.,"中心田径场 · 相片","风比上一张大了。再去一趟湖边。"],
		[-406.,250.,"团结湖 · 相片","最后一张也拍到了。"]]],
	["qin","绕个弯","阿秦想跑一趟没有配送催促的路。你替他认认路。","路边出发",27,[
		[-1093.,-352.6,"西苑横路","沿街过去，前面还有一段长直道。"],
		[-1246.,-352.5,"西苑路口","骑过两排树，准备收尾。"],
		[-1484.,-346.2,"四饭路边","这次谁也没有催。"]]],
	["ling","隔页的电影票","电影票的主人给读书会留了三句谜语。","捡起书签",28,[
		[-337.,154.,"图书馆前","第一句是「我在看书，也在看你」。"],
		[-342.,-10.,"教六前","第二句是「课间十分钟，何止十分钟」。"],
		[-605.6,-335.65,"二饭广场","原来最后一句只是约饭。"]]],
	["he","社团招新片","阿禾在剪新生短片，想要三段生活区的空镜。","拍摄取景",35,[
		[-1093.,-342.,"三饭街景 · 相片","在伞下拍到几辆黄车。"],
		[-605.6,-335.65,"二饭 · 相片","把广场也收进来。"],
		[-337.35,-451.55,"一饭 · 相片","新片有了开头和结尾。"]]],
	["dao","东区的轮印","轮滑社散了，阿道想把一路听见的声音留在社刊里。","去听一听",29,[
		[-607.,-335.,"二饭外","头一个声音，食堂门口的车铃。"],
		[-337.35,-451.55,"一饭外","第二个声音，饭点走廊里的一句「走先啦」。"],
		[-332.,-256.,"东区宿舍","第三个声音，关电脑，收工。"]]],
	["yun","自习的另一面","电脑只剩下最后一点电。帮阿芸把笔记交到同学手里。","捎上笔记",42,[
		[-21.,94.,"教学一号楼","小梁正好在等，帮忙接了笔记。"],
		[-594.,30.,"文化活动中心","换回了本周的社团活动表。"],
		[-337.,154.,"图书馆前","阿芸给你在末页画了个笑脸。"]]],
	["ning","一饭到四饭","在四个食堂外各集一枚纪念印章，走完全程可留下一张卡片。","领取集印卡",62,[
		[-337.35,-451.55,"一饭","东一盖章，队伍比想象中短。"],
		[-605.6,-335.65,"二饭","东二盖章，广场的风吹得纸有点卷。"],
		[-1061.85,-329.12,"三饭","西三盖章，沿生活街继续走。"],
		[-1482.88,-341.95,"四饭","四枚都齐了。"]]],
	["kuan","开学第一天","没有校园导航的第一天，新生最想记住哪几个地方？","带路",51,[
		[-168.12,668.13,"工大广场","把校门拍给家里看。"],
		[-185.,327.,"创新大道","在树荫下歇了一会。"],
		[-337.,154.,"图书馆","找到借书的地方了。"],
		[-332.,-256.,"东区宿舍","到家了。"]]],
	["rong","别急着冲线","阿榕想确认练习路线是否通畅。用脚踏单车跑完一圈。","试骑一圈",43,[
		[-675.,-8.,"操场 · 出发","轮胎和链条都没问题。"],
		[-740.,87.,"篮球场","过一阵再来打球。"],
		[-981.,-68.,"体育馆","快到了，保持速度。"],
		[-675.,-8.,"操场 · 冲线","阿榕收到了你的记录。"]]]
]
const RACE=[[-1075.,-352.68],[-1115.,-352.61],[-1166.,-352.52],[-1221.,-352.5],[-1289.,-352.31],[-1354.,-352.2],[-1404.,-352.13],[-1476.,-352.05]]
const MARKET=Vector3(-1167.52,0.,-340.04)
var app
var aim:=Vector3.INF
var radius:=7.
var trial:=false
var index:=0
var stopwatch:=.0
var personal:=.0
var clock:=.0
var shop_left:=.0
var page:=0
var type:=""
var note:=""
var effects:=[]
var frame_now:=false
var shutter:=.0
var last_photo:ImageTexture
var catalog:=0
var album=preload("res://field_album.gd").new()
var last_shot:=""
var toast_timer:=0.
var crew_invited:=false
var route_preview:=-1
var latest_seen:=""
var mode_time:=0.
var rush_active:=false
var order:Array=[]
var pick_count:=0
var misses:=0
var remaining:=0.
var streak:=0
var rush_earned:=0
var latest_recipe:=""
var race_portion:=0.
var race_finish:=""
var jobs_offered:=false
var bag:Dictionary={}
var weather:=0.
var cycle:=0.
var screen_note:=""
var transit_note:=""
var stage_set:Dictionary={}
var zone:=""
var album_wait:=0.

func setup(scene):
	app=scene
	initialize()
func initialize():
	if not app.flags.has("journey"):app.flags["journey"]={"active":-1,"step":0,"done":[],"photos":0,"rush":0,"best":0.,"races":0,"stamps":[],"paused":[],"rewards":[]}
	bag=app.flags.journey
	album.attach(app,bag)
	last_photo=null
	album_wait=0.
	shutter=0.
	trial=false
	personal=float(bag.best)
	rush_active=false
	order.clear()
	set_aim()
func current()->int:return int(bag.get("active",-1))
func chapter()->Array:
	return CONTRACTS[current()] if current()>=0 and current()<CONTRACTS.size() else []
func marker()->Array:
	var task:=chapter()
	return task[5][int(bag.step)] if task.size()>0 else []
func offer(id:String)->String:
	for i in CONTRACTS.size():
		if CONTRACTS[i][0]==id:
			if i==current():return "继续 · "+CONTRACTS[i][1]
			if i in bag.done:return ""
			return CONTRACTS[i][1]
	return ""
func request(id:String):
	for i in CONTRACTS.size():
		if CONTRACTS[i][0]==id:route_preview=i;app.switch("pitch");return
func set_aim():
	var k:=marker()
	aim=Vector3.INF
	if trial:
		aim=Vector3(RACE[index][0],.01,RACE[index][1])
		app.mark("单车计时   %d / %d"%[index+1,RACE.size()],aim)
	elif k:
		aim=Vector3(k[0],app.land.height(k[0],k[1]),k[1])
		radius=15. if current() in [2,3,6] else 17. if current()>=4 else 5.3
		app.mark(k[2],aim)
func distance()->float:
	if not aim.is_finite():return INF
	return Vector2(aim.x-app.player.position.x,aim.z-app.player.position.z).length()
func open_contract():
	if route_preview<0:return
	if current()!=route_preview:
		if current()>=0:stash()
		bag.active=route_preview
		bag.step=0
		for p in bag.paused.duplicate():
			if p[0]==current():bag.step=p[1];bag.paused.erase(p)
	trial=false
	app.play()
	set_aim()
	app.say(chapter()[1]+"    /    "+marker()[2])
	app.sound.emit_fx("chime",app.player.position)
	app.write_save()
func stash():
	if current()<0:return
	bag.paused.append([current(),int(bag.step)])
	bag.active=-1
	bag.step=0
	if not trial:app.hud.radar.focus=Vector2.INF
	set_aim()
func reach():
	if trial or current()<0 or distance()>radius:return
	var step:=marker()
	var line:String=step[3]
	bag.step+=1
	if bag.step<chapter()[5].size():
		set_aim()
		app.say(line)
		app.sound.emit_fx("chime",app.player.position)
	else:
		var id:=current()
		var job:=chapter()
		if not id in bag.done:
			app.cash+=int(job[4])
			bag.done.append(id)
			app.town.favor(job[0],2)
			if job[0]=="coach":app.flags["driver_trust"]=true
			if id==2:
				app.town.favor("wu",2)
				app.stock[3]+=2
				line="小满收下照片，送了你两枚泡泡云。"
			else:line=job[1]+"   ·   已完成     + ¥ "+str(job[4])
			app.sound.emit_fx("coin",app.player.position)
		bag.step=0
		bag.active=-1
		set_aim()
		app.hud.radar.focus=Vector2.INF
		app.say(line)
	app.write_save()
func can_act()->bool:
	return not trial and current()>=0 and distance()<=radius
func hint()->String:
	if trial:return "%d / %d     %.1f 秒"%[index+1,RACE.size(),stopwatch]
	if not can_act():return ""
	var key:="互动" if app.mobile else "E"
	if current() in [2,3,6]:return "相机   ·   "+("使用" if app.mobile else "Q 拍摄") if app.equipped==2 else key+"  取出相机"
	if current()==11 and app.rider_kind()!="bicycle":return "换成脚踏单车骑完这段路线"
	return key+"   "+(chapter()[3] if bag.step==0 else marker()[2])
func press():
	if not can_act():return
	if current() in [2,3,6]:
		app.equipped=2
		app.say("调整构图，点使用拍照。" if app.mobile else "调整构图，按 Q 或左键拍照。")
	elif current()==11 and app.rider_kind()!="bicycle":app.say("这段要骑脚踏单车。")
	else:reach()

func start_course():
	var origin:=Vector3(-1043.2,.01,-352.65)
	if app.player.position.distance_to(origin)>32. or app.rider_kind()!="bicycle":
		app.mark("西苑单车赛起点",origin)
		app.play()
		app.say("到三饭前的横路，骑上脚踏单车再开始。")
		return
	index=0
	stopwatch=0.
	trial=true
	set_aim()
	app.play()
	app.say("西苑单车计时开始。沿路向西穿过光标。")
	app.sound.emit_fx("chime",app.player.position)
func end_course():
	trial=false
	var earned:=0
	if personal<=0. or stopwatch<personal-.05:
		earned=24 if personal<=0. else 13
		personal=stopwatch
		bag.best=personal
	bag.races+=1
	app.cash+=earned
	race_finish="本次 %.2f 秒    个人最佳 %.2f 秒"%[stopwatch,personal]
	if earned>0:race_finish+="    刷新纪录  + ¥ %d"%earned
	app.sound.emit_fx("coin" if earned>0 else "chime",app.player.position)
	app.hud.radar.focus=Vector2.INF
	set_aim()
	app.write_save()
	app.switch("finish_race")
func tick(dt:float):
	clock+=dt
	shop_left-=dt
	shutter-=dt
	album_wait-=dt
	if trial:
		if app.rider_kind()!="bicycle":
			app.say("已退出单车计时。")
			trial=false
			app.hud.radar.focus=Vector2.INF
			set_aim()
		else:
			stopwatch+=dt
			if distance()<5.03:
				index+=1
				if index>=RACE.size():end_course()
				else:
					set_aim()
					app.sound.emit_fx("tick",app.player.position,-1.)
	elif current() in [4,11] and can_act() and (current()!=11 or app.rider_kind()=="bicycle"):reach()
	var wet:float=app.land.wet
	cycle-=dt
	if cycle<0.:
		cycle=.7
		app.light.time_of_day(app.time,wet)
	for n in range(effects.size()-1,-1,-1):
		var fx:Dictionary=effects[n]
		fx.time+=dt
		var value:float=fx.time/fx.life
		if value>=1.:
			fx.mesh.queue_free()
			effects.remove_at(n)
			continue
		if fx.key==3:
			fx.mesh.position+=fx.v*dt
			fx.mesh.position.x+=sin(float(n)*.71+fx.time*3.7)*.23*dt
			fx.mesh.scale=Vector3.ONE*maxf(.008,fx.size*minf(1.,value*6.)*(1.-value*value))
		else:fx.mesh.scale=Vector3.ONE*maxf(.01,fx.size*value)
func mark_shop():
	app.play()
	app.mark("生活街便利店",MARKET)
	app.say("沿西苑横路向西，走近江叔就能买东西。")
func buy(slot:int,cost:int):
	if app.cash<cost:app.say("差 %d 元。可以在三饭帮忙接单。"%(cost-app.cash));return
	app.cash-=cost
	app.stock[slot]+=1
	app.equipped=slot
	app.sound.emit_fx("coin",app.player.position)
	app.say("已买入 "+app.gear[slot]+"    余额 ¥ "+str(app.cash))
	app.write_save()
func use():
	if shop_left>0. or app.state!="play":return
	var slot:int=app.equipped
	match slot:
		0:app.action("interact")
		1:app.switch("card")
		2:take_photo()
		3,4:
			if app.stock[slot]<=0:app.say("已经用完了。");return
			app.stock[slot]-=1
			pulse(slot)
			shop_left=1.03
			if app.stock[slot]<=0:app.equipped=0
		5:
			if app.stock[slot]<=0:return
			if app.player.health>99. and app.player.stamina>93.:app.say("还不饿，留着等会儿吃。");return
			app.player.health=minf(100.,app.player.health+18.)
			app.player.stamina=minf(100.,app.player.stamina+37.)
			app.stock[slot]-=1
			app.say("吃了便携餐，恢复了一些体力和身体状态。")
			app.sound.emit_fx("chime",app.player.position)
			if app.stock[slot]<=0:app.equipped=0

func pulse(slot:int):
	var w=app.player
	var mid:Vector3=w.position+w.forward()*1.14+Vector3.UP*(.029 if slot==4 else 1.21)
	var colors:=[Color("64d0ec"),Color("ecc9ff"),Color("f0d65b"),Color("9dfff0")]
	app.sound.emit_fx("bubbles" if slot==3 else "chime",mid,-2.)
	for i in (19 if slot==3 else 3):
		var blob:=MeshInstance3D.new()
		var mat:=StandardMaterial3D.new()
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color=Color(colors[i%4],.266 if slot==3 else .62)
		mat.emission_enabled=true
		mat.emission=colors[i%4]
		mat.emission_energy_multiplier=.66
		mat.roughness=.081
		mat.rim_enabled=true
		mat.rim=1.
		if slot==3:
			var mesh:=SphereMesh.new()
			mesh.radial_segments=16
			mesh.rings=9
			blob.mesh=mesh
		else:
			var mesh:=TorusMesh.new()
			mesh.inner_radius=.984
			mesh.outer_radius=1.
			mesh.rings=46
			mesh.ring_segments=7
			blob.mesh=mesh
		blob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blob.material_override=mat
		add_child(blob)
		blob.position=mid+Vector3(randf_range(-.37,.37),randf_range(-.206,.16),randf_range(-.41,.41)) if slot==3 else mid
		blob.scale=Vector3.ONE*.02
		effects.append({"mesh":blob,"v":Vector3(randf_range(-.43,.43),randf_range(.39,1.03),randf_range(-.42,.42)),"time":0.,"life":randf_range(1.88,4.1) if slot==3 else .81+i*.334,"size":randf_range(.09,.38) if slot==3 else 4.56,"key":slot})
	for p in app.town.people:
		if p.position.distance_to(w.position)>7.3 or not p.ready_body:continue
		p.smile=2.77
		p.attention=2.81
		if p.partner or p.role=="摄影社":p.speak("等一下，这个好看！")
	if slot==4 and app.town.near:
		var who:Dictionary=app.town.stats(app.town.near)
		who["plays"]=int(who.get("plays",0))+1
		if who.plays>2:app.patrol.start("bother",w.position)
func photo_center(target:Vector3)->bool:
	var cam:Camera3D=app.camera
	if cam.is_position_behind(target):return false
	var screen:Vector2=cam.unproject_position(target)
	var s:Vector2=app.hud.size
	if not Rect2(s*.06,s*.88).has_point(screen):return false
	return app.physics.ray(cam.position,target,2).is_empty()
func take_photo():
	if frame_now or album_wait>0.:return
	frame_now=true
	var caption:String=app.location_name()+"    ·    "+app.clock_str()
	var on_bridge:=bool(album.bridge_pose())
	var win:=false
	var pair:=false
	if current()==2:
		var a=app.town.group.mei
		var b=app.town.group.wu
		pair=a.position.distance_to(app.player.position)<18. and a.ready_body and b.ready_body and photo_center(a.position+Vector3.UP*1.35) and photo_center(b.position+Vector3.UP*1.35)
	elif current() in [3,6] and can_act():win=true
	var ui=app.hud
	ui.hide()
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	ui.show()
	if not img or img.is_empty():frame_now=false;return
	last_photo=ImageTexture.create_from_image(img)
	bag.photos+=1
	album_wait=.65
	album.capture(img,last_photo,caption,on_bridge)
	app.sound.emit_fx("tick",app.player.position,-1.)
	if pair or win:
		if pair:
			radius=50.
			app.sound.speak("pal_photoF",app.town.group.mei.position)
		reach()
	else:app.say("让两位同学都在画面里。" if current()==2 else "拍下了第 %d 张照片。"%bag.photos)
	frame_now=false
	shutter=.23

func new_order():
	var names:=["肠粉","炒饭","蒸饺","云吞","糖水","鸡蛋"]
	order.clear()
	var count:=2 if streak<3 else (3 if streak<7 else 4)
	for n in count:
		var k:=randi()%names.size()
		if n>0 and k==order[-1]:k=(k+1)%names.size()
		order.append(k)
	pick_count=0
	latest_recipe=""
	for k in order:latest_recipe+=names[k]+"   "
func begin_shift():
	var p:Vector3=app.player.position
	var goal:=Vector3(-1061.37,.1,-333.18)
	if p.distance_to(goal)>12.:
		app.play()
		app.mark("三饭门前  ·  李姨",goal)
		app.say("到三饭门前找到李姨，再接分餐的活。")
		return
	app.switch("rush")
	rush_active=true
	remaining=48.
	streak=0
	misses=0
	rush_earned=0
	new_order()
func tick_menu(dt:float):
	album.finish()
	if not rush_active or app.state!="rush":return
	remaining-=dt
	if remaining<=0.:
		rush_active=false
		bag.rush+=streak
		rush_earned=maxi(0,mini(52,streak*3-misses))
		app.cash+=rush_earned
		app.sound.emit_fx("coin",app.player.position)
		app.switch("rush_done")
		app.write_save()
func pick(n:int):
	if not rush_active:return
	if n!=order[pick_count]:
		misses+=1
		pick_count=0
		remaining-=1.25
		app.say("配错一项，重新看小票。")
		return
	app.sound.emit_fx("tick",app.player.position)
	pick_count+=1
	if pick_count==order.size():
		streak+=1
		app.sound.emit_fx("chime",app.player.position)
		new_order()

func handle(k:String)->bool:
	if album.handle(k):return true
	if k.begins_with("dish"):
		pick(k.right(1).to_int());return true
	if k.begins_with("route_"):
		route_preview=k.substr(6).to_int()
		app.switch("pitch")
		return true
	match k:
		"task_offer":request(app.town.peer.id)
		"accept":open_contract()
		"stash":
			stash()
			app.play()
			app.say("暂时放下了委托，进度保留在行程里。")
		"market":app.switch("market")
		"find_store":mark_shop()
		"race":start_course()
		"next_race":
			app.play()
			app.mark("西苑单车赛起点",Vector3(-1043.2,.1,-352.68))
		"shift":begin_shift()
		"bubble":buy(3,7)
		"echo":buy(4,12)
		"meal":buy(5,9)
		"bandage":
			if app.player.health>=99.:app.say("身体状态良好。")
			elif app.cash>=15:
				app.cash-=15
				app.player.health=minf(100.,app.player.health+38.)
				app.say("休息了一会儿，恢复了部分状态。")
				app.sound.emit_fx("coin",app.player.position)
			else:app.say("余额不足。")
		"use":use()
		"card":app.switch("card")
		"journal_tasks":catalog=0;app.switch("journal_tasks")
		"page_back":catalog=posmod(catalog-1,3)
		"page_next":catalog=posmod(catalog+1,3)
		"goals":
			set_aim()
			app.play()
		"visit":
			var host=app.town.group[CONTRACTS[route_preview][0]]
			app.mark(host.full+" · "+CONTRACTS[route_preview][1],host.position)
			app.play()
		"tools":app.switch("outings")
		"sun":
			app.time=8. if app.time>18.8 else 12.35 if app.time<10. else 16.95 if app.time<15. else 18.37 if app.time<18. else 20.17
			app.light.time_of_day(app.time,app.land.wet)
			app.say("切换时段   "+app.clock_str())
		"rain":
			app.land.rain(.0 if app.land.wet>.2 else .85)
			app.light.time_of_day(app.time,app.land.wet)
			app.say("云开了" if app.land.wet<.1 else "路面湿滑，注意减速。")
		"reset_ride":
			if app.driving():app.fleet.leave(true)
			app.player.place(app.player.recovery+Vector3.UP*.233,app.player.yaw)
			app.play()
		_:return false
	return true
func frame(ui):
	if shutter>0.:ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color(1.,1.,1.,shutter*1.5))
	if aim.is_finite() and distance()<(58. if trial else 32.):
		var point:=aim+Vector3.UP*(2.16+.124*sin(clock*3.))
		if not app.camera.is_position_behind(point):
			var p:Vector2=app.camera.unproject_position(point)
			var poly:=PackedVector2Array([p+Vector2(-12.,-12.),p+Vector2(0.,2.),p+Vector2(12.,-12.)])
			ui.draw_polyline(poly,ui.BLACK,9.,true)
			ui.draw_polyline(poly,ui.GOLD,5.,true)
	if app.equipped==2 and not app.driving():
		var center:Vector2=ui.size*.5
		var note:String=album.route_hint()
		if note!="":ui.center_text(note,center-Vector2(0.,ui.size.y*.283+24.),22,ui.GOLD,true)
		for x in [-1.,1.]:
			for y in [-1.,1.]:
				var c:=center+Vector2(x*ui.size.x*.282,y*ui.size.y*.283)
				ui.draw_polyline(PackedVector2Array([c-Vector2(x*36.,0.),c,c-Vector2(0.,y*36.)]),Color(1,1,1,.78),2.,true)

func view(ui,page_name:String):
	var s:Vector2=ui.size
	var c:=s*.5
	var g=app
	var ledger="余额  ¥ "+str(app.cash)
	match page_name:
		"journal":
			var text_left:="从三饭外开始。你可以随时离开，继续自由漫游。"
			var choices:=[]
			if current()>=0:
				text_left="进行中    "+chapter()[1]+"   /   "+marker()[2]
				choices.append(["goals","继续这段行程","定位"])
			choices.append_array([["journal_tasks","找人和接委托","%d / %d"%[bag.done.size(),CONTRACTS.size()]],["tools","街头活动","分餐 · 单车计时"],["find_store","生活街便利店","在地图上标记"],["card","校园卡与相册","记录"],["transport","选择车辆","脚踏单车 · 汽车"]])
			ui.sheet("自由漫游    /    "+ledger,"今天去哪儿？",text_left,choices)
		"journal_tasks":
			var entries:=[]
			for i in range(catalog*4,catalog*4+4):
				var job:Array=CONTRACTS[i]
				var hint2:String=app.town.group[job[0]].full
				for old in bag.paused:
					if old[0]==i:hint2="已暂停"
				if i==current():hint2="进行中"
				if i in bag.done:hint2="已完成"
				entries.append(["route_"+str(i),job[1],hint2])
			entries.append(["page_next","下一页","第 %d / 3 页"%(catalog+1)])
			ui.sheet("行程   /   %d 人认识了你"%app.flags.get("social",{}).size(),"同学的委托","选一个看看。可以同时保留多段进度。",entries,"回到行程")
		"pitch":
			var t:Array=CONTRACTS[route_preview]
			var p=app.town.group[t[0]]
			var options:=[]
			if route_preview==current():
				options=[["goals","继续",marker()[2]],["stash","先放一放","保留进度"]]
			elif route_preview not in bag.done:
				if app.town.is_close(p,5.31) or has_paused(route_preview):options.append(["accept","接下委托","¥ "+str(t[4]) if t[4]>0 else "朋友的礼物"])
				options.append(["visit","去找"+p.full,"地图定位"])
			ui.sheet("委托    /    "+p.full,t[1],t[2],options,"返回",str(t[5].size())+" 段路程  ·  "+("已完成" if route_preview in bag.done else "完成后会影响关系"))
		"outings":
			ui.sheet("自由活动","给自己找点乐子","在三饭接分餐兼职，或者骑上脚踏单车，挑战西苑横路。",[["shift","三饭分餐","48 秒一班"],["race","单车计时","个人最佳 %.2f 秒"%personal if personal>0 else "约 433 米"],["rain","天气","放晴" if app.land.wet>.2 else "下雨"],["sun","切换时段",app.clock_str()],["reset_ride","回到上一个落脚点","脱困"]],"返回")
		"market":
			ui.sheet("虚构小卖部    /    "+ledger,"生活街便利店","泡泡云会吸引同学合影。回声盒能发出彩色声波，反复打扰别人会引起投诉。",[["bubble","泡泡云","¥ 7"],["echo","回声盒","¥ 12"],["meal","便携餐","¥ 9"],["bandage","休息和补给","¥ 15"]],"离开","购物后自动装备，转盘里能切换。")
		"card":
			var cm:float=app.player.walk_meters
			var all:String="步行 %.2f 公里    骑行 %.2f 公里    驾驶 %.2f 公里"%[cm/1000.,app.fleet.wheel_distance/1000.,app.fleet.drive_distance/1000.]
			ui.sheet("个人记录    /    "+app.clock_str(),"我的大学城",all,[["album","相册",str(bag.photos)+" 张"],["journal_tasks","同学的委托","完成 "+str(bag.done.size())+" 份"],["tools","挑战和兼职","分餐 "+str(bag.rush)+" 份"]],"收好",ledger+"     认识 "+str(app.flags.get("social",{}).size())+" 人")
		"album":album.draw(ui)
		"keepsake":album.note(ui)
		"finish_race":ui.sheet("脚踏单车","抵达四饭",race_finish,[["next_race","再去起点","地图标记"]],"继续玩")
		"rush":
			ui.text("三饭分餐",Vector2(ui.inset,91.),37,ui.WHITE,true)
			ui.center_text("倒计时  %02d 秒     已交 %02d 份"%[maxi(0,ceili(remaining)),streak],Vector2(c.x,84.),30,ui.GOLD,true)
			ui.center_text("按小票从左到右选餐，点错扣时重来。",Vector2(c.x,184.),24,ui.SOFT,true)
			ui.center_text(latest_recipe,Vector2(c.x,267.),39,ui.WHITE,true)
			ui.center_text("%d / %d"%[pick_count,order.size()],Vector2(c.x,331.),23,ui.JADE,true)
			for i in 6:
				ui.flat_button("dish"+str(i),["肠粉","炒饭","蒸饺","云吞","糖水","鸡蛋"][i],Rect2(c.x-436.+(i%3)*300.,398.+floori(i/3.)*143.,268.,112.),false)
			ui.flat_button("back","放弃本班",Rect2(s.x-ui.inset-174.,s.y-117.,174.,68.),false)
		"rush_done":
			ui.sheet("小票交班","收工啦","完成 %d 份    错配 %d 次    结算 ¥ %d"%[streak,misses,rush_earned],[["shift","再来一班","48 秒"]],"离开")

func has_paused(which:int)->bool:
	for p in bag.paused:
		if p[0]==which:return true
	return false
