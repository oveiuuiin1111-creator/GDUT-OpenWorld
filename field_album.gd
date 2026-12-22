extends RefCounted
## Local game camera. Never enumerates a system photo library. Save data contains
## names and small captions only. The game camera and the screen share a texture.
const BRIDGE:=Vector3(-1116.25,10.57,-376.8)
var app
var logbook:Dictionary
var captions:Dictionary
var names:Array[String]=[]
var selected:=0
var displayed:Texture2D
var newest:Texture2D
var newest_name:=""
var previous_page:="card"
var saved_file:=""
var working:Thread
var pending_caption:=""
var pending_bridge:=false
var result_note:=""
var failed_last:=false

func folder()->String:
	return app.profile.get_base_dir().path_join("相册")

func valid(file:String)->bool:
	if file.length()>50 or not file.begins_with("大学城_") or not file.ends_with(".jpg"):return false
	var parts:=file.trim_suffix(".jpg").split("_")
	if parts.size()!=3 or parts[1].length()<9 or parts[2].length()<4:return false
	for s in [parts[1],parts[2]]:
		for c in s:
			if c<"0" or c>"9":return false
	return true

func attach(game,bag:Dictionary):
	if working:finish(true)
	app=game
	logbook=bag
	if not bag.get("captions") is Dictionary:bag["captions"]={}
	captions=bag.captions
	newest=null
	newest_name=""
	displayed=null
	failed_last=false
	names.clear()
	result_note=""
	var target:=str(logbook.get("wallpaper",""))
	show_on_desk(read_photo(target) if valid(target) else null)

func bridge_pose()->bool:
	if not app.homes.on_walkway(app.player.position) or app.driving():return false
	var view:Vector3=-app.camera.global_basis.z
	return absf(view.x)>.696 and absf(view.y)<.45
func goal()->int:
	var item=logbook.get("bridge_photo",0)
	return clampi(int(item),0,3) if item is int or item is float else 0
func title()->String:
	return ["小晗的便签","去天桥拍照","挑一张桌面","换一张桌面"][goal()]
func route_hint()->String:
	if goal()!=1 or app.equipped!=2:return ""
	if app.homes.on_walkway(app.player.position):
		if bridge_pose():return "天桥入镜    ·    "+("点按使用拍照" if app.mobile else "Q  拍照")
		return "对着桥的另一端，让两边栏杆入镜"
	if app.player.position.distance_squared_to(BRIDGE)<1600.:
		return "西一和西七之间    ·    四楼天桥"
	return ""

func show_on_desk(tex:Texture2D):
	var mat:ShaderMaterial=app.room.surface
	if not mat.shader:return
	mat.set_shader_parameter("has_keepsake",tex!=null)
	mat.set_shader_parameter("keepsake",tex)
	if tex==null:return
	var aspect:float=float(tex.get_width())/maxf(1.,tex.get_height())
	var ratio:float=aspect/(.536/.299)
	mat.set_shader_parameter("keepsake_scale",Vector2(minf(1.,1./ratio),minf(1.,ratio)))

func read_photo(file:String)->Texture2D:
	if file==newest_name and newest:return newest
	if app.quiet or not valid(file):return null
	var path:=folder().path_join(file)
	if not FileAccess.file_exists(path):return null
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>67108864 or f.get_length()<16:return null
	var buf:=f.get_buffer(f.get_length())
	f.close()
	if buf[0]!=255 or buf[1]!=216:return null
	var img:=Image.new()
	if img.load_jpg_from_buffer(buf)!=OK or img.is_empty():return null
	return ImageTexture.create_from_image(img)

static func write_frame(path:String,picture:Image)->Error:
	# File operations only. No scene tree or rendering calls on this thread.
	var partial:=path+".part"
	if FileAccess.file_exists(path) or FileAccess.file_exists(partial):return ERR_ALREADY_EXISTS
	var bytes:=picture.save_jpg_to_buffer(.937)
	if bytes.is_empty():return ERR_FILE_CANT_WRITE
	var out:=FileAccess.open(partial,FileAccess.WRITE)
	if not out:return FileAccess.get_open_error()
	out.store_buffer(bytes)
	out.flush()
	var ok:=out.get_position()==bytes.size() and out.get_error()==OK
	out.close()
	if not ok:return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(path):return ERR_ALREADY_EXISTS
	return DirAccess.rename_absolute(partial,path)

func finish(wait_all:=false):
	if working==null or (not wait_all and working.is_alive()):return
	var status:int=working.wait_to_finish()
	working=null
	commit_result(status)

