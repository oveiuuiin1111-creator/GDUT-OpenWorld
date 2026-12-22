extends Node3D
const Student=preload("res://student.gd")
var app
var people:Array[Student]=[]
var group:Dictionary={}
var near:Student
var peer:Student
var invite:Student
var wait:=.0
var recent_id:=""
var t:=.0
var chat:=""
var partner_text:=""
var tag:=""
var complaint:=.0
var trauma:=.0
var following:=""
var labels=[]
var partner_id:=""
var mode:=""
var crew:=[]
var shifts:={}
const CAST=[
	["tang","阿棠","跑腿搭档","zhou","368381",1.12,[[-1046.4,-346.91],[-1043.14,-346.68],[-1047.28,-347.3]]],
	["coach","陈一帆","车主","yu","558996",1.03,[[-1037.63,-348.17],[-1039.37,-347.8]]],
	["mei","小满","摄影社","xia","ad5263",1.09,[[-1058.4,-347.2],[-1071.1,-347.53],[-1055.1,-347.1]]],
	["wu","小伍","篮球队","lin","566e9d",1.09,[[-1058.68,-346.41],[-1071.4,-346.73],[-1055.37,-346.36]]],
	["qin","阿秦","骑手","yu","e0af45",1.4,[[-1074.17,-333.4],[-1078.56,-333.44],[-1082.33,-333.4]]],
	["he","阿禾","摄影社","zhou","678496",1.42,[[-1025.66,-347.43],[-1030.88,-347.57],[-1041.55,-347.27]]],
	["ling","阿柠","读书会","xia","845e76",1.16,[[-1091.6,-347.4],[-1094.77,-347.46],[-1102.46,-347.7]]],
	["lin","江叔","店员","yu","495145",1.2,[[-1167.52,-340.04]]],
	["wei","阿炜","维修师傅","lin","4a7773",1.09,[[-1139.28,-342.12],[-1142.04,-342.07]]],
	["li","李姨","餐厅阿姨","xia","ac2838",1.01,[[-1061.37,-333.18],[-1058.41,-333.15]]],
	["cai","小蔡","乐队鼓手","yu","6b6d88",1.28,[[-1184.45,-343.48],[-1199.85,-343.39]]],
	["yun","阿芸","读书会","zhou","87384e",1.27,[[-337.81,155.63],[-331.24,155.18],[-341.5,155.23]]],
	["dao","阿道","轮滑社","yu","6a825a",1.53,[[-601.42,-336.68],[-613.51,-336.89]]],
	["rong","阿榕","田径队","lin","922f32",1.01,[[-675.,-8.],[-667.,-8.2]]],
	["ning","阿宁","志愿者","xia","4369a7",1.19,[[-339.25,-451.35],[-334.41,-451.28]]],
	["kuan","阿宽","摄影社","lin","517854",1.27,[[-178.71,641.36],[-163.14,641.27]]],
	["song","宋师兄","车主","yu","4e5c8b",1.06,[[-332.41,-159.32]]],
	["yi","阿意","志愿者","zhou","9e5482",1.32,[[-1482.95,-342.4],[-1494.32,-342.76]]],
	["ji","季老师","值班员","yu","393e50",1.24,[[-1090.18,-333.12]]],
	["yuan","阿圆","篮球队","xia","bd7465",1.27,[[-740.,87.],[-735.3,86.8]]],
	["zeng","曾仔","骑手","lin","f3ca1e",1.23,[[-1045.21,245.73],[-1041.83,245.28]]],
	["liang","小梁","电协","yu","7d6543",1.29,[[-21.,94.41],[-28.77,94.07]]]
]
const LINES={
	"tang":["你带校园卡了吗？我出门三次，三次都以为塞在手机壳里。","西区的黄车，第一辆座太高，第二辆座还是太高。","你上次提到的那家店，我去试了。老板没记住我，倒记得你的口味。"],
	"coach":["我答应帮同学把图纸送过去，临出发才发现车钥匙在裤兜。另一条裤子。","学设计最怕一句话。老师说，方向挺好，再想想。","车里还有两把伞。下次下雨，直接过来拿。"],
	"mei":["小伍说他不会拍照，倒是会把我拍成两米八。","我和他约在三饭碰头，结果一个等在门里，一个等在门外。","拍我们的背影吧。今天我们俩的头发都有自己的想法。"],
	"wu":["她刚问我晚饭吃什么。我说随便。现在我有三十秒补救。","投篮可以打铁，拍她的时候手一定要稳。","小满做的相册里，你那张放在了第一页。"],
	"qin":["你走过那条路吗？看着平缓，车篮里的汤可有自己的想法。","袋子里的饭都凉不了，就是我那碗面又坨了。","有空跟我走一趟南亭？这回不接单。"],
	"ling":["我借到一本书，里面夹着张去年的电影票。","我拿电影票当书签，也许就是上一个人这么干的。","读书会今天不聊书，聊怎么把看过两页的书还回去。"],
	"li":["刚下课吧？拿稳餐盘，慢慢走。","上次打的饭够不够？下一锅马上就好。","行啦，我记得你。今天不要葱，对吧？"],
	"yun":["周围越安静越听得清肚子叫。你说怎么办？","还书的同学在书里留了一句，别再熬夜了。","你推荐的那本书，我看到第三章了。"],
	"ji":["今天的演练可以自己选，想休息就先去吃饭。","有事先停一停，好好说。","上回你愿意帮忙，大家都记着呢。"]
}
func setup(game):
	app=game
	var cast:Array=CAST.duplicate()
	if FileAccess.file_exists("res://data/walkers.geom"):cast.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://data/walkers.geom")))
	for info in cast:
		var p:=Student.new()
		add_child(p)
		p.setup(app,info)
		people.append(p)
		group[p.id]=p
	group.mei.partner=group.wu
	group.wu.partner=group.mei
	group.tang.wait=8.4
	group.coach.wait=5.
	for p in people:
		if not p.circuit and p.position.distance_to(app.player.position)<39.:p.attach()
	refresh_pins()

