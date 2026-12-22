extends RefCounted
## Mobile controls use persistent touch indices. Moving a second finger never cancels the first.
var touches: Dictionary={}
var controls: Dictionary={}
var active_hand:=-1
var sprint_latch:=false
var tap_start:=Vector2.ZERO
var map_touch:=-1
var last_point:Vector2
var moved:=false
var safe:=60.
const BRIGHT=Color("ffd25f")
const BASE=Color(.024,.069,.088,.56)

func add(ui,id:String,label:String,origin:Vector2,r:float,emph:=false)->void:
	controls[id]=[origin,r+7.]
	var pressed:=false
	for index in touches:
		if touches[index]==id:pressed=true
	var col=BRIGHT if emph else Color.WHITE
	ui.draw_circle(origin,r,Color(col,.78) if pressed else BASE)
	ui.draw_arc(origin,r-1.,0.,TAU,40,Color(col,.87 if emph else .52),3. if emph else 2.,true)
	ui.center_text(label,origin,26 if r>=47. else 22,ui.BLACK if pressed else col,true)

func draw(ui)->void:
	controls.clear()
	var app=ui.app
	var move=app.controls
	var s:Vector2=ui.size
	var r:=s.x-safe
	var y:=s.y-95.
	var bike:bool=app.driving()
	add(ui,"pause","Ⅱ",Vector2(r-28.,62.),39.)
	add(ui,"camera","视角",Vector2(r-127.,62.),40.)
	add(ui,"wheel","物品",Vector2(r-218.,62.),40.)
	var stick:Vector2=move.pad_center if move.pad_id!=-1 else Vector2(safe+157.,s.y-176.)
	ui.draw_circle(stick,95.,Color(.015,.034,.047,.33))
	ui.draw_arc(stick,93.,0.,TAU,51,Color(1.,1.,1.,.41),2.2,true)
	ui.draw_arc(stick,74.,-2.05,-1.07,22,BRIGHT if move.touch_run else Color(1.,1.,1.,.38),3.,true)
	ui.draw_circle(stick+move.pad_tip,38.,Color(.92,.98,.99,.61))
	if bike:
		if app.can_act():add(ui,"action","处理" if app.alert>0 else "互动",Vector2(r-353.,y-132.),49.,true)
		add(ui,"power","加速",Vector2(r-62.,y-64.),71.,true)
		add(ui,"stop","刹车",Vector2(r-221.,y-23.),59.)
		add(ui,"horn","车铃" if app.rider_kind()=="bicycle" else "喇叭",Vector2(r-208.,y-167.),46.)
		add(ui,"board","下车",Vector2(r-40.,y-229.),48.)
	else:
		add(ui,"movefast","慢走" if sprint_latch else "跑步",Vector2(r-195.,y-32.),54.,sprint_latch)
		add(ui,"jump","跳",Vector2(r-46.,y-18.),57.)
		add(ui,"board",app.board_label(),Vector2(r-47.,y-175.),54.)
		if app.can_act():
			add(ui,"action","互动",Vector2(r-202.,y-187.),65.,true)
		if app.has_tool():add(ui,"use","使用",Vector2(r-335.,y-77.),51.)
	add(ui,"journal","行程",Vector2(safe+42.,307.),40.)

func clear(app)->void:
	touches.clear()
	controls.clear()
	active_hand=-1
	map_touch=-1
	sprint_latch=false
	app.controls.reset()

func on_touch(ui,ev:InputEventScreenTouch)->bool:
	var app=ui.app
	var c=app.controls
	var i:=ev.index
	var p:=ev.position
	if not ev.pressed:
		if c.pad_id==i:
			c.pad_id=-1
			c.pad_tip=Vector2.ZERO
			c.move_stick=Vector2.ZERO
			c.touch_run=sprint_latch
		if c.drag_id==i:c.drag_id=-1
		var key:String=touches.get(i,"")
		if key=="power":c.buttons.erase(KEY_W)
		if key=="stop":c.buttons.erase(KEY_SPACE)
		if key=="horn":c.buttons.erase(KEY_H)
		touches.erase(i)
		return true
	for key in controls:
		if p.distance_to(controls[key][0])<=controls[key][1]:
			touches[i]=key
			match key:
				"movefast":
					sprint_latch=not sprint_latch
					c.touch_run=sprint_latch
				"power":c.buttons[KEY_W]=true
				"stop":c.buttons[KEY_SPACE]=true
				"horn":c.buttons[KEY_H]=true
				"jump":c.press[KEY_SPACE]=true
				"board":app.action("board")
				"action":app.action("interact")
				_:app.action(key)
			return true
	if p.x<ui.size.x*.44 and p.y>ui.size.y*.4 and c.pad_id==-1:
		c.pad_id=i
		c.pad_center=p.clamp(Vector2(safe+98.,ui.size.y*.4),Vector2(ui.size.x*.39,ui.size.y-103.))
		c.pad_tip=Vector2.ZERO
		return true
	if c.drag_id==-1:
		c.drag_id=i
		active_hand=i
	return true

func drag(ui,ev:InputEventScreenDrag)->bool:
	var c=ui.app.controls
	if ev.index==c.pad_id:
		var delta:Vector2=ev.position-c.pad_center
		c.pad_tip=delta.limit_length(68.)
		var v=Vector2(delta.x,-delta.y)
		c.move_stick=v.normalized()*clampf((v.length()-10.)/66.,0.,1.)
		if ui.app.driving():c.move_stick.y=minf(c.move_stick.y,0.)
		c.touch_run=sprint_latch or v.y>108.
	elif ev.index==c.drag_id:
		ui.app.player.look(ev.relative,true)
	return true
