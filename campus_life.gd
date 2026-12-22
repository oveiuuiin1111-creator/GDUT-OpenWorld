extends RefCounted
## Optional West Seven slice of life. All inventory stays in the current profile.
const LAUNDRY=Vector3(-1122.9,10.57,-374.411)
const COLORS=["dde0d2","327779","dd8a47","5b7093"]
const SHIRTS=["米白","松柏绿","木棉橙","晚风蓝"]
var app
var data:Dictionary={}
var spots:Array=[]
var counter:=[]
var menu_items:=[]
var nearest:=-1
var last_scan:=Vector3.INF
var current_key:=""
func setup(game):
	app=game
	spots=app.halls.activity_spots()
	reset()
func reset():
	if not app.flags.has("living"):
		app.flags["living"]={"fan":true,"desk":true,"curtain":true,"collect":0,"shirt":0,"stamps":[],"meals":0,"spent":0}
	data=app.flags.living
	if app.company.linked:app.company.reset()
	for k in ["fan","desk","curtain"]:
		if not data.has(k):data[k]=true
	current_key=""
	nearest=-1
	last_scan=Vector3.INF
	visual()
func visual():
	if app.room.has_method("set_living"):app.room.set_living(data)
	var id:=clampi(int(data.get("shirt",0)),0,COLORS.size()-1)
	if app.player.avatar.items.has("shirt"):
		app.player.avatar.items.shirt.material_override.set_shader_parameter("dye",Color(COLORS[id]))
	var on_rack:=int(data.get("collect",0))<2
	app.homes.set_linen(on_rack)
func worn()->String:return SHIRTS[clampi(int(data.get("shirt",0)),0,SHIRTS.size()-1)]
func room_mode()->bool:
	return app.homes.in_room(app.player.position)
func check():
	var p:Vector3=app.player.position
	if last_scan.distance_squared_to(p)<.021:return
	last_scan=p
	nearest=-1
	current_key=""
	if app.driving():return
	var active:=int(data.get("collect",0))
	if room_mode():
		var rel:Vector3=p-app.homes.door
		if rel.z>.588:current_key="room"
		return
	if p.distance_squared_to(LAUNDRY)<4.122 and active<2:
		current_key="rack"
		return
	var low:=2.93
	for i in spots.size():
		var s:Array=spots[i]
		if s.size()<6 or absf(p.y-s[2])>1.08 or str(s[0]).begins_with("lib"):continue
		var d:=p.distance_squared_to(Vector3(s[1],s[2],s[3]))
		if d<low:
			low=d
			nearest=i
	if nearest>=0:current_key="food"
func can_act()->bool:
	check()
	return not current_key.is_empty() and not app.driving() and not app.tasks.trial
func tip()->String:
	if not can_act():return ""
	var key:="互动  " if app.mobile else "E  "
	match current_key:
		"room":return key+("放好收回的衣物" if int(data.collect)==2 else "寝室书桌")
		"rack":return key+"收回自己的衣物"
		"food":return key+str(spots[nearest][5])+"  ·  点单"
	return ""
func activate():
	if not can_act():return
	match current_key:
		"room":app.switch("roomdesk")
		"rack":
			data.collect=2
			visual()
			app.sound.emit_fx("chime",app.player.position)
			app.say("衣物收好了。进西七，在楼梯间左转，沿走廊回寝室。")
			app.write_save()
			last_scan=Vector3.INF
		"food":
			counter=spots[nearest]
			menu_items=menu(str(counter[0]),str(counter[5]))
			app.switch("food_order")
func menu(id:String,title:String)->Array:
	var t:=title+id
	if "茶饮" in t or "tea" in t or "水吧" in t or "饮品" in t or "coffee" in t:
		return [["柠檬茶",6,21,0],["凉白开",0,4,0],["金桔冰茶",8,27,1]]
	if "烘焙" in t or "bake" in t:
		return [["菠萝包",5,22,6],["牛奶面包",6,25,7],["打包面包",8,0,0]]
	if "水果" in t or "fruit" in t:
		return [["西瓜切盒",6,22,3],["时令水果捞",9,31,5],["酸奶果杯",8,26,6]]
	if "早茶" in t or "点心" in t:
		return [["虾饺",9,26,5],["蒸排骨",12,32,8],["艇仔粥",7,25,5]]
	if "粉" in t or "面食" in t or "noodle" in t:
		return [["汤粉",8,36,9],["牛腩面",13,43,13],["肠粉",7,30,6]]
	return [["两荤一素",13,45,12],["番茄鸡蛋饭",9,36,7],["打包便携餐",10,0,0]]
