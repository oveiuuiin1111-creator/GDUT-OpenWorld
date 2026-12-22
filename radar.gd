extends RefCounted
const PLAN=preload("res://data/campus_map.png")
const TEXSIZE=Vector2(2560,2048)
const ZERO=Vector2(1664,832)
var center:=Vector2.ZERO
var zoom:=1.0
var view:=Rect2()
var viewport:=Rect2()
var pins:=[]
var cursor:=Vector2.ZERO
var focus:=Vector2.INF
var selected:=""
var initialized:=false
var target_color:=Color("ffca55")
var ink:=Color("0b1f25")

func xy(g:Vector3)->Vector2:return Vector2(g.x,g.z)
func point(x:Vector2)->Vector2:return (x-center)*zoom+viewport.get_center()
func world(p:Vector2)->Vector2:return (p-viewport.get_center())/zoom+center
func player(ui,a:Vector2,yaw:float,s:=1.)->void:
	var poly:=PackedVector2Array()
	for v in [Vector2(0.,-15.),Vector2(11.8,11.5),Vector2(0.,7.),Vector2(-11.8,11.5)]:
		poly.append(a+v.rotated(PI-yaw)*s)
	ui.draw_colored_polygon(poly,Color("f6fff7"))
	poly.append(poly[0])
	ui.draw_polyline(poly,ink,2.,true)

func mini(ui,at:Vector2,r:float)->void:
	var h=ui.app
	var hero=h.player
	var p=xy(hero.global_position)
	var n:=64
	var region:=PackedVector2Array()
	var tex:=PackedVector2Array()
	var deck:bool=absf(hero.position.y-10.57)<1.63 and hero.position.x> -1160. and hero.position.x< -1091. and absf(hero.position.z+376.8)<15.
	var scale:=3.9 if deck else (1.03 if not h.driving() else .65)
	ui.draw_circle(at,r+6.,Color(0.,.037,.056,.56))
	for i in n:
		var arm:=Vector2.from_angle(i*TAU/n)*r
		region.append(at+arm)
		tex.append((p+ZERO+arm/scale)/TEXSIZE)
	ui.draw_polygon(region,PackedColorArray([Color.WHITE]),tex,PLAN)
	ui.draw_arc(at,r,0.,TAU,64,Color(.98,1.,.94,.76),1.6,true)
	if deck:
		var door:=xy(h.homes.door)
		var route:=[door,Vector2(door.x,-373.53),Vector2(-1131.38,-373.53),Vector2(-1131.38,-376.8),Vector2(-1123.,-376.8),Vector2(-1099.7,-376.8)]
		for i in range(1,route.size()):
			var a:Vector2=(route[i-1]-p)*scale
			var b:Vector2=(route[i]-p)*scale
			# Clip each link to the circular minimap before drawing.
			var delta:=b-a
			var factor:float=a.dot(delta)/maxf(.001,delta.length_squared())
			var foot:Vector2=a-delta*factor
			if foot.length()>r-5.:continue
			var reach:=sqrt(maxf(.0,(r-5.)*(r-5.)-foot.length_squared()))/maxf(.01,delta.length())
			var t0:=maxf(.0,-factor-reach)
			var t1:=minf(1.,-factor+reach)
			if t0<t1:ui.draw_line(at+a+delta*t0,at+a+delta*t1,Color("e6fbe4"),4.,true)
		var todo:=int(h.living.data.get("collect",0))
		var target:=xy(h.living.LAUNDRY) if todo==1 else door
		if todo!=0:
			var pos:=at+((target-p)*scale).limit_length(r-10.)
			ui.draw_circle(pos,8.,ink)
			ui.draw_circle(pos,5.,ui.GOLD)
	for key in h.land.world_meta.poi:
		var v:Vector2=(Vector2(key.x,key.z)-p)*scale
		if v.length()<r-6.:
			ui.draw_circle(at+v,3.,Color("b8edda"))
	for k in pins:
		var d:Vector2=(k.place-p)*scale
		if d.length()<r-7.:ui.draw_circle(at+d,4.5,k.color)
	if focus!=Vector2.INF:
		var d=(focus-p)*scale
		var pin=at+d.limit_length(r-9.)
		ui.draw_dashed_line(at,pin,target_color,2.,5.)
		ui.draw_circle(pin,6.,target_color)
		ui.draw_arc(pin,8.,0.,TAU,24,ink,2.,true)
	for q in h.indicators:
		var target:Vector2=(xy(q)-p)*scale
		ui.draw_circle(at+target.limit_length(r-7.),6.,Color("f65f51"))
	player(ui,at,hero.yaw)
	ui.draw_circle(at+Vector2(0,-r),12.,ink)
	ui.center_text("北",at+Vector2(0,-r),14,Color.WHITE,true)
	if ui.handheld:ui.zone("map",Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2.))