func refresh_pins():
	var pins=app.hud.radar.pins
	pins.clear()
	for p in people:
		if not p.circuit and p.role in ["店员","维修师傅","餐厅阿姨","摄影社","跑腿搭档","志愿者","车主","值班员"]:
			pins.append({"place":Vector2(p.home.x,p.home.z),"color":Color("ffd966") if p.role in ["店员","餐厅阿姨"] else Color("82daba"),"label":p.role+" · "+p.full,"key":p.id})

func stats(p:Student)->Dictionary:
	if not app.flags.has("social"):app.flags["social"]={}
	if not app.flags.social.has(p.id):app.flags.social[p.id]={"met":0,"talk":0,"bond":0,"day":0,"topic":-1.,"helped":false}
	return app.flags.social[p.id]

func favor(id:String,n:int)->void:
	var r=stats(group[id])
	r.bond=clampi(r.bond+n,-2,6)

func is_close(p:Student,dist:=3.04)->bool:
	return app.player.position.distance_to(p.position)<dist

func tick(dt:float):
	t+=dt
	complaint-=dt
	trauma-=dt
	wait-=dt
	near=null
	var w=app.player
	var best:=3.58
	var allow_attach:=true
	for p in people:
		if p.circuit:
			if not p.circuit.available(p,t,allow_attach or p.ready_body):continue
			if not p.ready_body:allow_attach=false
		p.wander(dt)
		if not p.ready_body or not p.visible:continue
		var delta:Vector3=p.position-w.position
		var d:=delta.length()
		if d>9.7:continue
		if app.driving():
			var v=w.riding
			if absf(v.speed)<1.5:continue
			var lp:Vector3=v.to_local(p.position)
			var half_w:float=.963 if v.car else .372
			var half_l:float=2.282 if v.car else .911
			var front:float=lp.z*signf(v.speed)
			if absf(lp.y)>1.35:continue
			if absf(lp.x)<half_w+.133 and absf(lp.z)<half_l+.115 and p.hit_timer<=.0 and trauma<=0.:
				p.engage("struck",v.position)
				p.speak("啊！有人受伤了！","collision"+p.sex)
				for q in people:
					if q!=p and is_close(q,17.3):q.engage("startled",p.position)
				app.sound.emit_fx("bump",p.position,-4.)
				app.flags["hurt_id"]=p.id
				app.patrol.start("people",p.position,absf(v.speed))
				v.speed*=.33 if v.car else .03
				v.vel=v.forward()*v.speed
				trauma=1.15
			elif front>0. and front<half_l+2.26 and absf(lp.x)<half_w+1.04 and p.react<0. and p.fear<0.:
				if wait<=0.:
					p.speak("小心！","nearMiss"+p.sex)
					wait=3.2
				p.engage("startled",v.position)
			continue
		var dot:float=w.forward().dot(delta.normalized())
		var score:float=d+.79*(1.-dot)
		if score<best and (d<1.32 or dot>-.09):
			if app.physics.ray(w.position+Vector3.UP*1.46,p.position+Vector3.UP*1.47,2).is_empty():
				near=p
				best=score
	if invite and invite.position.distance_to(w.position)>69.:
		invite.invited=false
		invite=null
		app.say("同伴落在后面了，已经回去忙自己的事。")

