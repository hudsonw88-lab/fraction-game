extends Node2D

func _ready() -> void:
	var vp := get_viewport().get_visible_rect().size

	var bg := ColorRect.new()
	bg.color = Color("#1a1a2e")
	bg.position = Vector2.ZERO
	bg.size = vp
	add_child(bg)

	var title := Label.new()
	title.text = "HOW TO PLAY"
	title.position = Vector2(0, 28)
	title.size = Vector2(vp.x, 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 4)
	add_child(title)

	var btn_h := 54.0
	var btn_margin := 20.0
	var scroll_top := 84.0
	var scroll_h := vp.y - scroll_top - btn_h - btn_margin * 2

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(0, scroll_top)
	scroll.size = Vector2(vp.x, scroll_h)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin_box := MarginContainer.new()
	margin_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_box.add_theme_constant_override("margin_left",   20)
	margin_box.add_theme_constant_override("margin_right",  20)
	margin_box.add_theme_constant_override("margin_top",     8)
	margin_box.add_theme_constant_override("margin_bottom",  8)
	scroll.add_child(margin_box)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	margin_box.add_child(vbox)

	var lines := [
		"SWIPE a connected path of 3 or more equivalent fractions to clear them.",
		"Connections are horizontal and vertical only.",
		"Tiles fall after each clear. Every 5 turns a new wave spawns.",
		"Game over when the grid is full and a wave can't fit.",
		"",
		"COLOURS — matching colours in your chain earn a multiplier bonus.",
		"",
		"POWER-UPS (join any chain if the adjacent tile matches their border colour):",
		"💣 BOMB — destroys all tiles in a 3×3 area",
		"❄️ STALL — delays the next wave by 1 turn",
		"🎨 COLOUR BLAST — repaints nearby tiles a new colour",
		"🔄 FAMILY SWAP — convert one fraction family to another",
		"",
		"SHUFFLE — 3 per game. Costs 1 turn. Use when stuck.",
	]

	for line in lines:
		var lbl := Label.new()
		lbl.text = line
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		vbox.add_child(lbl)

	var back_btn := Button.new()
	back_btn.position = Vector2((vp.x - 160.0) / 2.0, vp.y - btn_h - btn_margin)
	back_btn.size = Vector2(160.0, btn_h)
	back_btn.text = "BACK"
	back_btn.add_theme_font_size_override("font_size", 20)
	back_btn.add_theme_color_override("font_color", Color.WHITE)
	var back_style := StyleBoxFlat.new()
	back_style.bg_color = Color("#3a3a50")
	back_style.corner_radius_top_left    = 10
	back_style.corner_radius_top_right   = 10
	back_style.corner_radius_bottom_left  = 10
	back_style.corner_radius_bottom_right = 10
	back_btn.add_theme_stylebox_override("normal",  back_style)
	back_btn.add_theme_stylebox_override("hover",   back_style)
	back_btn.add_theme_stylebox_override("pressed", back_style)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://MainMenu.tscn"))
	add_child(back_btn)