func enter(hero:Vector3)->void:
	center=Vector2(-415,40)
	zoom=.624
	if xy(hero).distance_to(center)>900.:center=xy(hero).lerp(center,.28)
	initialized=true

func place_pin(pos:Vector2,ui)->void:
	if not viewport.has_point(pos):return
	var raw:=world(pos)
	var aim:=raw
	var cap:=30./zoom
	selected="标记点"
	var choices:=[]
	for item in ui.app.land.world_meta.poi:
		choices.append([Vector2(item.x,item.z),item.name])
	for item in pins:choices.append([item.place,item.label])
	var coverage:Array=ui.app.atlas.site(raw,true)
	if not coverage.is_empty():
		var entrance:bool=coverage[5]!=Vector2.INF
		choices.push_front([raw,coverage[1]+(" 入口" if entrance else ""),coverage[5] if entrance else raw])
	for g in ui.app.homes.plots:
		var here:=Vector2(g[0],g[1])
		if absf(raw.x-here.x)<g[2]*.5 and absf(raw.y-here.y)<11.3:
			var side:=1. if raw.x>=here.x else -1.
			var target:=here+Vector2(side*(g[2]*.5+1.45),side*.98)
			if g[4]=="W7":target=Vector2(-1124.934,-375.82)
			choices.append([raw,g[3]+" 入口",target])
		elif zoom>1.12:choices.append([here,g[3],here+Vector2(g[2]*.5+1.45,.98)])
	if zoom>=1.33:
		choices.append([Vector2(-1115.,-376.8),"四楼天桥"])
		var door:Vector3=ui.app.homes.door
		if zoom>2.5 and raw.distance_to(xy(door))<3.86:
			choices.push_front([raw,"西七四楼寝室",xy(door)])
	for data in choices:
		var err:float=data[0].distance_to(raw)
		if err>=cap:continue
		cap=err
		aim=data[2] if data.size()>2 else data[0]
		selected=data[1]
	focus=aim.clamp(Vector2(-1579.,-684.),Vector2(614.,839.))
	ui.app.say("已标记  "+selected)

func buildings(ui,occupied:Array[Rect2],inner:Rect2):
	var app=ui.app
	if zoom<1.12:return
	for r in app.atlas.links:
		var a:=point(r[0])
		var b:=point(r[1])
		if not inner.grow(125.).has_point(a):continue
		var key:bool="西七" in r[3] and "西一" in r[3]
		ui.draw_line(a,b,Color("f8cf70") if key else Color(.62,.81,.75,.66),(4.74 if key else 2.4)*zoom,true)
	for item in app.homes.plots:
		var q:=point(Vector2(item[0],item[1]))
		if not inner.has_point(q):continue
		var inside:bool=absf(app.player.position.x-item[0])<item[2]*.5 and absf(app.player.position.z-item[1])<11.3
		var short_label:String=item[3]
		if short_label.ends_with("东座") and zoom<3.25:short_label="东座"
		var width:=minf(float(item[2])*zoom-7.,44.+maxi(0,short_label.length()-2)*17.5)
		var area:=Rect2(q-Vector2(width*.5,13.),Vector2(width,26.))
		if zoom>1.7:
			var x:float=item[2]*.5*zoom
			for side in [-1.,1.]:
				var p:=q+Vector2((x-6.)*side,.0)
				ui.draw_rect(Rect2(p-Vector2(4.,6.),Vector2(8.,12.)),ui.JADE)
		if width<maxf(36.,float(short_label.length())*16.2+4.):continue
		occupied.append(area.grow(2.))
		ui.draw_rect(area,Color("ffcc65") if inside else Color(.02,.127,.152,.91))
		ui.center_text(short_label,q,17,ink if inside else Color("f3ffed"),true)
	if zoom>2.5:
		var d:=point(xy(app.homes.door))
		if inner.has_point(d):
			ui.draw_circle(d,7.,ink)
			ui.draw_circle(d,5.,ui.GOLD)
			ui.text("寝室 4F",d+Vector2(-22.,31.),17,ui.GOLD,true,99.,true)
			occupied.append(Rect2(d-Vector2(24.,7.),Vector2(97.,46.)))

