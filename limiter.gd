extends RefCounted
## Camera frames and the 60 Hz world are independent. Frame limits apply to
## player builds. Uncapped benchmarks opt out of both the limiter and adaptive scale.
const PC_LIMITS:=[60,90,120,144,-1,0,30]
const PHONE_LIMITS:=[60,30,45,90,-1]
var app
var policy:=[]
var overlay:=false
var frames:=[]
var base:=1.
var current:=1.
var code:=-7
var paused:=false
var auto_enabled:=false
var fps:=0.
var p95:=0.
var worst:=0.
var age:=0.
var release_time:=0.
var slow_windows:=0
var after_raise:=0.
var stable_goal:=8
var fast_windows:=0
var prev:=0
var changes:=0
var allow_test:=false
var warmup:=1.
var recent:=[]
var summary:=""
func setup(game):
	app=game
	policy=PHONE_LIMITS if app.mobile else PC_LIMITS
func title()->String:
	return "跟随屏幕" if app.frame_cap==-1 else ("不限帧" if app.frame_cap==0 else str(app.frame_cap)+" 帧")
func cycle(delta:int):
	app.frame_cap=policy[posmod(policy.find(app.frame_cap)+delta,policy.size())]
func limit(quiet:bool):
	if app.quiet and not allow_test:return
	if paused==quiet and code==app.frame_cap:return
	var changed:bool=code!=app.frame_cap
	code=app.frame_cap
	paused=quiet
	if changed and not app.mobile:
		var mode:=DisplayServer.VSYNC_ADAPTIVE if code<0 else DisplayServer.VSYNC_DISABLED
		if DisplayServer.window_get_vsync_mode()!=mode:DisplayServer.window_set_vsync_mode(mode)
	Engine.max_fps=30 if quiet else maxi(0,code)
func reset():
	if not policy.has(app.frame_cap):app.frame_cap=policy[0]
	var wanted:float=([.61,.74,.9] if app.mobile else [.73,.92,1.])[app.quality]
	if base!=wanted or auto_enabled!=app.adaptive or code!=app.frame_cap:
		current=wanted
		base=wanted
		auto_enabled=app.adaptive
		release_time=0.
		after_raise=0.
		stable_goal=8
		slow_windows=0
		fast_windows=0
		warmup=1.5
		frames.clear()
		prev=0
		age=0.
	app.get_viewport().scaling_3d_scale=current
	limit(app.state not in ["play","arriving","loading"])
func record():
	if app.quiet and not allow_test and not overlay:return
	var active:bool=app.state=="play"
	limit(not active and app.state not in ["arriving","loading"])
	if not active:
		if prev!=0:
			frames.clear()
			age=0.
			slow_windows=0
			fast_windows=0
			prev=0
			warmup=.67
		return
	var now:=Time.get_ticks_usec()
	var dt:float=(now-prev)*.000001 if prev>0 else 0.
	prev=now
	if dt<=0. or dt>.64:return
	if warmup>0.:
		warmup-=dt
		return
	release_time-=dt
	after_raise-=dt
	age+=dt
	frames.append(1000.*dt)
	if age<1.017:return
	fps=frames.size()/age
	frames.sort()
	var p75:float=frames[floori(.75*frames.size())]
	p95=frames[floori(.95*frames.size())]
	worst=frames.back()
	recent.append(p95)
	if recent.size()>30:recent.pop_front()
	age=0.
	frames.clear()
	if auto_enabled and (not app.quiet or allow_test):adjust(p75)
	summary="%.0f FPS     P95  %.1f ms     %d%%"%[fps,p95,roundi(current*100.)]
func adjust(p75:float):
	var aim:=60. if not app.mobile else 45.
	if code>0:aim=minf(aim,float(code))
	var frame:=1000./aim
	slow_windows=slow_windows+1 if p75>frame*1.15 else 0
	# Keep a little credit through a single late frame. Two bad seconds
	# still take priority, and an unsuccessful increase backs off next time.
	if p75<frame*1.055 and p95<frame*1.18:fast_windows+=1
	elif p75>frame*1.15:fast_windows=0
	else:fast_windows=maxi(0,fast_windows-1)
	if release_time>0.:return
	var floor_scale:=maxf(.49 if app.mobile else .565,base-.238)
	var new_value:=current
	if slow_windows>=2:
		if after_raise>0.:stable_goal=mini(stable_goal*2,32)
		after_raise=0.
		new_value=maxf(floor_scale,current-(.12 if p75>frame*1.59 else .08))
		release_time=3.
	elif current<base-.005 and fast_windows>=stable_goal:
		new_value=base if base-current<.099 else current+.08
		after_raise=7.
		release_time=2.4
	if absf(new_value-current)<.02:return
	current=new_value
	if is_equal_approx(current,base) and stable_goal>8:stable_goal=maxi(8,stable_goal-4)
	app.get_viewport().scaling_3d_scale=current
	changes+=1
	slow_windows=0
	fast_windows=0
	warmup=.55
func draw(ui):
	if not overlay or app.mobile:return
	var q:=Vector2(ui.inset+5.,31.)
	ui.draw_rect(Rect2(q,Vector2(365.,68.)),Color(.007,.027,.042,.86))
	ui.text(summary if not summary.is_empty() else "正在采集帧时间",q+Vector2(12.,26.),19,ui.WHITE,true)
	for i in recent.size():
		var h:=minf(27.,float(recent[i])*.86)
		var col:Color=ui.JADE if recent[i]<=16.68 else (ui.GOLD if recent[i]<=33.34 else Color("fb8b79"))
		ui.draw_rect(Rect2(q+Vector2(12.+i*11.4,60.-h),Vector2(9.,h)),col)
