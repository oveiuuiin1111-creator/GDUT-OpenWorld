extends RefCounted
## Local quick travel. Does not create a new profile or skip a timed event.
const PLACES=[
	["四楼天桥","从西一看西七",Vector3(-1104.02,10.57,-376.62),-PI*.5,-.046],
	["西七寝室","四楼 · 进门看蓝帘",Vector3(-1143.525,10.57,-371.865),0.,-.113],
	["西七楼下","进门走折返楼梯",Vector3(-1121.59,.0,-376.8),-PI*.5,.148],
	["西苑横路","西六和西七之间",Vector3(-1104.11,0.,-352.85),-1.44,.035],
	["东一饭堂","从茶饮走到临窗席",Vector3(-344.267,.96,-468.568),1.7705,-.01],
	["东二饭堂","一楼长档和黄楼梯",Vector3(-619.086,.525,-325.864),-.52752,.04705],
	["西三饭堂","三饭北门",Vector3(-1061.58,.0,-338.415),-.087,.079],
	["西四饭堂","楼上坐低饮啖茶",Vector3(-1490.258,5.592,-304.294),-.85417,-.20288],
	["图书馆","图书馆北门",Vector3(-337.,0.,154.),.0,.113],
	["南亭商业街","松山街口",Vector3(-1046.,0.,246.),-.27,.063],
	["广工站","中环西路",Vector3(-315.99,0.,-151.37),-.959,.045],
	["南门","从工大广场出发",Vector3(-120.85,0.,679.51),2.852,.132],
	["回望西一","从西七四楼过桥",Vector3(-1127.1,10.57,-376.12),1.539,-.154],
	["西七内廊","灯下的四楼走廊",Vector3(-1132.25,10.57,-373.53),-PI*.5,0.],
	["东十一","两座之间的入口",Vector3(-451.53,.0,-309.29),-3.14,.163],
	["东十连廊","东区宿舍二楼",Vector3(-452.311,3.95,-277.27),1.57,0.],
	["三饭二楼","穿过红叶长廊",Vector3(-1066.,5.145,-296.037),0.,.02799],
	["四饭咖啡厅","楼下歇歇脚",Vector3(-1494.016,.465,-318.187),.28651,.00851],
	["图书馆四楼","到人文书架前",Vector3(-329.441,14.4,221.499),1.58345,-.01936],
	["教学一号楼","中庭的楼梯",Vector3(-42.53,0.,55.10),1.575,.1873],
	["体育馆","二层露台",Vector3(-897.70,5.04,-26.226),-2.1698,.1146],
	["工学三号馆","从端头看巨柱",Vector3(-150.00,0.,328.045),2.1463,.1483],
	["文化活动中心","弧形东阶",Vector3(-522.60038,0.,-10.694387),-1.578965,.189],
	["工大广场","二层空中步廊",Vector3(-150.,5.874,565.425),1.924,-.066]
]
const SHEET_SIZE:=12
var sheet:=0
var back_page:="menu"
var images:Array[Texture2D]=[]
var arrived:=""
var moving:=false
var progress:=0.
var stamp:=""
var data_index:=-1
func open(app):
	sheet=0
	back_page=app.state
	if images.is_empty() and FileAccess.file_exists("res://data/daybook.geom"):
		var photo=preload("res://archive.gd").new()
		if photo.open("res://data/daybook.geom","GD04"):
			for i in photo.info.images.size():images.append(photo.texture(i))
	app.switch("explore")

func target_pos(app,i:int)->Vector3:
	var p:Vector3=PLACES[i][2]
	if i==1:p=app.homes.door+Vector3(0.,0.,.585)
	# Each point is sampled at the selected elevation, so a canopy cannot move a player to the roof.
	if absf(p.y)<.01:p.y=app.land.height(p.x,p.z)
	return p

func available(app)->bool:
	return not app.driving() and app.alert==0 and not app.tasks.trial

func choose(app,i:int):
	if i<0 or i>=PLACES.size() or moving:return
	if back_page=="menu":
		app.action("begin")
		if not app.started:return
	var p:=target_pos(app,i)
	var name_key:String=PLACES[i][0]
	if not available(app):
		if not app.tasks.trial:app.mark(name_key,p)
		app.play()
		app.say("单车计时结束后可以选点。" if app.tasks.trial else "已在地图标记。下车并处理完当前事件后可以前往。")
		return
	data_index=i
	arrived=name_key
	stamp=PLACES[i][1]
	moving=true
	progress=0.
	app.switch("arriving")
	var hero=app.player
	hero.first=true
	hero.pitch=float(PLACES[i][4])
	hero.fall=0.
	hero.jump_buffer=0.
	hero.in_air=0.
	hero.was_grounded=false
	hero.walking=0.
	hero.speed=0.
	# A walker's simulated schedule may put them on the arrival marker.
	# Re-stage only overlapping route actors during the covered transition.
	for guest in app.town.people:
		if guest.circuit and not guest.invited and guest.circuit.active and guest.position.distance_squared_to(p)<1.959:
			guest.circuit.reset(guest)
			guest.circuit.retry=app.town.t+.86
	hero.place(p+Vector3.UP*.082,PLACES[i][3])
	hero.camera_tick(.017)
	app.town.near=null
	app.land.prepare(app.camera.position)
	var count:=maxi(app.land.pending.size(),1)
	var start:=Time.get_ticks_msec()
	var left:=4
	while not app.stopping:
		await app.get_tree().process_frame
		progress=maxf(progress,1.-float(app.land.pending.size())/float(count))
		if app.land.pending.is_empty():
			left-=1
			if left<=0:break
		if Time.get_ticks_msec()-start>6500:break
	moving=false
	if app.stopping:return
	app.play()
	app.say(["过桥进西七，左转后再右拐，蓝帘寝室在走廊左手边。","这里是西七四楼。沿中间过道前行，走近书桌可以互动。","从这里上四楼，转身就是通往西一的天桥。"][i] if i<3 else name_key+"   ·   "+stamp)
