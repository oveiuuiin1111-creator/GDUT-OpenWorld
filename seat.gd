extends RefCounted
## Solve in vehicle space, keeping both shoes on the physical pedals throughout a full turn.
var vehicle
var support:=0.
var model
var eye:=Vector3.ZERO
var hip:=Vector3.ZERO
var joint_error:=0.
var slots:Array=[]
var pivots:Dictionary={}

func prepare(a,m):
	model=m
	slots.clear()
	for side in ["_l","_r"]:
		var f:={}
		for key in ["thigh","calf","foot","ball","upperarm","lowerarm","hand","middle_01","index_01","pinky_01"]:
			f[key]=a.ids[key+side]
		f.digits=[]
		f.knuckles=[]
		for name in ["index","middle","ring","pinky"]:
			f.knuckles.append([a.ids[name+"_01"+side],a.ids[name+"_02"+side],a.ids[name+"_03"+side]])
		for k in a.ids:
			if k.ends_with(side) and k.contains("_0"):f.digits.append(a.ids[k])
		slots.append(f)
	a.override_pose=ride

func limb(row:Array[Transform3D],a:int,b:int,c:int,src:Vector3,target:Vector3,pole:Vector3)->Vector3:
	var upper:=row[b].origin-row[a].origin
	var lower:=row[c].origin-row[b].origin
	var l1:=upper.length()
	var l2:=lower.length()
	var want:=target-src
	var length:=clampf(want.length(),absf(l1-l2)+.003,l1+l2-.002)
	var aim:=want.normalized()
	var to_pole:=pole.slide(aim).normalized()
	var x:float=(l1*l1-l2*l2+length*length)/(2.*length)
	var elbow:=src+aim*x+to_pole*sqrt(maxf(.0,l1*l1-x*x))
	var last:=src+aim*length
	row[a]=Transform3D(Basis(Quaternion(upper.normalized(),(elbow-src).normalized()))*row[a].basis,src)
	row[b]=Transform3D(Basis(Quaternion(lower.normalized(),(last-elbow).normalized()))*row[b].basis,elbow)
	joint_error=maxf(joint_error,last.distance_to(target))
	return last

func orient_forward(v:Vector3,u:Vector3)->Basis:
	var z:=v.normalized()
	var x:=u.normalized().slide(z).normalized()
	return Basis(x,z.cross(x).normalized(),z)

func ride(body,row:Array[Transform3D],dt:float):
	var car:bool=model.car
	var crank:float=model.crank
	var cycle:bool=model.kind=="bicycle"
	var force:=float(cycle)*.012*sin(crank)
	hip=Vector3(.381,.621,-.038) if car else Vector3(force,.939,-.176) if cycle else Vector3(0.,.896,-.111)
	var spine:=Basis(Vector3.RIGHT,-.098 if car else .247 if cycle else .09)*Basis(Vector3.BACK,force*.72)
	if cycle and support>0.:hip+=Vector3(.045,-.096,.056)*support
	var shift:Vector3=hip-spine*row[body.ids.pelvis].origin
	for name in ["pelvis","spine_01","spine_02","spine_03","clavicle_l","clavicle_r","neck_01","head"]:
		var index:int=body.ids[name]
		var g:=row[index]
		g.origin=spine*g.origin+shift
		if name!="head":g.basis=spine*g.basis
		row[index]=g
	eye=row[body.ids.head].origin+Vector3(0.,.04,.084)
	joint_error=0.
	for idx in 2:
		var s:float=1. if idx==0 else -1.
		var f:Dictionary=slots[idx]
		var target:Vector3
		var grip:Vector3
		var outward:Vector3
		var along:Vector3
		if car:
			target=Vector3(.381+s*.119,.419,.462)
			var a:float=clampf(model.front_turn,-.863,.863)
			var wheel:=Basis(Vector3.RIGHT,.332)*Basis(Vector3.BACK,a)
			grip=Vector3(.381,.936,.407)+wheel*Vector3(s*.167,.033,.006)
			outward=wheel*Vector3(s,0.,0.)
			along=wheel*Vector3.UP
		elif cycle:
			var pedal:Node3D=model.parts.pedal0 if idx==0 else model.parts.pedal1
			var pedal_p:Vector3=model.to_local(pedal.global_position)
			target=pedal_p+Vector3(0.,.109,-.098)
			if idx==0 and support>0.:target=target.lerp(Vector3(.242,.107,-.038),support)
			grip=model.to_local(model.parts.fork.to_global(Vector3(-.251*s,.736,.21)))
			outward=Basis(Vector3.UP,model.steer)*Vector3(.286*s,0.,.958)
			along=Basis(Vector3.UP,model.steer)*Vector3(-.958*s,0.,.286)
		else:
			target=Vector3(.128*s,.354,.208)
			grip=Vector3(.296*s,1.05,.379)
			outward=Vector3.BACK
			along=Vector3(-s,0.,0.)
		var thigh:Vector3=spine*row[f.thigh].origin+shift
		var foot:=limb(row,f.thigh,f.calf,f.foot,thigh,target,Vector3(s*.103,0.,1.))
		var toe:Vector3=row[f.ball].origin-row[f.foot].origin
		var tilt:=Basis(Vector3.RIGHT,-.18 if car else (.085*s*sin(crank) if cycle else 0.))
		row[f.foot]=Transform3D(tilt*row[f.foot].basis,foot)
		row[f.ball]=Transform3D(tilt*row[f.ball].basis,foot+tilt*toe)
		var shoulder:Vector3=spine*row[f.upperarm].origin+shift
		var high:Vector3=outward if car else Vector3.UP
		var reach:Vector3=Vector3.BACK if car else outward
		var wrist:=limb(row,f.upperarm,f.lowerarm,f.hand,shoulder,grip+high*.037-reach*.079,Vector3(s*.45,-.892,-.391))
		var orig:Vector3=row[f.hand].origin
		var aim:Vector3=row[f.middle_01].origin-orig
		var width:Vector3=row[f.index_01].origin-row[f.pinky_01].origin
		var normal:Vector3=along
		var bent:=orient_forward(grip+reach*.022+high*.023-wrist,normal)*orient_forward(aim,width).transposed()
		row[f.hand]=Transform3D(bent*row[f.hand].basis,wrist)
		for k in f.digits:
			var p:=row[k]
			row[k]=Transform3D(bent*p.basis,wrist+bent*(p.origin-orig))
		for n in 4:
			var finger:Array=f.knuckles[n]
			var origin:Vector3=grip+along*(.033-float(n)*.021)
			var first_joint:Vector3=origin+reach*(.021-.004*absf(float(n)-1.))+high*.025
			var rest_a:Vector3=row[finger[1]].origin-row[finger[0]].origin
			var rest_b:Vector3=row[finger[2]].origin-row[finger[1]].origin
			var tangent:=(-high+.239*reach).normalized()
			var bend:=(-high*.441-reach).normalized()
			var second_joint:=first_joint+tangent*rest_a.length()
			var third_joint:=second_joint+bend*rest_b.length()
			var targets:=[first_joint,second_joint,third_joint]
			for j in 3:
				var v:Transform3D=row[finger[j]]
				var rest:Vector3=rest_a if j==0 else rest_b
				var axis:Vector3=[tangent,bend,(high*.59-reach).normalized()][j]
				v.basis=Basis(Quaternion(rest.normalized(),axis))*v.basis
				v.origin=targets[j]
				row[finger[j]]=v
		pivots[idx]=[target,foot,grip,wrist]
