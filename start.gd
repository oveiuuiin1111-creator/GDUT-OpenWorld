extends Node
func _ready():
	if FileAccess.file_exists("res://data/campus.gdw") and ResourceLoader.exists("res://data/NotoSansSC-VF.ttf"):
		var theme := Theme.new()
		theme.default_font = load("res://data/NotoSansSC-VF.ttf")
		get_tree().root.theme = theme
		get_tree().call_deferred("change_scene_to_file","res://world.tscn")
		return
	var message := Label.new()
	message.text = "GDUT Open World   /   0.4.0\n\nSource edition   ·   Campus assets missing\nSee README.md and assets.sha256 before launching the campus."
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size",32)
	add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
