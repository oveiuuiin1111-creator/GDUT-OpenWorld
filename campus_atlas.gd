extends RefCounted
## Building and street names use the same geometry as the scene. A local spatial
## index also keeps a vehicle request out of a covered ground-floor gallery.
const CELL:=48.
var roads:Dictionary={}
var school:Array=[]
var halls:Array=[]
var links:Array=[]
var survey:Array=[]
var walkways:Array=[]
var app
var last:=Vector3.INF
var caption:=""
func setup(world):
	app=world
	for r in app.land.world_meta.roads:
		if r.size()<3 or str(r[0]).is_empty():continue
		var pts:Array=r[2]
		var width:=maxf(3.75,float(r[1])*.5+2.27)
		for i in range(1,pts.size()):
			var a:=Vector2(pts[i-1][0],pts[i-1][1])
			var b:=Vector2(pts[i][0],pts[i][1])
			if a.distance_squared_to(b)<.003:continue
			var rec:=[a,b,width*width,str(r[0])]
			for x in range(floori((minf(a.x,b.x)-width)/CELL),1+floori((maxf(a.x,b.x)+width)/CELL)):
				for z in range(floori((minf(a.y,b.y)-width)/CELL),1+floori((maxf(a.y,b.y)+width)/CELL)):
					var idx:=Vector2i(x,z)
					if not roads.has(idx):roads[idx]=[]
					roads[idx].append(rec)
	for g in app.land.world_meta.plots:
		if g.type in ["wdorm","gate"] or (g.type=="dorm" and str(g.name).begins_with("东区 ") and str(g.name).ends_with(" 栋")):continue
		var point:=Vector2(g.x,g.z)
		var extent:=Vector2(g.w,g.d)
		if absf(sin(float(g.get("rot",0.))))>.55:extent=Vector2(g.d,g.w)
		var area:=Rect2(point-extent*.5,extent)
		var id:=str(g.name)
		match id:
			"西三食堂":id="生活西区  ·  三饭"
			"西四食堂":id="生活西区  ·  四饭"
			"第一饭堂":id="生活东区  ·  一饭"
			"第二饭堂":id="生活东区  ·  二饭"
		if g.type in ["canteen","library"]:halls.append(area)
		school.append([area.grow(3.6),id])
	if FileAccess.file_exists("res://data/roads.geom"):
		var raw:=JSON.new()
		if raw.parse(FileAccess.get_file_as_string("res://data/roads.geom"))==OK and raw.data.has("bridges"):
			register_sites(raw.data.get("sites",{}))
			for r in raw.data.bridges.links:
				var a:=Vector2(r[3][0],r[3][1])
				var b:=Vector2(r[4][0],r[4][1])
				var name1:=""
				var name2:=""
				for pl in app.homes.plots:
					if pl[4]==r[0]:name1=pl[3]
					if pl[4]==r[1]:name2=pl[3]
				links.append([a,b,int(r[2]),name1+" ↔ "+name2])
func points(seq:Array)->PackedVector2Array:
	var packed:=PackedVector2Array()
	for v in seq:packed.append(Vector2(v[0],v[1]))
	return packed

func register_sites(data:Dictionary)->void:
	var replaced:Array=data.get("replaced",[])
	for i in range(school.size()-1,-1,-1):
		if school[i][1] in replaced:school.remove_at(i)
	for b in data.get("buildings",[]):
		var poly:=points(b.poly)
		if poly.size()<3:continue
		var rect:=Rect2(poly[0],Vector2.ZERO)
		for q in poly:rect=rect.expand(q)
		var anchor:=Vector2(b.center[0],b.center[1])
		var entry:=Vector2.INF
		if b.gate.size()>=2:entry=Vector2(b.gate[0],b.gate[1])
		var inner:=[]
		for area in b.holes:inner.append(points(area))
		survey.append([rect.grow(1.82),str(b.name),anchor,poly,inner,entry,str(b.layer)])
	for line in data.get("links",[]):
		var coords:=points(line)
		for j in range(1,coords.size()):walkways.append([coords[j-1],coords[j]])

func site(p:Vector2,include_yard:=false)->Array:
	for k in survey:
		if not k[0].has_point(p):continue
		if not Geometry2D.is_point_in_polygon(p,k[3]):continue
		if not include_yard:
			var open:=false
			for hole in k[4]:
				if Geometry2D.is_point_in_polygon(p,hole):
					open=true
					break
			if open:continue
		return k
	return []
