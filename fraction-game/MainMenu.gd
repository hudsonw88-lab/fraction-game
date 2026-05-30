extends Node2D

func _ready() -> void:
	var vp := get_viewport().get_visible_rect().size

	var bg := TextureRect.new()
	bg.texture = load("res://assets/fractions_game_menu_393x852.png")
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.position = Vector2.ZERO
	bg.size = vp
	add_child(bg)

	var save_data := _load_save_data()

	var high_lbl := Label.new()
	high_lbl.text = "HIGH SCORE: %d" % save_data["high_score"]
	high_lbl.position = Vector2(0, 88)
	high_lbl.size = Vector2(vp.x, 52)
	high_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	high_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	high_lbl.add_theme_font_size_override("font_size", 24)
	high_lbl.add_theme_color_override("font_color", Color("#F0EED0"))
	add_child(high_lbl)

	var last_lbl := Label.new()
	last_lbl.text = "LAST SCORE: %d" % save_data["last_score"]
	last_lbl.position = Vector2(0, 144)
	last_lbl.size = Vector2(vp.x, 52)
	last_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	last_lbl.add_theme_font_size_override("font_size", 24)
	last_lbl.add_theme_color_override("font_color", Color("#F0EED0"))
	add_child(last_lbl)

	var play_btn := Button.new()
	play_btn.position = Vector2(62, 335)
	play_btn.size = Vector2(270, 150)
	_make_transparent(play_btn)
	play_btn.pressed.connect(_on_play_pressed)
	add_child(play_btn)

	var exit_btn := Button.new()
	exit_btn.position = Vector2(62, 505)
	exit_btn.size = Vector2(270, 155)
	_make_transparent(exit_btn)
	exit_btn.pressed.connect(_on_exit_pressed)
	add_child(exit_btn)

	var how_btn := Button.new()
	how_btn.position = Vector2(310, 686)
	how_btn.size = Vector2(78, 56)
	how_btn.text = "HOW TO\nPLAY"
	_make_transparent(how_btn)
	how_btn.add_theme_font_size_override("font_size", 11)
	how_btn.add_theme_color_override("font_color", Color.WHITE)
	how_btn.add_theme_color_override("font_outline_color", Color.BLACK)
	how_btn.add_theme_constant_override("outline_size", 4)
	how_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://HowToPlay.tscn"))
	add_child(how_btn)


func _make_transparent(btn: Button) -> void:
	var style := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal",   style)
	btn.add_theme_stylebox_override("hover",    style)
	btn.add_theme_stylebox_override("pressed",  style)
	btn.add_theme_stylebox_override("focus",    style)
	btn.add_theme_stylebox_override("disabled", style)


func _load_save_data() -> Dictionary:
	var result := {"high_score": 0, "last_score": 0}
	if not FileAccess.file_exists("user://save.json"):
		return result
	var f := FileAccess.open("user://save.json", FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if data is Dictionary:
		if data.has("high_score"):
			result["high_score"] = int(data["high_score"])
		if data.has("last_score"):
			result["last_score"] = int(data["last_score"])
	return result


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file("res://Main.tscn")


func _on_exit_pressed() -> void:
	get_tree().quit()
