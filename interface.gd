extends Control
## Landscape console, in-world controls, field map and desktop menus.
const Radar=preload("res://radar.gd")
const Pads=preload("res://pad.gd")
const FONT=preload("res://data/NotoSansSC-VF.ttf")
const WHITE=Color("f6f6ec")
const GOLD=Color("ffd566")
const INK=Color("102323")
const BLACK=Color("0b191b")
const PAPER=Color("edeee4")
const JADE=Color("91e1bf")
const SOFT=Color("b7c4be")
const DARK=Color(.018,.063,.069,.94)
var app
var handheld:=false
var radar:=Radar.new()
var pad:=Pads.new()
var regular:=FontVariation.new()
var bold:=FontVariation.new()
var heavy:=FontVariation.new()
var keys: Dictionary={}
var order:Array[String]=[]
var selection:=""
var hover:=""
var elapsed:=0.
var redraw:=0.
var cover:=GradientTexture2D.new()
var inset:=54.
var offset:=0.
var ui_hint:=""
var toast:=""
var toast_left:=0.
var flash:=0.
var equipment_angle:=0.
var wheel_center:=Vector2.ZERO
var wheel_choice:=-1
var hide_hud:=false
var mouse_hold:=false
var menu_touch:=-1
var start_pos:=Vector2.ZERO
var map_moved:=false
var pressed_key:=""
var last_ui:=""
var arrow:=PackedVector2Array([Vector2(-7.,-9.),Vector2(3.,0.),Vector2(-7.,9.)])

func setup(game,phone:bool):
	app=game
	handheld=phone
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for f in [regular,bold,heavy]:
		f.base_font=FONT
		f.variation_opentype={0x77676874:450 if f==regular else (720 if f==bold else 930)}
	var g:=Gradient.new()
	g.set_color(0,Color(.014,.06,.074,.955))
	g.set_color(1,Color(0.,.036,.069,.0))
	g.add_point(.33,Color(.022,.07,.08,.781))
	g.add_point(.7,Color(.035,.071,.08,.22))
	cover.gradient=g
	cover.fill_from=Vector2(0.,.58)
	cover.fill_to=Vector2(1.,.41)
	cover.width=512
	cover.height=32
	resized.connect(reanchor)
	reanchor()

func reanchor()->void:
	inset=58. if handheld else maxf(38.,size.x*.03)
	if handheld and OS.has_feature("mobile"):
		var area:=DisplayServer.get_display_safe_area()
		var pixels:=DisplayServer.screen_get_size()
		if pixels.x>0:
			var edge:=maxi(area.position.x,pixels.x-area.end.x)
			inset=maxf(inset,float(edge)/pixels.x*size.x+26.)
	pad.safe=inset

func _process(dt:float)->void:
	if not app:return
	elapsed+=dt
	toast_left=maxf(0.,toast_left-dt)
	flash=maxf(0.,flash-1.43*dt)
	if app.state!=last_ui:
		set_page(app.state)
	redraw-=dt
	if redraw<=0.:
		redraw=1./(60. if app.state=="play" and handheld else 30.)
		queue_redraw()

func say(s:String,t:=3.4)->void:
	toast=s
	toast_left=t
	queue_redraw()

func text(s:String,at:Vector2,h:int,tint:=WHITE,strong:=false,w:float=-1.,shadow:=false)->void:
	var face:=bold if strong else regular
	if shadow:draw_string_outline(face,at,s,HORIZONTAL_ALIGNMENT_LEFT,w,h,4,Color(0.,0.,0.,.45))
	draw_string(face,at,s,HORIZONTAL_ALIGNMENT_LEFT,w,h,tint)

func center_text(s:String,p:Vector2,h:int,c:=WHITE,thick:=false)->void:
	var f:=bold if thick else regular
	var half:=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x*.5
	text(s,p+Vector2(-half,h*.365),h,c,thick)