func survey_labels(ui,occupied:Array[Rect2],inner:Rect2):
	if zoom<1.07:return
	for site in ui.app.atlas.survey:
		var q:=point(site[2])
		if not inner.has_point(q):continue
		var label:String=site[1]
		if zoom<1.65 and label.length()>5:continue
		var color:Color=ui.GOLD if site[6] in ["academy","square"] else Color("e4fffa")
		if site[5]!=Vector2.INF and zoom>1.9:
			var p:=point(site[5])
			if inner.has_point(p):
				ui.draw_circle(p,6.,ink)
				ui.draw_circle(p,4.,color)
		var width:=maxf(54.,float(label.length())*17.6+12.)
		var rect:=Rect2(q-Vector2(width*.5,13.),Vector2(width,27.))
		var free:=true
		for area in occupied:
			if area.intersects(rect.grow(2.)):
				free=false
				break
		if not free:continue
		ui.draw_rect(rect,Color(.027,.105,.128,.88))
		ui.center_text(label,q,17,color,true)
		occupied.append(rect)

func full(ui)->void:
	var s:Vector2=ui.size
	var safe:float=ui.inset
	var p=xy(ui.app.player.position)
	viewport=Rect2(0.,0.,s.x,s.y)
	ui.draw_rect(viewport,ink)
	var wh:=TEXSIZE*zoom
	var src_origin=point(-ZERO)
	view=Rect2(src_origin,wh)
	ui.draw_texture_rect(PLAN,view,false,Color(.85,.91,.87))
	var used:Array[Rect2]=[]
	buildings(ui,used,Rect2(35.,112.,s.x-70.,s.y-221.))
	for k in ui.app.land.world_meta.poi:
		var q:=point(Vector2(k.x,k.z))
		if q.x<40. or q.y<83. or q.y>s.y-90. or q.x>s.x-40.:continue
		if k.id>14. and zoom<1.0:continue
		ui.draw_circle(q,7.,ink)
		ui.draw_circle(q,4.5,Color("f4ebcc"))
		if zoom>.88 or int(k.id) in [0,1,2,4,8,9,10,14]:
			var size_text:=mini(220,str(k.name).length()*20)
			var label:=Rect2(q+Vector2(8.,-17.),Vector2(size_text,28.))
			var free:=true
			for b in used:
				if b.intersects(label):
					free=false
					break
			if free:
				used.append(label)
				ui.text(k.name,q+Vector2(12.,7.),19,Color.WHITE,true,220.,true)
	survey_labels(ui,used,Rect2(35.,112.,s.x-70.,s.y-221.))
	for item in pins:
		var r:=point(item.place)
		if not Rect2(24.,108.,s.x-48.,s.y-220.).has_point(r):continue
		ui.draw_circle(r,6.,item.color)
		if zoom<1.61:continue
		var rect:=Rect2(r+Vector2(9.,-25.),Vector2(164.,26.))
		var ok:=true
		for b in used:
			if b.intersects(rect):ok=false
		if ok:
			used.append(rect)
			ui.text(item.label,r+Vector2(10.,-5.),18,item.color,true,206.,true)
	if focus!=Vector2.INF:
		var dest:=point(focus)
		ui.draw_dashed_line(point(p),dest,target_color,3.5,10.)
		ui.draw_circle(dest,8.,target_color)
		ui.draw_arc(dest,13.,0.,TAU,26,ink,3.,true)
		ui.text(selected+"  %d m"%int(p.distance_to(focus)),dest+Vector2(16.,-13.),23,target_color,true,362.,true)
	player(ui,point(p),ui.app.player.yaw,1.38)
	ui.band(Rect2(0.,0.,s.x,95.))
	ui.text("大学城地图",Vector2(safe,62.),33,Color.WHITE,true)
	if zoom>1.12:
		ui.text("浅绿方块为入口    ·    金线为西一至西七四楼天桥",Vector2(safe+265.,61.),20,ui.SOFT)
	ui.flat_button("back","返回",Rect2(s.x-safe-125.,16.,125.,61.),false)
	ui.band(Rect2(0.,s.y-94.,s.x,94.))
	ui.text("拖动平移    轻点标记" if ui.handheld else "左键标记    拖动平移    滚轮缩放    M 返回",Vector2(safe,s.y-37.),21,Color("cedfd8"))
	ui.flat_button("clear_pin","清除标记",Rect2(s.x-safe-461.,s.y-78.,156.,62.),false)
	ui.flat_button("locate","定位",Rect2(s.x-safe-290.,s.y-78.,116.,62.),false)
	ui.flat_button("out","−",Rect2(s.x-safe-151.,s.y-78.,69.,62.),false)
	ui.flat_button("in","+",Rect2(s.x-safe-69.,s.y-78.,69.,62.),true)
