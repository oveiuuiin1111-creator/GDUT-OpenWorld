extends RefCounted
## A profile is either complete or ignored. A stale fallback must never replace
## a valid primary file, including a round closed by the player.
static func number(v:Variant)->bool:
	return (v is int or v is float) and is_finite(float(v))
static func validate(c:ConfigFile)->bool:
	if c.get_value("game","version",-1)!=3:return false
	for section in ["game","person","garage","sky","story"]:
		if not c.has_section(section):return false
	for key in ["cash","equipped","day","time"]:
		if not number(c.get_value("game",key,null)):return false
	if int(c.get_value("game","equipped")) not in range(6):return false
	var stock=c.get_value("game","stock",null)
	if not stock is Array or stock.size()!=6:return false
	for n in stock:
		if not number(n):return false
	for key in ["health","stamina","yaw","pitch","walk_meters"]:
		if not number(c.get_value("person",key,null)):return false
	var spot=c.get_value("person","spot",null)
	if not spot is Vector3 or not spot.is_finite() or absf(spot.x)>1800. or spot.y< -8. or spot.y>220. or absf(spot.z)>1500.:return false
	if not c.get_value("person","first",null) is bool:return false
	var records=c.get_value("garage","vehicles",null)
	if not records is Array or records.size()>256:return false
	for car in records:
		if not car is Array or car.size()!=7:return false
		if not car[0] is String or not car[1] is Vector3 or not car[1].is_finite():return false
		if not number(car[2]) or not car[3] is String or not number(car[4]) or not car[5] is Vector4 or not car[5].is_finite() or not number(car[6]):return false
	var dist=c.get_value("garage","dist",null)
	if not dist is Vector2 or not dist.is_finite() or not c.get_value("garage","current",null) is String:return false
	if not number(c.get_value("sky","rain",null)):return false
	var alert=c.get_value("story","alert",null)
	if not alert is Dictionary or not number(alert.get("n")) or not alert.get("log") is Array:return false
	if not number(alert.get("severity")) or not alert.get("hurt") is bool or not alert.get("reason") is String:return false
	var flags=c.get_value("game","flags",null)
	if not flags is Dictionary:return false
	var journey=flags.get("journey")
	if not journey is Dictionary:return false
	for k in ["active","step","best","rush","races","photos"]:
		if not number(journey.get(k)):return false
	for k in ["done","paused","rewards","stamps"]:
		if not journey.get(k) is Array:return false
	var n:=int(journey.active)
	if n< -1 or n>=preload("res://stories.gd").CONTRACTS.size():return false
	if n>=0 and (journey.step<0 or journey.step>=preload("res://stories.gd").CONTRACTS[n][5].size()):return false
	if flags.has("living"):
		var living=flags.living
		if not living is Dictionary or not living.get("stamps") is Array:return false
		for k in ["shirt","collect","meals","spent"]:
			if not number(living.get(k)):return false
		if int(living.shirt) not in range(4):return false
	return true

static func read(path:String)->ConfigFile:
	if not FileAccess.file_exists(path):return null
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()<256 or f.get_length()>8388608:return null
	var payload:=f.get_as_text()
	f.close()
	var c:=ConfigFile.new()
	if c.parse(payload)!=OK or not validate(c):return null
	return c

static func choose(path:String)->String:
	for suffix in ["",".tmp",".bak"]:
		if read(path+suffix)!=null:return path+suffix
	return ""

static func preserve(path:String)->Error:
	var prefix:=path+".unreadable_"+str(int(Time.get_unix_time_from_system()))
	var new_path:=prefix
	var j:=0
	while FileAccess.file_exists(new_path):
		j+=1
		new_path=prefix+"_"+str(j)
	return DirAccess.copy_absolute(path,new_path)

static func commit(path:String,source:ConfigFile)->Error:
	if not validate(source):return ERR_INVALID_DATA
	var pending:=path+".tmp"
	var previous:=read(path)
	if previous==null and FileAccess.file_exists(path):
		var saved:=preserve(path)
		if saved!=OK:return saved
	if previous==null and read(pending)!=null:
		# Last run may have stopped after verifying its temporary write.
		var promoted:=DirAccess.rename_absolute(pending,path)
		if promoted!=OK:return promoted
		previous=read(path)
	var status:=source.save(pending)
	if status!=OK:return status
	if read(pending)==null:return ERR_FILE_CORRUPT
	if previous!=null:
		var backup:=path+".bak"
		status=DirAccess.copy_absolute(path,backup+".next")
		if status!=OK:return status
		if read(backup+".next")==null:return ERR_FILE_CORRUPT
		status=DirAccess.rename_absolute(backup+".next",backup)
		if status!=OK:return status
	return DirAccess.rename_absolute(pending,path)