func witness(point:Vector3):
	for p in people:
		if p.ready_body and p.visible and p.position.distance_to(point)<11.5:
			p.engage("report",point)
			if p.role=="车主":p.speak("喂，那是我的车！")

func render_cues(ui):
	var hero=app.player
	for p in people:
		if p.cue_left<=0. or not p.visible or not p.ready_body:continue
		if not is_close(p,16.2):continue
		var aim:Vector3=p.position+Vector3.UP*(1.93-.25*p.shock)
		if app.camera.is_position_behind(aim):continue
		var k:Vector2=app.camera.unproject_position(aim)
		var span:float=ui.regular.get_string_size(p.cue,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+37.
		if k.x<span*.5 or k.x>ui.size.x-span*.5 or k.y<131. or k.y>ui.size.y-121.:continue
		ui.rounded(Rect2(k-Vector2(span*.5,23.),Vector2(span,46.)),Color(.03,.045,.047,.82),11)
		ui.center_text(p.cue,k,21,ui.WHITE)

func discuss(who:Student):
	peer=who
	if peer.ready_body:peer.model.detail(false)
	var s:=stats(peer)
	var bond:int=s.bond
	peer.attention=4.3
	if not peer.circuit or not peer.circuit.cycling:peer.face(app.player.position-peer.position,.6)
	var known:=int(s.met)>0
	s.met+=1
	var hello:=""
	if peer.down>0. or app.flags.get("hurt_id","")==peer.id:
		chat="先帮我叫人来好吗？我想坐一会儿。"
	elif peer.concern>0. or bond<0:
		chat="刚才吓了我一跳，先给我留点空间。"
	elif peer.role=="店员":
		chat="带饭还是来看看新到的小玩意？"
	elif peer.role=="维修师傅":
		chat="车况还行吗？要补胎、看刹车，都可以来找我。"
	elif peer.role=="值班员":
		chat="安全演练是自愿参加的。带违禁物品进入的模拟结局会直接结束本局。"
	elif peer.circuit:
		var number:=2 if known and (s.day!=app.day or s.talk>0) else 0
		hello="chat_"+peer.id+"_"+str(number)
		chat=app.spoken_text(hello)
	elif peer.partner:
		chat=LINES[peer.id][int(s.talk)%3]
	elif known and s.day!=app.day:
		chat="你又来啦。今天打算去哪儿？"
		hello="pal_wave"+peer.sex
	elif LINES.has(peer.id):
		chat=LINES[peer.id][2 if bond>=3 else int(s.talk)%2]
	else:
		chat="刚好碰见你。我们社团的事，要不要听听？" if not peer.job else "我刚好有空。要我搭把手吗？"
	s.day=app.day
	peer.talk=2.7
	peer.smile=.0 if peer.concern>0. else 2.5
	if hello!="":app.sound.speak(hello,peer.position,true)
	partner_text="和"+peer.partner.full+"一起散步" if peer.partner else ""
	tag="初次见面" if not known else "老朋友" if bond>=3 else "有点尴尬" if bond<0 else "见过几次"
	mode="talk"
	app.switch("talk")

func smalltalk():
	var r:=stats(peer)
	var n:int=r.talk
	r.talk+=1
	if float(r.topic)<0. or t-float(r.topic)>40.:
		r.topic=t
		favor(peer.id,1)
	var id:=peer.id
	var topic:=""
	if peer.circuit and n%3!=2:
		topic="chat_"+id+"_"+str(1 if n%3==0 else 2)
		chat=app.spoken_text(topic)
		if n%3==0:r["landmark"]=true
		peer.speak(chat,topic,true)
	elif LINES.has(id) and n%3!=2:
		var a:Array=LINES[id]
		chat=a[(n+1)%a.size()]
		peer.speak(chat)
	else:
		var hour:float=app.time
		var k:="night" if hour<5.4 or hour>=21. else "dawn" if hour<8. else "class" if hour<11. else "lunch" if hour<13. else "noon" if hour<16. else "even"
		if app.land.wet>.4:k="drizzle"
		if n%2==0:
			var index:int={"篮球队":5,"田径队":3,"摄影社":0,"乐队鼓手":1,"电协":2,"读书会":4}.get(peer.role,(peer.role_index+n)%6)
			k="club"+str(index)
		topic="pal_"+k+peer.sex
		chat=app.spoken_text(topic)
		peer.speak(chat,topic,true)
	peer.smile=2.9
	mode="reply"
	app.switch("talk")

func invite_peer():
	if peer==invite:
		invite.invited=false
		invite=null
		app.play()
		peer.speak("下次再见！","pal_bye"+peer.sex)
		return
	var r:=stats(peer)
	if peer.job or peer.partner or peer.concern>0. or r.bond<1:
		chat="我还在等人。陪我说两句就好。" if not peer.partner else "我答应陪"+peer.partner.full+"走回去。要不先帮我们拍张合影？"
		mode="reply"
		app.switch("talk")
		return
	if invite:invite.invited=false
	invite=peer
	peer.invited=true
	app.play()
	peer.speak("走，陪你一起。","pal_meet"+peer.sex)
	peer.smile=3.5

func handle(k:String)->bool:
	match k:
		"chat":smalltalk()
		"local_direction":
			if peer and peer.circuit and app.state=="talk":
				var mark:Array=app.guide.PLACES[peer.circuit.pin]
				app.mark(mark[0],mark[2])
				app.play()
				app.say(peer.full+"帮你标记了"+str(mark[0])+"。")
				app.write_save()
		"join":invite_peer()
		"finish_talk":
			app.play()
			peer.smile=3.1
			peer.speak("回头见。")
		"sorry":
			peer.concern=0.
			peer.fear=0.
			favor(peer.id,1)
			app.play()
			peer.speak("下次先问一声。","peace"+peer.sex)
		"assist":
			app.flags["helped_person"]=true
			app.flags["hurt_id"]=""
			peer.down=0.
			peer.concern=3.
			app.play()
			peer.speak("有人来帮忙了，谢谢。")
			app.say("同伴留下照应，事故仍需处理。")
		"rude":
			favor(peer.id,-1)
			app.play()
			peer.engage("startled",app.player.position)
			peer.speak("我不想这样，别闹了！","shout"+peer.sex)
			complaint=18.
			if int(stats(peer).bond)<-1 or peer.role=="店员":app.patrol.start("dispute",peer.position)
		"practice":app.switch("practice")
		"demo_end":app.patrol.finish("模拟演练 · 违禁物品","roundEntry")
		"demo_ok":
			app.play()
			app.flags["practice"]=true
			peer.speak("演练完成，祝你玩得开心。")
		_:return false
	return true

func panel(ui,page:String)->bool:
	if page=="practice":
		ui.sheet("虚构安全演练","在入口作出选择","这是一次虚构剧情。选择携带违禁物品的演练，会被当场带离并结束本局。",[["demo_ok","先交出物品","完成演练"],["demo_end","模拟携带违禁物品进入","结束本局"]],"不参加")
		return true
	if page!="talk" or not peer:return false
	var options:Array=[]
	if peer.down>0. or app.flags.get("hurt_id","")==peer.id:
		options.append(["assist","联系同伴留下照顾","帮助受伤的同学"])
	elif peer.concern>0.:
		options.append(["sorry","为刚才的事道歉"])
	else:
		if peer.role=="店员":options.append(["market","看看货架","小卖部"])
		elif peer.role=="维修师傅":options.append(["repair","修理受损的车辆","按车况计费"])
		elif peer.role=="餐厅阿姨":options.append_array([["meal","带一份饭","¥ 9"],["shift","帮忙分餐","兼职"]])
		elif peer.role=="值班员":options.append(["practice","参加安全演练","可选"])
		else:
			var offer:String=app.offer_for(peer.id)
			if not offer.is_empty():options.append(["task_offer",offer,"委托"])
		if mode!="reply":options.append(["chat","聊聊近况" if stats(peer).met>1 else "认识一下",""])
		if peer.circuit and stats(peer).get("landmark",false):
			options.append(["local_direction","标在地图上",app.guide.PLACES[peer.circuit.pin][0]])
		if not peer.job and (not peer.circuit or (not peer.circuit.cycling and peer.circuit.home_floor==0. and peer.role!="街坊")):
			options.append(["join","先各自逛逛" if invite==peer else "要一起走吗？"])
		if mode=="reply":options.append(["finish_talk","回头见"])
		options.append(["rude","故意找茬","会影响关系"])
	var under:=partner_text if partner_text!="" else ("已见过 %d 次"%stats(peer).met if int(stats(peer).met)>1 else "")
	var line=chat
	if line.length()>43:line=line.substr(0,42)+"\n"+line.substr(42)
	ui.talk_sheet(peer.role+"    /    "+tag,peer.full,line,options,under)
	return true

func restart():
	invite=null
	near=null
	peer=null
	for p in people:
		p.invited=false
		p.position=p.home
		p.position.y=app.land.height(p.home.x,p.home.z)+.05
		p.fear=0.
		p.down=0.
		p.shock=0.
		p.concern=0.
		p.cue_left=0.
		p.current=1 if p.path.size()>1 else 0
		p.wait=3.9
		if p.circuit:p.circuit.reset(p)

func conversation(dt:float):
	var p=peer
	if not p or not p.ready_body:return
	var w=app.player
	var cam:Camera3D=app.camera
	var focus:Vector3=p.position+Vector3.UP*(1.359*p.base_body_scale)
	var point:Vector3=w.position+Vector3.UP*1.597
	var dir:=focus-point
	dir.y=0.
	if dir.length_squared()<.08:dir=w.forward()
	dir=dir.normalized()
	var look:=Vector3(dir.z,0.,-dir.x)
	cam.set_cull_mask_value(2,false)
	w.visible=false
	cam.near=.059
	var dist:float=Vector2(focus.x-point.x,focus.z-point.z).length()
	var h:float=clampf(rad_to_deg(2.*atan(.775/maxf(.55,dist))),32.,63.)
	var center:=focus-look*clampf(.33*dist,.315,.628)
	cam.global_position=point
	cam.look_at(center)
	cam.fov=lerpf(cam.fov,h,1.-exp(-dt*9.))
	var glance:=.08*sin(p.model.idle_clock*2.7)
	if p.circuit and p.circuit.cycling:
		p.circuit.roll_bike(p,0.,0.,dt)
		glance+=clampf(angle_difference(p.yaw,atan2(-dir.x,-dir.z)),-.91,.91)
	else:
		p.face(w.position-p.position,dt)
		p.model.rotation.y=p.yaw
	p.talk=maxf(0.,p.talk-dt)
	p.model.talking=move_toward(p.model.talking,1. if p.talk>0. else 0.,dt*6.)
	p.model.smiling=move_toward(p.model.smiling,.53 if p.smile>0. else 0.,dt*3.)
	p.model.face_yaw=lerpf(p.model.face_yaw,glance,dt*5.)
	p.model.face_pitch=.034*cos(p.model.idle_clock*5.)*p.model.talking
	p.model.update_pose(dt,0.,0.)