func draw(ui,page:String):
	var s:Vector2=ui.size
	if page=="arriving":
		ui.center_text("前往 "+arrived,s*.5-Vector2(0.,42.),43,ui.WHITE,true)
		ui.center_text(stamp,s*.5+Vector2(0.,25.),23,ui.SOFT)
		ui.progress_bar(s*.5+Vector2(-180.,81.),360.,progress,ui.GOLD)
		return
	var left:float=maxf(ui.inset+23.,s.x*.069)
	var top:float=59.+maxf(s.y-900.,0.)*.22
	var gap:=17.
	var width:float=(s.x-2.*left-gap*3.)*.25
	var height:float=(s.y-top-249.-gap*2.)/3.
	ui.text("校园漫游",Vector2(left,top+36.),44,ui.WHITE,true)
	ui.text("步行可直接前往，乘车时先在地图上标记。",Vector2(left+238.,top+31.),22,ui.SOFT,false,s.x-2.*left-654.)
	ui.flat_button("book_next",("下一页   1 / 2" if sheet==0 else "上一页   2 / 2"),Rect2(s.x-left-388.,top-17.,220.,64.),false)
	ui.flat_button("back","返回",Rect2(s.x-left-148.,top-17.,148.,64.),false)
	var start:=sheet*SHEET_SIZE
	if ui.selection=="":ui.selection="arrive"+str(start)
	for i in range(start,mini(start+SHEET_SIZE,PLACES.size())):
		var key:="arrive"+str(i)
		var xy:=Vector2(left+(width+gap)*(i%4),top+84.+(height+gap)*floori((i-start)/4.))
		var r:=Rect2(xy,Vector2(width,height))
		ui.zone(key,r)
		var selected:bool=ui.focused(key)
		var accent:Color=ui.GOLD if selected else Color("bbd8cc")
		var art_h:=r.size.y-65.
		var panel:=Rect2(xy,Vector2(width,art_h))
		ui.draw_rect(r,Color("143c3a") if not selected else ui.GOLD)
		if i<images.size():
			var im:Texture2D=images[i]
			var scale_size:=maxf(width/im.get_width(),art_h/im.get_height())
			var crop:Vector2=panel.size/scale_size
			ui.draw_texture_rect_region(im,panel,Rect2((im.get_size()-crop)*.5,crop),Color.WHITE if selected else Color(.89,.92,.94))
		else:
			ui.draw_rect(panel,Color("1f4544"))
			ui.emblem(panel.get_center()-Vector2(26.,26.),.91,accent)
		ui.draw_rect(Rect2(xy,Vector2(55.,31.)),Color(.022,.064,.068,.854))
		ui.text("%02d"%(i+1),xy+Vector2(13.,23.),18,accent,true)
		var tc:Color=ui.INK if selected else ui.WHITE
		ui.text(PLACES[i][0],xy+Vector2(16.,height-33.),24,tc,true,width-27.)
		ui.text(PLACES[i][1],xy+Vector2(16.,height-9.),17,ui.INK if selected else ui.SOFT,false,width-20.)
		if selected:ui.draw_rect(r,ui.GOLD,false,3.)
	var foot:=s.y-62.
	ui.text("触碰地点出发" if ui.handheld else "方向键选点   Tab 翻页   Enter 出发   K 返回",Vector2(left,foot),21,ui.GOLD,true)
	ui.text("西七寝室按实拍布置。其他楼栋开放公共区域，部分尺寸和布局为估算。",Vector2(left+497.,foot),20,ui.SOFT,false,s.x-left*2.-497.)
func flip(ui):
	var index:int=int(ui.selection.trim_prefix("arrive")) if ui.selection.begins_with("arrive") else sheet*SHEET_SIZE
	focus_index(ui,index+SHEET_SIZE)
func focus_index(ui,i:int):
	var index:=posmod(i,PLACES.size())
	sheet=floori(float(index)/SHEET_SIZE)
	ui.selection="arrive"+str(index)
	ui.hover=""
	ui.queue_redraw()
func keyboard(ui,e:InputEventKey)->bool:
	if e.keycode in [KEY_TAB,KEY_PAGEUP,KEY_PAGEDOWN]:
		flip(ui)
		return true
	if e.keycode==KEY_K:ui.app.action("back");return true
	var direction=0
	match e.keycode:
		KEY_LEFT,KEY_A:direction=-1
		KEY_RIGHT,KEY_D:direction=1
		KEY_UP,KEY_W:direction=-4
		KEY_DOWN,KEY_S:direction=4
	if direction==0:return false
	var i:int=int(ui.selection.trim_prefix("arrive")) if ui.selection.begins_with("arrive") else sheet*SHEET_SIZE
	focus_index(ui,i+direction)
	return true