func handle(key:String)->bool:
	if key.begins_with("order_") and app.state=="food_order":
		var i:=int(key.trim_prefix("order_"))
		if i<0 or i>=menu_items.size():return true
		var dish:Array=menu_items[i]
		var cost:=int(dish[1])
		if app.cash<cost:
			app.say("还差 %d 元。可以去三饭接分餐兼职。"%(cost-app.cash))
			return true
		var msg:String=dish[0]
		if int(dish[2])==0:
			app.stock[5]+=1
			msg="挎包里多了一份便携餐"
		else:
			var w=app.player
			w.stamina=minf(100.,w.stamina+float(dish[2]))
			w.health=minf(100.,w.health+float(dish[3]))
		app.cash-=cost
		data.spent+=cost
		data.meals+=1
		var place_key:=str(counter[0]).get_slice("_",0)
		if cost>0 and not place_key in data.stamps:
			data.stamps.append(place_key)
			if data.stamps.size()==4:
				app.stock[5]+=1
				msg="吃遍四个饭堂，收到同学带来的夜宵"
		app.play()
		app.say(msg+"   ·   余额 ¥ "+str(app.cash))
		app.sound.emit_fx("coin" if cost>0 else "chime",app.player.position)
		app.write_save()
		return true
	if not key.begins_with("dorm_"):return false
	if app.state!="roomdesk" or not room_mode():return true
	var message:=""
	match key:
		"dorm_collect":
			if int(data.collect)==0:
				data.collect=1
				message="出门往右走，到楼梯间左转，沿四楼走上天桥。"
			elif int(data.collect)==1:
				data.collect=0
				message="先放下这件事，衣服还在桥上。"
			elif int(data.collect)==2:
				data.collect=3
				data.shirt=1
				message="换上了松柏绿。按 V 看看，随时能在书桌旁换装。" if not app.mobile else "已换上松柏绿，切到第三人称看看。"
			else:
				data.shirt=posmod(int(data.shirt)+1,COLORS.size())
				message="今天穿"+worn()+"。"
		"dorm_rest":
			if app.time>=7.41666:app.day+=1
			app.time=7.416669
			app.player.stamina=100.
			app.player.effort=0.
			app.player.health=minf(100.,app.player.health+20.)
			app.light.time_of_day(app.time,app.land.wet)
			message="睡醒了。"+("窗外还在下雨，出门记得带伞。" if app.land.wet>.2 else "今天从一顿早餐开始吧。")
		"dorm_fan","dorm_desk","dorm_curtain":
			var item:=key.trim_prefix("dorm_")
			data[item]=not bool(data[item])
			message=("空调已打开" if data.fan else "空调已关闭") if item=="fan" else (("台灯已打开" if data.desk else "台灯已关闭") if item=="desk" else ("窗帘已拉上" if data.curtain else "窗帘已打开"))
		_:return true
	last_scan=Vector3.INF
	visual()
	app.play()
	app.say(message)
	app.write_save()
	return true

func view(ui,page:String)->bool:
	if page=="roomdesk":
		var choices:=[]
		var stage:=clampi(int(data.get("collect",0)),0,3)
		var titles:=["去收衣服","晚点再去","叠好衣服","换件上衣"]
		var notes:=["四楼天桥 · 晾衣架","保留衣物","解锁四种颜色","现在穿着"+worn()]
		choices.append(["dorm_collect",titles[stage],notes[stage]])
		choices.append(["dorm_rest","睡到早上","07:25   ·   体力恢复"])
		if app.company.can_talk():
			choices.append(["dorm_chat","和"+app.company.person_name()+"聊聊",app.tasks.album.title()])
		else:choices.append(["postcard",app.tasks.album.title(),"四楼天桥"])
		if app.room.has_method("set_living"):
			choices.append(["dorm_curtain","拉开窗帘" if data.curtain else "合上窗帘","窗边"])
			choices.append(["dorm_desk","关闭桌灯和电脑" if data.desk else "打开桌灯和电脑","书桌"])
			choices.append(["dorm_fan","关闭空调" if data.fan else "打开空调","上铺旁"])
		var lines:=["衣架还在天桥边上，顺路可以把衣服收回来。","从西七走上天桥，衣服就在靠右的第一只架子上。","收回来的衣服放到了床边。","上衣已经叠好了。今天想穿哪一件？"]
		ui.sheet("西七    /    四层      "+app.clock_str(),"回到寝室",lines[stage],choices,"离开书桌")
		return true
	if page=="food_order" and counter.size()>=6:
		var choices:=[]
		for i in menu_items.size():
			var detail:Array=menu_items[i]
			var tag:="收进挎包" if int(detail[2])==0 else "体力 +%d"%int(detail[2])
			if int(detail[3])>0:tag+="   健康 +%d"%int(detail[3])
			choices.append(["order_"+str(i),str(detail[0]),tag+"      ¥ "+str(detail[1])])
		ui.sheet("校园食记    /    余额 ¥ "+str(app.cash),str(counter[5]),"在四个饭堂各消费一次，同学会送来一份夜宵。",choices,"离开","已去过 %d / 4 家    ·    菜单和价格为游戏设定"%data.stamps.size())
		return true
	return false
