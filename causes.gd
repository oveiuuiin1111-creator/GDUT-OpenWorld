extends RefCounted
## Shared signed game-state prose. Generated dialogue text and audio refer to the same line.
const SPEECH="res://data/lines.geom"
var phrases:Dictionary={}
func _init():
	if FileAccess.file_exists(SPEECH):phrases=JSON.parse_string(FileAccess.get_file_as_string(SPEECH))
func caption(k:String)->String:
	if phrases.has(k):return phrases[k][1]
	return "刚刚走神了一下，我们聊到哪儿了？"