func band(rect:Rect2)->void:draw_rect(rect,DARK)
func rounded(rect:Rect2,c:Color,radius:=8)->void:
	var box:=StyleBoxFlat.new()
	box.bg_color=c
	box.set_corner_radius_all(radius)
	draw_style_box(box,rect)

func zone(key:String,r:Rect2)->void:
	keys[key]=r
	order.append(key)
func over(p:Vector2)->String:
	for i in range(order.size()-1,-1,-1):
		var k:=order[i]
		if keys[k].has_point(p):return k
	return ""

func set_page(k:String)->void:
	last_ui=k
	order.clear()
	keys.clear()
	hover=""
	menu_touch=-1
	mouse_hold=false
	pressed_key=""
	match k:
		"menu":selection="begin"
		"pause":selection="resume"
		"options":selection="sway"
		"explore":selection="arrive0"
		"ended":selection="restart"
		_:selection=""
	queue_redraw()

func focused(k:String)->bool:return hover==k if not hover.is_empty() else selection==k

func flat_button(k:String,label:String,r:Rect2,primary:bool)->void:
	zone(k,r)
	var selected:=focused(k)
	rounded(r,GOLD if selected else (WHITE if primary else Color(.84,.93,.88,.12)),8)
	center_text(label,r.get_center(),24 if handheld else 21,BLACK if selected or primary else WHITE,true)

func menu_item(key:String,label:String,p:Vector2,width:float,primary:=false,detail:="")->void:
	var h:=78. if handheld else 66.
	var r:=Rect2(p,Vector2(width,h))
	zone(key,r)
	var selected:=focused(key)
	var col:=INK if selected else WHITE
	if selected:
		draw_colored_polygon(PackedVector2Array([p,p+Vector2(width,0.),p+Vector2(width-14.,h),p+Vector2(-14.,h)]),GOLD)
	else:
		draw_line(p+Vector2(7.,h),p+Vector2(width-14.,h),Color(1.,1.,1.,.18),1.)
	text(label,p+Vector2(19.,h*.5+10.),30 if handheld else 26,col,selected or primary)
	if detail!="":
		var len:=regular.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
		text(detail,p+Vector2(width-40.-len,h*.5+8.),22,col)
	else:
		draw_polyline(PackedVector2Array([p+Vector2(width-48.,h*.5-7.),p+Vector2(width-41.,h*.5),p+Vector2(width-48.,h*.5+7.)]),col,2.6,true)

func key_tag(caption:String,center:Vector2)->void:
	var w:=maxf(31.,bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+15.)
	rounded(Rect2(center-Vector2(w*.5,15.),Vector2(w,30.)),Color(.965,.985,.94,.93),5)
	center_text(caption,center,16,BLACK,true)

func emblem(p:Vector2,scale_value:float,col:Color)->void:
	# Campus arcade, enclosing bridge and sun, drawn as one original mark.
	draw_set_transform(p,0.,Vector2.ONE*scale_value)
	draw_circle(Vector2(28.,13.),10.,col)
	for i in 4:
		var x:float=5.+i*15.
		draw_rect(Rect2(x,27.,5.,23.),col)
	draw_polyline(PackedVector2Array([Vector2(0,33),Vector2(0,24),Vector2(59,19),Vector2(59,26)]),col,4.)
	draw_line(Vector2(-2,53),Vector2(57,53),col,3.)
	draw_set_transform(Vector2.ZERO)

