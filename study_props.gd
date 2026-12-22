extends RefCounted
## Local desk items. All geometry for a tabletop is held in one indexed surface.
static var cache:Dictionary={}
var st:=SurfaceTool.new()
func vertex(v:Vector3,col:Color,normal:Vector3):
	st.set_normal(normal)
	st.set_color(col)
	st.add_vertex(v)
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
	var n:Vector3=(b-a).cross(c-a).normalized()
	for p in [a,c,b,c,a,d]:vertex(p,col,n)
func box(x:float,y:float,z:float,w:float,h:float,d:float,c:String):
	var q:=Vector3(x-w*.5,y-h*.5,z-d*.5)
	var u:=Vector3(w,0.,0.)
	var v:=Vector3(0.,h,0.)
	var t:=Vector3(0.,0.,d)
	var col:=Color(c).srgb_to_linear()
	quad(q,q+v,q+v+u,q+u,col)
	quad(q+t,q+t+u,q+t+u+v,q+t+v,col)
	quad(q+v,q+v+t,q+v+t+u,q+v+u,col)
	quad(q,q+u,q+u+t,q+t,col)
	quad(q,q+t,q+t+v,q+v,col)
	quad(q+u,q+u+v,q+u+v+t,q+u+t,col)
func disc(x:float,y:float,z:float,r:float,h:float,fx:float,c:String):
	var center:=Vector3(x,y,z)
	var col:=Color(c).srgb_to_linear()
	for k in 16:
		var a:=TAU*k/16.
		var b:=a+TAU/16.
		var u:=Vector3(sin(a)*r,0.,cos(a)*r)
		var v:=Vector3(sin(b)*r,0.,cos(b)*r)
		var h0:=center+u*fx+Vector3.UP*h
		var h1:=center+v*fx+Vector3.UP*h
		quad(center+u,center+v,h1,h0,col)
		for p in [center+Vector3.UP*h,h1,h0]:vertex(p,col,Vector3.UP)
func cook(type:String,seed_value:int)->ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if type=="book":
		box(.0,.003,.0,.342,.006,.228,"214350" if seed_value%2 else "532d37")
		for i in [-1.,1.]:
			box(i*.083,.012,.0,.159,.012,.218,"e8dabc")
			box(i*.089,.019,.071,.131,.001,.009,"413628")
			for l in range(13):
				var line_width:=.130-.014*float((l+1+seed_value)%4==0)
				box(i*.083,.019,-.076+l*.01,line_width,.001,.0023,"6f6f63")
		box(-.057,.0197,-.075,.034,.001,.118,"fcd052")
		box(.196,.006,.012,.009,.009,.142,"232d38")
		box(.196,.007,-.059,.008,.007,.016,"506a89")
	else:
		var plastic:="b4c7c6" if seed_value%2 else "afa5a1"
		box(0.,.009,0.,.349,.018,.245,plastic)
		for s in [-1.,1.]:
			box(s*.17,.019,0.,.009,.02,.245,plastic)
			box(.0,.019,s*.119,.337,.019,.007,plastic)
		disc(.046,.02,-.023,.066,.022,1.08,"e7e3d4")
		disc(.046,.042,-.023,.063,.011,.92,"f6eedc")
		for i in 9:
			var ang:=i*2.399
			disc(-.094+.03*sin(ang),.019+.004*(i%3),.011+.051*cos(ang),.022,.017,.92,["804727","b9672c","4f8035","809e3e","98764d"][i%5])
		for i in [0,1]:box(.137+i*.011,.032,-.003,.004,.005,.213,"765944")
		disc(.083,.021,.075,.026,.071,1.13,"d9dedd")
		disc(.083,.092,.075,.025,.0008,1.,"935e2d")
	st.index()
	var result:=st.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.74
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	result.surface_set_material(0,mat)
	return result
static func make(type:String,reach:float,h:float,seed_value:int)->MeshInstance3D:
	var id=type+str(seed_value%2)
	if not cache.has(id):cache[id]=new().cook(type,seed_value)
	var piece:=MeshInstance3D.new()
	piece.mesh=cache[id]
	piece.position=Vector3(0.,h+.002,reach)
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece
