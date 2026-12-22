extends SceneTree
const Store = preload("res://save_store.gd")
func _init():
	var ok = Store.number(3.0) and not Store.number(NAN) and not Store.number(INF) and not Store.number("3") and not Store.validate(ConfigFile.new())
	print("Save validation: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