func title_screen()->void:
	var left:=Vector2(maxf(inset+33.,size.x*.075),size.y*.13)
	var opening:bool=app.state=="menu"
	if opening:
		draw_texture_rect(cover,Rect2(Vector2.ZERO,size),false)
	else:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.012,.04,.045,.66))
		draw_texture_rect(cover,Rect2(Vector2.ZERO,size),false)
	emblem(left+Vector2(0.,-30.),.61,GOLD)
	text("罪恶都市广工" if opening else "暂停",left+Vector2(58.,2.),24,GOLD,true)
	var title:= "给她爱广工" if opening else "稍作停留"
	var h:=100 if opening else 74
	var y:=left.y+139.
	draw_set_transform(Vector2(left.x-2.,y),0.,Vector2(1.,1.08))
	draw_string(heavy,Vector2.ZERO,title,HORIZONTAL_ALIGNMENT_LEFT,-1.,h,WHITE)
	draw_set_transform(Vector2.ZERO)
	if opening:
		text("西区  /  四楼天桥       0.4.0",Vector2(left.x+4.,y+60.),24,Color("d7e1da"))
	var p:=Vector2(left.x+5.,y+(114. if opening else 59.))
	var w:=403. if handheld else 350.
	var s:=83. if handheld else 72.
	if opening:
		menu_item("begin","继续游玩" if app.has_save else "开始游玩",p,w,true)
		p.y+=s
		menu_item("explore","校园漫游",p,w,false,"选地点" if handheld else "K")
		if app.has_save:
			p.y+=s
			menu_item("new","新的故事",p,w)
	else:
		menu_item("resume","继续游玩",p,w,true)
		p.y+=s
		menu_item("explore","校园漫游",p,w,false,"选地点" if handheld else "K")
		p.y+=s
		menu_item("map","大学城地图",p,w)
		p.y+=s
		menu_item("journal","行程与同伴",p,w)
	p.y+=s
	menu_item("options","画面与操控",p,w)
	if not opening:
		p.y+=s
		menu_item("home","保存并回到主页",p,w)
	elif not handheld:
		p.y+=s
		menu_item("quit","退出游戏",p,w)
	var yy:=size.y-54.
	if not handheld:
		key_tag("Enter",Vector2(left.x+34.,yy))
		text("确认",Vector2(left.x+83.,yy+6.),18,WHITE)
		key_tag("↑ ↓",Vector2(left.x+168.,yy))
		text("选择",Vector2(left.x+207.,yy+6.),18,WHITE)
	if opening:
		text("虚构剧情   ·   本地单人",Vector2(size.x-inset-242.,yy+6.),20,WHITE,true,250.,true)
		flat_button("credits","制作与授权",Rect2(size.x-inset-176.,37.,176.,62.),false)

func loading()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a2125"))
	var p:=Vector2(size.x*.5,size.y*.43)
	emblem(p-Vector2(45.,96.),1.56,GOLD)
	center_text("给她爱广工",p+Vector2(0.,63.),56,WHITE,true)
	var bar:=Rect2(p.x-216.,p.y+151.,432.,4.)
	draw_rect(bar,Color(.99,1.,.94,.18))
	var f:float=clampf(app.land.stage,0.,1.)
	var progress:=f*.78+.09 if f<1. else .92
	draw_rect(Rect2(bar.position,Vector2(bar.size.x*progress,4.)),GOLD)
	center_text("正在载入校园" if f<1. else "正在准备人物和街道",p+Vector2(0.,204.),21,SOFT)

