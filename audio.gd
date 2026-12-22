extends Node3D
## Proximity voices, environmental recordings, feedback and powertrain beds.
var app
var beds:Dictionary={}
var streams:Dictionary={}
var voices:Array[AudioStreamPlayer3D]=[]
var cues:Array[AudioStreamPlayer3D]=[]
var voice_idx:=0
var fx_idx:=0
var cooldown:Dictionary={}
var seat_noise:=0.
var hum:=0.
var clock:=0.
var playing:=false
var foreground:AudioStreamPlayer
var vo_left:=0.
var vo_key:=""

func sample(key:String)->AudioStream:
	if not streams.has(key):
		for ext in ["ogg","wav","mp3"]:
			var p="res://data/audio/"+key+"."+ext
			if ResourceLoader.exists(p):
				streams[key]=load(p)
				break
	return streams.get(key,null)

func setup(game):
	app=game
	for i in 13:
		var p:=AudioStreamPlayer3D.new()
		p.max_distance=33. if i<4 else 48.
		p.unit_size=5.7
		p.max_db=1.
		p.attenuation_filter_cutoff_hz=7340.
		add_child(p)
		if i<4:voices.append(p)
		else:cues.append(p)
	for key in ["door_close","door_open","horn","bell","tick","chime","coin","bump","bubbles","step01","step02","step03","step04","step05","step06"]:sample(key)
	foreground=AudioStreamPlayer.new()
	add_child(foreground)
	for key in ["birds","wind","motor","wheel","spokes","radio_warn","crowd","rain_court","vent"]:
		var s:=AudioStreamPlayer.new()
		s.stream=sample(key)
		if key in ["rain_court","vent"] and s.stream is AudioStreamOggVorbis:s.stream.loop=true
		s.volume_db=-70.
		beds[key]=s
		add_child(s)

func emit_fx(key:String,where:Vector3,db:float=-5.):
	if not is_inside_tree():return
	var p:=cues[fx_idx]
	fx_idx=(fx_idx+1)%cues.size()
	p.position=where+Vector3.UP*.86
	p.stream=sample(key)
	p.pitch_scale=randf_range(.95,1.035)
	p.volume_db=db
	if p.stream:p.play()

func speak(key:String,where:Vector3,immediate:=false)->bool:
	if not is_inside_tree() or key.is_empty():return false
	if not immediate and cooldown.get(key,0.)>clock:return false
	var stream=sample(key)
	if not stream:return false
	if immediate:
		foreground.stream=stream
		foreground.volume_db=-3.
		foreground.play()
	else:
		var p=voices[voice_idx]
		voice_idx=(voice_idx+1)%voices.size()
		p.position=where+Vector3.UP*1.54
		p.volume_db=-1.
		p.stream=stream
		p.play()
	cooldown[key]=clock+9.
	vo_left=stream.get_length()
	vo_key=key
	return true

func feed(key:String,amplitude:float,rate:float,dt:float):
	var p:AudioStreamPlayer=beds[key]
	if not p.stream:return
	var desire:float=linear_to_db(maxf(.00005,amplitude))
	p.volume_db=move_toward(p.volume_db,desire,dt*83.)
	p.pitch_scale=lerpf(p.pitch_scale,rate,dt*8.)
	if amplitude>.001 and not p.playing:p.play()
	elif p.playing and p.volume_db< -78.:p.stop()

func tick(dt:float):
	clock+=dt
	vo_left-=dt
	var active:bool=app.state=="play"
	if not active and playing:
		for p in voices+cues:p.stream_paused=true
	if active and not playing:
		for p in voices+cues:p.stream_paused=false
	playing=active
	var speed:float=absf(app.player.speed) if active else 0.
	var kind:String=app.rider_kind()
	var outdoors:=1. if app.state=="play" else .36 if app.state=="menu" else .0
	var indoors:bool=active and app.weatherfield.serviced
	var cover:float=app.weatherfield.coverage
	var weather:float=app.land.wet
	var rain_volume:float=weather*outdoors*lerpf(.56,.129,cover)
	outdoors*=lerpf(1.,.21,cover)
	var car:bool=kind=="car" and active
	var evening:float=1. if app.time>6. and app.time<19.15 else .13
	var hush:=.57 if vo_left>0. else 1.
	feed("rain_court",rain_volume*hush,1.,dt)
	feed("vent",.101*cover*hush if indoors else 0.,1.,dt)
	feed("birds",.125*outdoors*evening*hush*(1.-weather*.77),.988,dt)
	feed("wind",(.19+.004*speed)*outdoors*hush,1.,dt)
	feed("motor",minf(.31,.081+.014*speed)*hush if car else 0.,.85+speed*.072,dt)
	feed("wheel",minf(.22,.015*speed) if car else .0,1.+speed*.015,dt)
	feed("spokes",minf(.17,.037*speed) if kind=="bicycle" else .0,.87+speed*.049,dt)
	feed("radio_warn",(.039+.012*app.alert)*hush if app.alert>=2 and active else .0,1.,dt)
	feed("crowd",.0,1.,dt)
