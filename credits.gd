extends RefCounted
var scroll:=0
var lines:=PackedStringArray()
var n:=22
var hold:=0.
func build():
	var source:=FileAccess.get_file_as_string("res://data/rights.licence")
	source+="\n\nGodot Engine\n"+Engine.get_license_text()+"\n"
	for item in Engine.get_copyright_info():
		source+="\n"+item.name+"\n"
		for part in item.parts:
			for a in part.copyright:source+=a+"\n"
			source+=part.license+"\n"
	var licenses:=Engine.get_license_info()
	for tag in licenses:source+="\n"+tag+"\n"+str(licenses[tag])+"\n"
	for paragraph in source.split("\n"):
		var line:String=paragraph.strip_edges()
		while line.length()>100:
			var at:=line.rfind(" ",100)
			if at<30:at=99
			lines.append(line.left(at))
			line=line.substr(at).strip_edges()
		lines.append(line)
func move(amount:int):scroll=clampi(scroll+amount,0,maxi(0,lines.size()-n))
func input(event:InputEvent)->bool:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:move(-4);return true
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:move(4);return true
	if event is InputEventKey and event.pressed:
		if event.keycode==KEY_UP:move(-3);return true
		if event.keycode==KEY_DOWN:move(3);return true
	if event is InputEventScreenDrag:
		hold-=event.relative.y/22.
		if absf(hold)>1.:move(int(hold));hold=fmod(hold,1.)
		return true
	return false

func draw(ui):
	if lines.is_empty():build()
	var s:Vector2=ui.size
	var left:float=ui.inset+56.
	ui.text("制作与授权",Vector2(left,94.),44,ui.WHITE,true)
	n=floori((s.y-256.)/29.)
	for i in mini(n,lines.size()-scroll):
		ui.text(lines[scroll+i],Vector2(left,151.+i*29.),20,ui.SOFT,false,s.x-2.*left)
	ui.flat_button("export_map","导出地图数据",Rect2(left,s.y-118.,228.,67.),false)
	ui.flat_button("credits_prev","上一页",Rect2(s.x-ui.inset-506.,s.y-118.,145.,67.),false)
	ui.flat_button("credits_next","下一页",Rect2(s.x-ui.inset-344.,s.y-118.,145.,67.),false)
	ui.flat_button("back","返回",Rect2(s.x-ui.inset-180.,s.y-118.,168.,67.),true)