func settings()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.015,.05,.057,.92))
	var start:=Vector2(size.x*.10,size.y*.108)
	text("画面与操控",start,42,WHITE,true)
	var p:=start+Vector2(0.,62.)
	var w:=minf(size.x*.445,688.)
	var s:=80. if handheld else 70.
	var wlk=app.player
	var settings_data=[
		["sway","镜头晃动",str(roundi(wlk.bob*100.))+"%"],
		["fov","第一人称视野",str(roundi(wlk.lens))+"°"],
		["sens","转向灵敏度",str(roundi(wlk.look_gain/.00213*100.))+"%"],
		["level","画面质量",["流畅","均衡","精细"][app.quality]],
		["adaptive","自动稳帧","开" if app.adaptive else "关"],
		["cap","帧率上限",app.display.title()],
		["audio","声音",str(roundi(app.volume*100.))+"%"],
		["hints","操作提示","开" if app.hints else "关"]]
	if not handheld:settings_data.append(["fullscreen","全屏","开" if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else "关"])
	for item in settings_data:
		menu_item(item[0],item[1],p,w,false,item[2])
		p.y+=s
	var x:=start.x+w+106.
	text("触屏" if handheld else "键盘与鼠标",Vector2(x,start.y+74.),27,GOLD,true)
	var rows:=["左侧滑动移动，推到底跑步","右侧空白处滑动转头","靠近同学、店铺时点互动","骑行时左手转向，右手加速","点左上角地图设置标记"] if handheld else ["WASD    移动    /    Shift    跑步","移动鼠标转头    /    V    切换视角","E    互动    /    F    上下车","空格    跳跃或刹车    /    H    鸣笛","按住 Tab    装备轮盘","K    漫游选点   /   M    地图   /   J    行程","F3    帧率与耗时   /   F11    全屏","Esc    暂停与释放鼠标"]
	for i in rows.size():text(rows[i],Vector2(x,start.y+141.+i*48.),21,WHITE)
	text("自动稳帧只调整 3D 画面的清晰度。",Vector2(x,start.y+177.+rows.size()*48.),20,JADE)
	text("界面和文字保持原分辨率。",Vector2(x,start.y+211.+rows.size()*48.),20,SOFT)
	text("轻点切换" if handheld else "方向键调整    /    单击切换",Vector2(start.x,size.y-66.),20,SOFT)
	flat_button("back","返回",Rect2(size.x-inset-185.,size.y-116.,185.,74.),true)

func progress_bar(pos:Vector2,width:float,val:float,c:Color)->void:
	draw_rect(Rect2(pos,Vector2(width,6.)),Color(0.,.034,.041,.72))
	draw_rect(Rect2(pos,Vector2(width*clampf(val,0.,1.),6.)),c)

func playing()->void:
	app.display.draw(self)
	var w=app.player
	var mini:=Vector2(inset+100.,132.) if handheld else Vector2(inset+101.,size.y-147.)
	var rr:=82. if handheld else 96.
	radar.mini(self,mini,rr)
	var a:=Vector2(inset+211.,66.) if handheld else Vector2(inset+219.,size.y-92.)
	text(app.location_name(),a,23,WHITE,true,292.,true)
	progress_bar(a+Vector2(0.,16.),158.,w.health*.01,Color("ff795d") if w.health<35 else JADE)
	progress_bar(a+Vector2(0.,27.),158.,w.stamina*.01,GOLD)
	var p:=Vector2(inset+211.,145.) if handheld else Vector2(size.x-inset-180.,67.)
	text("¥  "+str(app.cash),p,28,WHITE,true,192.,true)
	text(app.clock_str(),p+Vector2(1.,33.),21,GOLD,true,172.,true)
	if app.alert>0:
		var cp:=Vector2(size.x*.5-144.,34.)
		rounded(Rect2(cp,Vector2(288.,49.)),Color("b53c32"),6)
		center_text(app.alert_label(),cp+Vector2(144.,24.),22,WHITE,true)
	if app.destination()!=Vector2.INF:
		var goal=app.destination()
		var remaining:=int(Vector2(w.position.x,w.position.z).distance_to(goal))
		text(app.objective_line()+"   "+str(remaining)+" m",Vector2(inset+216. if handheld else inset,227. if handheld else 61.),21,WHITE,true,560.,true)
	if app.driving():
		var cp:=Vector2(size.x*.5,size.y-79.)
		rounded(Rect2(cp-Vector2(146.,43.),Vector2(292.,79.)),Color(.02,.055,.062,.71),10)
		center_text("%d km/h   %s"%[roundi(absf(w.speed)*3.6),app.ride_caption()],cp,23,WHITE,true)
	if not handheld and app.hints:
		var labels=[["V","视角"],["Tab","物品"],["M","地图"],["Esc","暂停"]] if not app.driving() else [["F","下车"],["Space","制动"],["H","鸣笛"],["V","视角"]]
		var col:=size.x-inset-452.
		for key in labels:
			key_tag(key[0],Vector2(col+14.,size.y-57.))
			text(key[1],Vector2(col+56.,size.y-50.),18,WHITE,true,62.,true)
			col+=116.
	var tip:String=app.context_tip()
	if tip!="" and app.hints:
		var anchor:=Vector2(size.x*.5,size.y-158. if app.driving() else size.y-(110. if handheld else 80.))
		var width:=minf(size.x*.51,bold.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+56.)
		rounded(Rect2(anchor.x-width*.5,anchor.y-26.,width,52.),Color(.031,.07,.079,.82),9)
		center_text(tip,anchor,22,WHITE,true)
	app.tasks.frame(self)
	app.town.render_cues(self)
	if handheld:pad.draw(self)
	if flash>.0:draw_rect(Rect2(Vector2.ZERO,size),Color(.91,.092,.04,flash*.27))