func commit_result(status:int):
	if status!=OK:
		failed_last=true
		app.say("照片暂留在本次相册，写入失败，请检查存储空间。")
		return
	failed_last=false
	logbook["photo_name"]=saved_file
	captions[saved_file]=[pending_caption,pending_bridge]
	# Do not grow the save with an unlimited number of captions. Older images
	# stay in the album, even if their captions rotate out.
	if captions.size()>240:
		for old in captions.keys():
			if old!=saved_file and old!=logbook.get("wallpaper",""):
				captions.erase(old)
				if captions.size()<=224:break
	if pending_bridge:logbook["last_bridge"]=saved_file
	if pending_bridge and goal()==1:
		logbook["bridge_photo"]=2
		unmark()
		app.say("拍好了。回西七四楼，在书桌旁挑一张桌面。")
	if not app.quiet and app.started and not app.stopping:app.write_save()

func capture(img:Image,texture:ImageTexture,caption:String,bridge:bool):
	finish(true)
	newest=texture
	pending_caption=caption
	pending_bridge=bridge
	var stamp:=int(Time.get_unix_time_from_system())
	var serial:=int(logbook.photos)
	saved_file="大学城_%d_%06d.jpg"%[stamp,serial]
	newest_name=saved_file
	if app.quiet:
		commit_result(OK)
		return
	var dir:=folder()
	var error:=DirAccess.make_dir_recursive_absolute(dir)
	if error!=OK:
		commit_result(error)
		return
	while FileAccess.file_exists(dir.path_join(saved_file)) or FileAccess.file_exists(dir.path_join(saved_file)+".part"):
		serial+=1
		saved_file="大学城_%d_%06d.jpg"%[stamp,serial]
	newest_name=saved_file
	working=Thread.new()
	var path:=dir.path_join(saved_file)
	if working.start(write_frame.bind(path,img),Thread.PRIORITY_LOW)!=OK:
		working=null
		commit_result(write_frame(path,img))

func is_bridge(file:String)->bool:
	if failed_last and file==newest_name:return false
	var info=captions.get(file,[])
	return info is Array and info.size()>1 and info[1]==true
func unmark():
	var radar=app.hud.radar
	if radar.selected=="四楼天桥留影" and radar.focus==Vector2(BRIDGE.x,BRIDGE.z):
		radar.focus=Vector2.INF
		radar.selected=""
func list_photos(only_bridge:bool)->void:
	finish(true)
	names.clear()
	if not app.quiet:
		for file in DirAccess.get_files_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray():
			if valid(file) and (not only_bridge or is_bridge(file)):names.append(file)
	names.sort()
	names.reverse()
	if newest and not newest_name.is_empty() and (not only_bridge or is_bridge(newest_name)):
		names.erase(newest_name)
		names.push_front(newest_name)

func open(from:String="card",only_bridge:=false):
	previous_page=from
	list_photos(only_bridge)
	if names.is_empty() and only_bridge:
		result_note="还没有可用的天桥照片，再去拍一张吧。"
		app.switch("keepsake")
		return
	result_note=""
	app.switch("album")
	flip(0)
func flip(delta:int):
	if names.is_empty():
		selected=0
		displayed=null
		return
	selected=0 if delta==0 else posmod(selected+delta,names.size())
	displayed=read_photo(names[selected])

func decorate():
	if not displayed or names.is_empty() or not app.homes.in_room(app.player.position):return
	var file:=names[selected]
	if not is_bridge(file):return
	var first:=goal()!=3
	logbook["bridge_photo"]=3
	logbook["wallpaper"]=file
	unmark()
	show_on_desk(displayed)
	app.living.data["desk"]=true
	app.living.visual()
	app.play()
	var friend=app.company.by_id.get("han")
	if first and is_instance_valid(friend) and friend.visible:
		app.sound.speak("chat_return",friend.head_center,true)
		app.say("小晗    "+app.spoken_text("chat_return"))
	else:app.say("靠窗的电脑已经换上了你的照片。")
	app.write_save()

