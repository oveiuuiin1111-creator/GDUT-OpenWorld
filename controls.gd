extends RefCounted
## Commands are captured independently of the actor. Simulation consumes a tick-numbered snapshot.
var buttons:Dictionary={}
var press:Dictionary={}
var move_stick:=Vector2.ZERO
var touch_run:=false
var sequence:=0
var actor_id:=1
var drag_id:=-1
var pad_id:=-1
var pad_center:=Vector2.ZERO
var pad_tip:=Vector2.ZERO

func reset()->void:
	buttons.clear()
	press.clear()
	move_stick=Vector2.ZERO
	touch_run=false
	drag_id=-1
	pad_id=-1
	pad_tip=Vector2.ZERO

func key(ev:InputEventKey)->void:
	var code:=ev.physical_keycode if ev.physical_keycode else ev.keycode
	if ev.pressed:
		buttons[code]=true
		if not ev.echo:press[code]=true
	else:
		buttons.erase(code)

func is_down(code:int)->bool:return buttons.has(code)
func intent()->Dictionary:
	var key_axes:=Vector2(int(is_down(KEY_D) or is_down(KEY_RIGHT))-int(is_down(KEY_A) or is_down(KEY_LEFT)),int(is_down(KEY_W) or is_down(KEY_UP))-int(is_down(KEY_S) or is_down(KEY_DOWN)))
	sequence+=1
	var result:={"seq":sequence,"id":actor_id,"move":(move_stick+key_axes).limit_length(),"run":is_down(KEY_SHIFT) or touch_run,"slow":is_down(KEY_CTRL),"jump":press.has(KEY_SPACE),"brake":is_down(KEY_SPACE),"interact":press.has(KEY_E),"board":press.has(KEY_F),"horn":is_down(KEY_H)}
	press.clear()
	return result
