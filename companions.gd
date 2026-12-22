extends Node3D
## Original characters. People in the supplied photos are not used as models.
const Person=preload("res://study_pose.gd")
const SEATS="res://data/people_places.geom"
var app
var people:Array[Person]=[]
var by_id:Dictionary={}
var occupied:Dictionary={}
var close:Person
var speaking:Person
var text_line:=""
var cell:=Vector2i(99999,99999)
var cells:Dictionary={}
var local_people:Array[Person]=[]
var last_hour:=-1
var last:=Vector3.INF
var voice:=""
var record:Dictionary={}
var talk_left:=0.
var linked:=false

func register(row:Array):
	var p:=Person.new()
	add_child(p)
	p.bind(row,app.mobile)
	people.append(p)
	by_id[p.key]=p
	var pos:Vector2i=key_at(p.origin)
	if not cells.has(pos):cells[pos]=[]
	cells[pos].append(p)

func setup(game):
	app=game
	var door:Vector3=app.homes.door
	register(["han","key",door+Vector3(-.848,.0,3.871),-1.615,.497,.755,.381,"yu","222838","小晗","",0.,[10,13,15,20,21,24]])
	register(["an","key",door+Vector3(.877,.0,1.068),1.623,.497,.755,.378,"lin","8397ab","阿安","",0.,[7,10,12,15,18,24]])
	if FileAccess.file_exists(SEATS):
		for raw in JSON.parse_string(FileAccess.get_file_as_string(SEATS)):
			var data:Array=raw
			var p:Array=raw[2]
			data[2]=Vector3(p[0],p[1],p[2])
			register(data)
	linked=true
	reset()
func reset():
	speaking=null
	close=null
	cell=Vector2i(99999,99999)
	for s in local_people:s.visible=false
	local_people.clear()
	occupied.clear()
	last_hour=-1
	last=Vector3.INF
	if not app.flags.get("study",null) is Dictionary:app.flags["study"]={}
	record=app.flags.study
	talk_left=0.
	if not record.has("talks"):record.talks={}
func key_at(at:Vector3)->Vector2i:return Vector2i(floori(at.x/39.),floori(at.z/39.))
func is_available(p:Person,hour:int)->bool:
	if p.config.size()<13:return true
	var times:Array=p.config[12]
	for i in range(0,times.size()-1,2):
		if hour>=times[i] and hour<times[i+1]:return true
	return false
func scan(at:Vector3):
	var idx:=key_at(at)
	var hour:=int(app.time)
	if cell!=idx:
		cell=idx
		for p in local_people:
			p.visible=false
			if at.distance_squared_to(p.origin)>196.:occupied.erase(p.key)
		local_people.clear()
		for x in [-1,0,1]:
			for z in [-1,0,1]:
				var n:=cell+Vector2i(x,z)
				if cells.has(n):local_people.append_array(cells[n])
	for p in local_people:
		var dd:=at.distance_squared_to(p.origin)
		var nearby:=dd<724. and absf(at.y-p.origin.y)<4.77
		if not nearby:
			occupied.erase(p.key)
			p.visible=false
			continue
		# Hold the current roster inside the room. Changes are made away from view.
		if not occupied.has(p.key) or dd>196. or absf(hour-last_hour)>1:
			occupied[p.key]=is_available(p,hour)
		if not occupied[p.key]:p.visible=false
	last=at
	last_hour=hour
func step(dt:float):
	if not linked or not app.ready_to_play:return
	if app.state not in ["play","arriving","roomdesk","study_talk","food_order","talk","pause"]:
		return
	var at:Vector3=app.player.position
	if last.distance_squared_to(at)>2.56 or last_hour!=int(app.time):scan(at)
	var wake:=0
	var best:=2.58
	var candidate:Person
	var eye:Vector3=app.camera.global_position
	talk_left-=dt
	for p in local_people:
		if not occupied.has(p.key) or not occupied[p.key]:continue
		var d:=p.position.distance_to(at)
		var y:=absf(p.position.y-at.y)
		var addressing:bool=speaking==p and app.state=="study_talk"
		if not addressing and (d>25.4 or y>4.331 or (app.mobile and d>17.9)):
			p.visible=false
			continue
		if p.activity=="key":
			if not app.homes.in_room(at) and (at.distance_squared_to(app.homes.door)>61. or at.z>app.homes.door.z+.28):
				p.visible=false
				continue
		elif d>7. and app.camera.is_position_behind(p.head_center):
			p.visible=false
			continue
		# Hidden or distant seats must not spend the one new avatar allowed
		# per physics tick, otherwise a later seat could starve permanently.
		if not p.initialized:
			if wake>0:continue
			wake+=1
		var working:bool=app.living.data.get("desk",true)
		var distance:float=d
		if y>2.3:distance=maxf(15.,distance)
		p.near_update(dt,distance,eye,addressing,app.sound.vo_key==voice and talk_left>0. and p==speaking,working)
		if y>.58 or d>3.4 or p.activity=="counter" or app.driving():continue
		var delta:Vector3=p.position-at
		delta.y=0.
		var angle:float=app.player.forward().dot(delta.normalized())
		var score:float=d+(1.-angle)*.47
		var room:bool=p.activity=="key"
		if room:
			if not app.homes.in_room(at):continue
			score*=.41
		if score<best and (room or angle>.052):
			if room or app.physics.ray(at+Vector3.UP*1.47,p.head_center,2).is_empty():
				candidate=p
				best=score
	close=candidate