func handle(key:String)->bool:
	match key:
		"postcard":
			if app.state not in ["roomdesk","study_talk"] or not app.homes.in_room(app.player.position):return true
			result_note=""
			if app.company.speaking and app.company.speaking.key=="han" and app.state=="study_talk":
				app.company.say_line("chat_album")
			app.switch("keepsake")
		"bridge_start":
			if app.state!="keepsake":return true
			logbook["bridge_photo"]=1
			app.equipped=2
			app.play()
			# Do not replace an existing errand or a player-set pin.
			if not app.hud.radar.focus.is_finite():app.mark("四楼天桥留影",BRIDGE)
			app.say("走到天桥上，对着西一或西七，"+("用相机拍照。" if app.mobile else "按 Q 拍照。"))
			app.write_save()
		"bridge_browse":
			if app.state=="keepsake":open("keepsake",true)
		"bridge_revert":
			if app.state!="keepsake":return true
			logbook.erase("wallpaper")
			show_on_desk(null)
			logbook["bridge_photo"]=2
			result_note="电脑已换回原背景，照片仍在相册。"
			app.switch("keepsake")
			app.write_save()
		"bridge_pause":
			if app.state!="keepsake":return true
			logbook["bridge_photo"]=3 if logbook.has("wallpaper") else (2 if not str(logbook.get("last_bridge","")).is_empty() else 0)
			unmark()
			app.play()
			app.say("相机仍在，留到下次再拍。")
			app.write_save()
		"album":open()
		"album_older","album_newer":
			if app.state=="album":flip(1 if key=="album_older" else -1)
		"album_pin":
			if app.state=="album" and previous_page=="keepsake":decorate()
		_:return false
	return true

func note(ui):
	var rows:=[]
	var stage:=goal()
	var text:="想给寝室留张照片。你来挑个角度怎么样？"
	if stage>=2 or not str(logbook.get("last_bridge","")).is_empty():
		rows.append(["bridge_browse","挑选天桥照片","靠窗书桌的电脑"])
		text="在四楼拍到的天桥，选一张留在电脑上吧。"
	rows.append(["bridge_start","去天桥拍照" if stage==0 else "带上相机","从走廊走到楼梯间，转向西一"])
	if stage==1:
		rows.append(["bridge_pause","晚点再拍","保留照片"])
		text="站在天桥上，对准两栋宿舍中的一栋，记得带上两侧的栏杆。"
	if logbook.has("wallpaper"):rows.append(["bridge_revert","换回原背景","保留照片"])
	ui.sheet("西七四楼    /    小晗的便签","从寝室到天桥",text,rows,"回到书桌",result_note if result_note!="" else "只在这台设备的游戏存档目录保存照片。")

func draw(ui):
	var s:Vector2=ui.size
	var margin:float=ui.inset+12.
	var bar:=s.y-108.
	var room:bool=previous_page=="keepsake"
	var label:="选一张做桌面" if room else "校园相册"
	ui.text(label,Vector2(margin,76.),37,ui.WHITE,true)
	if names.is_empty():
		ui.center_text("打开转盘选相机，在校园里拍下第一张照片。" if app.mobile else "按 P 拿出相机，按 Q 或鼠标左键拍下第一张照片。",s*.5,26,ui.SOFT)
	else:
		var file:=names[selected]
		var tag:="%02d    /    %02d"%[selected+1,names.size()]
		var info=captions.get(file,[])
		var caption:=str(info[0]) if info is Array and info.size()>0 else ""
		if file==newest_name and failed_last:caption="暂未写入    ·    仅本次可见"
		if file==logbook.get("wallpaper",""):caption="当前桌面   ·   "+caption
		ui.center_text(tag,Vector2(s.x-margin-85.,64.),24,ui.GOLD,true)
		var cx:=s.x*.5
		var top:=112.
		var h:=bar-top-21.
		var w:=s.x-2.*margin-214.
		var at:=Vector2(cx,top+h*.5)
		if displayed:
			var d:=displayed.get_size()
			d*=minf(w/d.x,h/d.y)
			var r:=Rect2(at-d*.5,d)
			ui.draw_rect(r.grow(4.),Color(.91,.934,.875))
			ui.draw_texture_rect(displayed,r,false)
		else:ui.center_text("这张照片已移动或无法读取。",at,24,ui.SOFT)
		if names.size()>1:
			ui.flat_button("album_newer","上一张",Rect2(margin,at.y-38.,97.,76.),false)
			ui.flat_button("album_older","下一张",Rect2(s.x-margin-97.,at.y-38.,97.,76.),false)
		if caption!="" and s.x>1160.:
			ui.center_text(caption,Vector2(cx,64.),22,ui.JADE)
		elif caption!="":ui.text(caption,Vector2(margin,bar+40.),20,ui.JADE,false,s.x*.45-margin)
		if room and displayed:
			ui.flat_button("album_pin","设为寝室桌面",Rect2(cx-129.,bar,258.,69.),true)
		elif not app.mobile and names.size()>1:ui.text("←   →     翻页",Vector2(margin,bar+44.),20,ui.SOFT)
	ui.flat_button("back","返回",Rect2(s.x-margin-156.,bar,156.,69.),false)
