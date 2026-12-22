extends RefCounted
## Upper public viaduct and lower campus through-route. The game uses the same
## profile for the visual span, pedestrian floor, and all four wheel contacts.
var samples:Array=[]
var first:=0.
var last:=0.
var step:=2.
func setup(points:Array,ground):
	samples=points
	if samples.is_empty():return
	first=samples[0][0]
	last=samples.back()[0]
	step=float(samples[1][0])-first
	for i in samples.size()-1:
		var a:Array=samples[i]
		var b:Array=samples[i+1]
		var dy:=float(b[1]-a[1])
		var angle:=atan2(dy,step)
		var north:=float(a[3]+b[3])*.5
		var south:=float(a[4]+b[4])*.5
		# Align the slab to the road profile. Keep vehicle contact rays separate from the wall layer.
		var p:=Vector3((a[0]+b[0])*.5,(a[1]+b[1])*.5,(a[2]+b[2]+south-north)*.5)
		p+=Vector3(sin(angle),-cos(angle),.0)*.427
		ground.box(1,p,Vector3(sqrt(dy*dy+step*step)+.003,.854,north+south),angle)
func top(x:float,z:float)->float:
	if x<=first or x>=last or z< -196. or z> -129. or samples.is_empty():return -INF
	var u:float=(x-first)/step
	var i:=clampi(floori(u),0,samples.size()-2)
	var a:Array=samples[i]
	var b:Array=samples[i+1]
	var w:=u-float(i)
	var off:=z-lerpf(a[2],b[2],w)
	if off< -lerpf(a[3],b[3],w) or off>lerpf(a[4],b[4],w):return -INF
	return lerpf(a[1],b[1],w)
func on_span(p:Vector3)->bool:
	var y:=top(p.x,p.z)
	return is_finite(y) and p.y>y-.728
func upper_road(p:Vector3)->bool:
	# Only the traced public deck is outside the campus, the passage below is not.
	return p.x>= -490. and p.x<= -398. and on_span(p)
func lower(p:Vector3)->bool:
	return absf(p.x+444.74)<24.04 and absf(p.z+162.09)<27.82 and p.y<4.34
func floor_y(x:float,z:float,ref:float,terrain:float)->float:
	var y:=top(x,z)
	if y>terrain and ref>y-.76:return y
	return terrain