func can_talk()->bool:
	return is_instance_valid(close) and close.visible and not app.driving() and app.alert<=0 and not app.tasks.trial
func person_name()->String:return str(close.config[9]) if can_talk() else ""
func begin_chat(which:Person):
	if not which or not which.visible:return
	speaking=which
	var id:=which.key
	var talks:Dictionary=record.talks
	var count:=int(talks.get(id,0))
	var line_id:="chat_"+id+str(posmod(count,3))
	if id in ["han","an"]:
		if id=="an" and app.time>=7. and app.time<8.91 and count%3==0:line_id="chat_morning"
		elif id=="han" and int(app.living.data.collect)==1 and count%2==0:line_id="chat_laundry"
		elif not app.living.data.desk:line_id="chat_"+id+"_rest"
		elif int(app.living.data.collect)==2:line_id="chat_"+id+"_fold"
		elif app.land.wet>.2:line_id="chat_"+id+"_wet"
	if not app.lines.phrases.has(line_id):line_id=generic_line(which,count)
	talks[id]=count+1
	say_line(line_id)
	app.switch("study_talk")

func frame(dt:float):
	if not speaking or not speaking.initialized:return
	var cam:Camera3D=app.camera
	app.player.visible=false
	cam.set_cull_mask_value(2,false)
	var focus:Vector3=speaking.head_center+Vector3.UP*.008
	var pt:Vector3=app.player.position+Vector3.UP*1.485
	var delta:=focus-pt
	if delta.length()<.15:return
	var right:=delta.cross(Vector3.UP).normalized()
	if right.length_squared()<.25:return
	# Keep the visitor's eye inside the aisle. Fill the left pane with the speaker.
	cam.near=.053
	cam.global_position=pt
	cam.look_at(focus+right*maxf(.14,.50*delta.length())-Vector3.UP*.06)
	cam.fov=lerpf(cam.fov,clampf(65.-(delta.length()-1.)*17.,44.5,66.),1.-exp(-dt*6.4))
func say_line(id:String):
	voice=id
	text_line=app.spoken_text(id) if app.lines.phrases.has(id) else "刚好歇一会儿。今天过得怎么样？"
	if app.sound.speak(id,speaking.head_center,true):talk_left=app.sound.vo_left
	else:talk_left=2.81
func generic_line(person:Person,n:int)->String:
	if person.activity=="service":return "chat_service"+str(posmod(n,3))
	var voice_kind:="F" if person.config[7] in ["xia","zhou"] else "M"
	return "chat_"+person.activity+voice_kind+str(posmod(n+person.identity,4))
func action(k:String)->bool:
	if k=="dorm_chat" and app.state=="roomdesk":
		if can_talk():begin_chat(close)
		else:app.play()
		return true
	if app.state!="study_talk":return false
	if k=="study_done":
		app.play()
		app.write_save()
		return true
	if k=="study_more":
		var who:Person=speaking
		if who:
			var n:=int(record.talks.get(who.key,1))
			var id:="chat_"+who.key+str(posmod(n,3))
			if not app.lines.phrases.has(id):id=generic_line(who,n)
			record.talks[who.key]=n+1
			say_line(id)
		return true
	return false
func panel(ui,page:String)->bool:
	if page!="study_talk" or not speaking:return false
	var who:Person=speaking
	var place:="西七四楼    /    室友" if who.activity=="key" else ("图书馆    /    自习" if who.activity in ["study","service"] else "饭堂    /    同学")
	var opts:=[["study_more","再聊两句"],["study_done","回头见"]]
	if who.activity=="key":opts.insert(1,["postcard",app.tasks.album.title(),"四楼天桥"])
	ui.talk_sheet(place,who.config[9],text_line,opts,app.clock_str())
	return true
