extends RefCounted
## South plaza. The rendered stair flights and the pedestrian colliders share
## the same runs, landings and level changes. The roadway stays beneath them.
const Y:=5.88
const FRONT:=[[-170.02,653.72,16.466],[-137.29,651.31,16.57],[-104.41,646.98,16.39],[-71.36,638.53,16.35],[-49.8,632.1,9.71]]
const REAR:=[-166.68,-109.51]
static func platform(r:Array)->bool:
	return -180.<r[0] and r[0]< -39. and r[1]>548. and r[1]<626. and absf(r[4]-4.806)<.0003 and absf(r[5]-5.197)<.0003
static func stairs(p:Vector3)->bool:
	if p.x< -180. or p.x> -39. or p.z<591.5 or p.z>654.12:return false
	if p.z>625.42:
		for q in FRONT:
			if absf(p.x-q[0])<=q[2]*.5+.25 and p.z<=q[1]+.25:return true
	if p.z>591.45 and p.z<604.47:
		for x in REAR:
			if absf(p.x-x)<3.35:return true
	return false
static func flight(g,x:float,top:float,foot:float,w:float,n:int,groups:int):
	var width:=absf(top-foot)
	var dir:=signf(foot-top)
	var tread:=minf(.387,width*.877/n)
	var dz:=n*tread/groups
	var gap:=(width-n*tread)/(groups-1)
	var rise:=Y/groups
	var angle:=atan2(dir*rise,dz)
	const D:=.235
	for i in groups:
		var z:=top+dir*i*(dz+gap)
		var high:=Y-i*rise
		var low:=high-rise
		var run:=BoxShape3D.new()
		run.size=Vector3(w,D,sqrt(dz*dz+rise*rise)+.023)
		var center:=Vector3(x,high-.5*rise-cos(angle)*D*.5,z+dir*.5*dz-sin(angle)*D*.5)
		g.terrain_shapes.append(run)
		g.part(2,center,run,Basis(Vector3.RIGHT,angle))
		# Solid risers close the plinth from the reverse approach.
		if low>.011:g.box(2,Vector3(x,(low-.215)*.5,z+dir*dz*.5),Vector3(w,low+.15,dz))
		if i<groups-1:g.box(2,Vector3(x,low*.5-.06,z+dir*(dz+gap*.5)),Vector3(w,low+.114,gap+.012))
	var outside:=top-dir*.095
	# A short vertical return under the top step ties into the deck edge.
	g.box(2,Vector3(x,Y*.5-.067,outside),Vector3(w,Y-.189,.165))
static func bind(g):
	for j in FRONT.size():
		var q:Array=FRONT[j]
		flight(g,q[0],625.70,q[1],q[2],24 if j==4 else 36,3 if j==4 else 4)
	for x in REAR:flight(g,x,604.16,591.72,6.222,36,3)