func scroll_choice(direction:int)->void:
	if order.is_empty():return
	hover=""
	selection=order[posmod(order.find(selection)+direction,order.size())]
	queue_redraw()

func keyboard(e:InputEventKey)->bool:
	if not e.pressed or e.echo:return false
	var k:=e.keycode
	if app.state=="play":return false
	if app.state=="wheel":
		if k==KEY_ESCAPE:app.action("back")
		return true
	if k in [KEY_ESCAPE,KEY_BACKSPACE]:
		if app.state!="menu":app.action("back")
		return true
	if app.state=="map":
		match k:
			KEY_M:app.action("back")
			KEY_EQUAL,KEY_PLUS:app.action("in")
			KEY_MINUS:app.action("out")
			KEY_C:app.action("locate")
		return true
	if app.state=="album" and k in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
		app.action("album_newer" if k in [KEY_LEFT,KEY_A] else "album_older")
		return true
	if app.state=="explore" and app.guide.keyboard(self,e):return true
	if k==KEY_K and app.state in ["menu","pause"]:app.action("explore");return true
	if k==KEY_J and app.state=="journal":app.action("back");return true
	if k in [KEY_UP,KEY_W]:scroll_choice(-1);return true
	if k in [KEY_DOWN,KEY_S]:scroll_choice(1);return true
	if app.state=="options" and (k==KEY_LEFT or k==KEY_RIGHT):
		app.setting(selection,1 if k==KEY_RIGHT else -1)
		return true
	if k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]:
		if selection!="":app.action(selection)
		elif not order.is_empty():app.action(order[0])
		return true
	return false

func pointing(p:Vector2,pressed:bool,idx:int)->void:
	if app.state=="play" and handheld and pressed and over(p)=="map":
		app.action("map")
		return
	if pressed:
		menu_touch=idx
		start_pos=p
		mouse_hold=true
		map_moved=false
		pressed_key=over(p)
		if pressed_key!="":selection=pressed_key
		if app.state=="wheel":app.wheel_hover(p-wheel_center)
		return
	if idx!=menu_touch:return
	menu_touch=-1
	mouse_hold=false
	if app.state=="wheel":
		app.wheel_hover(p-wheel_center)
		app.action("equip")
		return
	var id:=over(p)
	if app.state=="map" and not map_moved and id=="" and pressed_key=="":
		radar.place_pin(p,self)
	elif id!="" and id==pressed_key and not map_moved:app.action(id)
	pressed_key=""

func drift(pos:Vector2,delta:Vector2,idx:int)->void:
	if app.state=="map" and mouse_hold and menu_touch==idx and pressed_key=="":
		if pos.distance_to(start_pos)>8.:map_moved=true
		if map_moved:radar.center=(radar.center-delta/radar.zoom).clamp(Vector2(-1520.,-646.),Vector2(535.,841.))
	elif app.state=="wheel":
		app.wheel_hover(pos-wheel_center)
	elif idx==-1:
		hover=over(pos)
		if hover!="":selection=hover