func skywalk(p:Vector2,y:float)->bool:
	if y<2.55:return false
	for r in links:
		var level:=3.95+3.31*(int(r[2])-2)
		if absf(y-level)<1.6 and p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,r[0],r[1]))<8.6:return true
	for r in walkways:
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,r[0],r[1]))<10.24:return true
	return false

func inside(v:Vector3)->bool:
	if not app.homes.building(v).is_empty() or app.homes.on_walkway(v):return true
	var p:=Vector2(v.x,v.z)
	if v.z>544. and v.z<655. and v.x> -180. and v.x< -39.:
		if v.y>4.75 or preload("res://south_steps.gd").stairs(v):return true
	if skywalk(p,v.y) or not site(p).is_empty():return true
	for r in halls:
		if r.has_point(p):return true
	return false
func road(p:Vector2)->String:
	var idx:=Vector2i(floori(p.x/CELL),floori(p.y/CELL))
	var result:=""
	var best:=INF
	if roads.has(idx):
		for r in roads[idx]:
			var d:=p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,r[0],r[1]))
			if d<best and d<r[2]:
				result=r[3]
				best=d
	return result
func where(v:Vector3)->String:
	if v.distance_squared_to(last)>.27:
		last=v
		caption=find_name(v)
	return caption
func find_name(v:Vector3)->String:
	var room_label:String=app.homes.label(v)
	if room_label!="":return room_label
	var p:=Vector2(v.x,v.z)
	if app.land.viaduct.on_span(v):return "大学城中环西路  ·  桥上"
	if app.land.viaduct.lower(v):return "广工通道  ·  挑战路"
	if v.y>2.65:
		for r in links:
			var level:int=r[2]
			var deck:=3.95+3.31*float(level-2)
			if absf(v.y-deck)<1.43 and p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,r[0],r[1]))<9.1:return r[3]+"   ·   "+str(level)+" 层连廊"
	if absf(v.z+353.26)<6. and v.x< -997. and v.x> -1530.:return "西苑横路"
	if p.distance_squared_to(Vector2(-1126.,-376.8))<38.:return "西七  ·  东侧入口"
	if p.distance_squared_to(Vector2(-315.99,-151.37))<195.:return "广工站  ·  中环西路"
	if v.y<2.5 and p.distance_squared_to(Vector2(-451.53,-309.29))<155.:return "东十一   ·   两座之间"
	if p.distance_squared_to(Vector2(-150.,328.05))<218.:return "工学三号馆   ·   西侧"
	if p.distance_squared_to(Vector2(-522.60,-10.69))<132.:return "文化活动中心   ·   东阶"
	if p.distance_squared_to(Vector2(-1066.,-296.04))<282. and v.y>4.65:return "三饭   ·   二楼"
	if p.distance_squared_to(Vector2(-1494.02,-318.19))<77. and v.y<3.5:return "四饭   ·   咖啡厅"
	if v.y>13.8 and v.y<17.8 and p.distance_squared_to(Vector2(-329.44,221.50))<355.:return "图书馆   ·   四楼"
	if p.distance_squared_to(Vector2(-1046.,246.))<725.:return "南亭商业街"
	if p.distance_squared_to(Vector2(-337.,154.))<180.:return "图书馆  ·  北门"
	if p.distance_squared_to(Vector2(-1061.58,-338.415))<186.:return "三饭  ·  北门"
	if p.distance_squared_to(Vector2(-1481.74,-344.49))<173.:return "四饭  ·  西区生活街"
	if v.z>548. and v.z<654. and v.x> -179. and v.x< -39. and v.y>1.:return "南门   ·   工大广场"
	if p.distance_squared_to(Vector2(-168.12,668.13))<3150.:return "南门  ·  工大广场"
	var loc:=site(p,true)
	if not loc.is_empty():return loc[1]
	for g in school:
		if g[0].has_point(p):return g[1]
	var route:=road(p)
	if not route.is_empty():return route
	if v.x< -1000. and v.z< -204. and v.z> -580.:return "生活西区"
	if v.x< -152. and v.x> -704. and v.z< -212. and v.z> -602.:return "生活东区"
	if v.x< -992. and v.z>138.:return "南亭"
	if v.z>530. and absf(v.x+168.)<224.:return "工大广场"
	if v.x> -1003. and v.x<346. and v.z> -180. and v.z<720.:return "广东工业大学"
	return "大学城"