func event(ev:InputEvent)->bool:
	if ev is InputEventKey:return keyboard(ev)
	if ev is InputEventScreenTouch:
		if app.state=="play":
			if over(ev.position)=="map" and ev.pressed:app.action("map");return true
			return pad.on_touch(self,ev)
		pointing(ev.position,ev.pressed,ev.index)
		return true
	if ev is InputEventScreenDrag:
		if app.state=="play":return pad.drag(self,ev)
		drift(ev.position,ev.relative,ev.index)
		return true
	if ev is InputEventMouseButton and app.state!="play":
		if ev.button_index==MOUSE_BUTTON_LEFT:pointing(ev.position,ev.pressed,-1)
		if app.state=="map" and ev.pressed:
			if ev.button_index==MOUSE_BUTTON_WHEEL_UP:app.action("in")
			if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN:app.action("out")
		return true
	if ev is InputEventMouseMotion and app.state!="play":
		drift(ev.position,ev.relative,-1)
		return true
	return false

func _draw()->void:
	if not app or hide_hud:return
	keys.clear()
	order.clear()
	match app.state:
		"loading":loading()
		"menu","pause":title_screen()
		"play":playing()
		"map":radar.full(self)
		"options":settings()
		_:app.content(self,app.state)
	if toast_left>0. and app.state not in ["loading","menu"]:
		var w:=regular.get_string_size(toast,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+60.
		var p:=Vector2(size.x*.5,118. if app.state=="play" else 116.)
		rounded(Rect2(p-Vector2(w*.5,24.),Vector2(w,48.)),Color(.017,.06,.07,.88),7)
		center_text(toast,p,21,WHITE)

func sheet(section:String,title:String,description:String,choices:Array,back:="返回",sub:="")->void:
	var origin:=Vector2(maxf(inset+56.,size.x*.115),size.y*.123)
	var width:=minf(size.x-origin.x*2.,1180.)
	var spacing:=86. if handheld else 73.
	if choices.size()>=6:origin.y=63.
	text(section,origin,24,GOLD,true)
	text(title,origin+Vector2(-3.,79.),54,WHITE,true,width)
	var start:=origin+Vector2(0.,139.)
	for line in description.split("\n"):
		text(line,start,25,SOFT,false,width)
		start.y+=38.
	if sub!="":text(sub,start,22,JADE,true,width);start.y+=35.
	start.y+=14.
	if selection=="" and not choices.is_empty():selection=choices[0][0]
	for o in choices:
		menu_item(o[0],o[1],start,minf(width,895.),false,o[2] if o.size()>2 else "")
		start.y+=spacing
	flat_button("back",back,Rect2(size.x-inset-184.,size.y-119.,178.,72.),false)

func talk_sheet(head:String,person:String,what:String,choices:Array,detail:String):
	var edge:=size.x*.49
	var w:float=size.x-edge-inset-50.
	var cursor:=Vector2(edge+28.,size.y*.166)
	draw_rect(Rect2(edge-34.,0.,size.x-edge+34.,size.y),Color(.014,.048,.052,.88))
	text(head,cursor,23,GOLD,true)
	text(person,cursor+Vector2(0.,76.),52,WHITE,true)
	var lines:=PackedStringArray()
	var line_w:=maxi(15,floori((w-27.)/26.))
	for s in what.split("\n"):
		while s.length()>line_w:
			lines.append(s.left(line_w))
			s=s.substr(line_w)
		lines.append(s)
	cursor.y+=146.
	for line in lines:
		text(line,cursor,25,WHITE,false,w)
		cursor.y+=39.
	if detail!="":text(detail,cursor,21,JADE);cursor.y+=41.
	cursor.y+=21.
	if selection=="" and not choices.is_empty():selection=choices[0][0]
	for choice in choices:
		menu_item(choice[0],choice[1],cursor,w-12.,false,choice[2] if choice.size()>2 else "")
		cursor.y+=88. if handheld else 75.
	flat_button("back","离开",Rect2(size.x-inset-162.,size.y-116.,157.,67.),false)
