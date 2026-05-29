extends Node2D

const GRID_COLS := 7
const GRID_ROWS := 12
const MARGIN := 20.0
const GAP := 6.0
const CORNER_RADIUS := 10

const FAMILIES: Dictionary = {
	"1/2": [[1,2],[2,4],[3,6],[4,8],[5,10],[6,12]],
	"1/3": [[1,3],[2,6],[3,9],[4,12]],
	"2/3": [[2,3],[4,6],[6,9],[8,12]],
	"1/4": [[1,4],[2,8],[3,12]],
	"3/4": [[3,4],[6,8],[9,12]],
}

# Spawn weights after the 5% power-up check (must sum to 1.0)
const FAMILY_WEIGHTS: Dictionary = {
	"1/2": 0.40,
	"1/3": 0.20,
	"2/3": 0.20,
	"1/4": 0.10,
	"3/4": 0.10,
}

# Irreducible fractions that belong to no playable family — act as obstacles
const TRAPS: Array = [
	[2,5],[3,5],[4,5],[1,6],[5,6],[3,7],[5,8],[7,8],[4,9],[5,9]
]

const TILE_COLORS: Array[Color] = [
	Color("#0077BB"),
	Color("#33BBEE"),
	Color("#009988"),
	Color("#EE7733"),
	Color("#CC3311"),
]
const FILLER_COLOR := Color("#2e2e3a")

const POWERUP_TYPES: Array = ["bomb", "colour_blast", "stall", "family_swap"]
const POWERUP_LABELS: Dictionary = {
	"bomb":         "💣",
	"colour_blast": "🎨",
	"stall":        "❄️",
	"family_swap":  "🔄",
}
const POWERUP_COLORS: Dictionary = {
	"bomb":         Color("#c04020"),
	"colour_blast": Color("#c020a0"),
	"stall":        Color("#2080c0"),
	"family_swap":  Color("#20c050"),
}

const TOP_BAR_H        := 56.0
const TURNS_PER_WAVE   := 5
const WAVE_MIN         := 15
const WAVE_MAX         := 20

# grid_data[row][col] = { family, display, num, den, is_filler, is_wildcard,
#                         powerup_type, node, style, base_color }
# null during mid-clear before refill — should be full at all other times.
var grid_data: Array = []
var _active_families: Array = []
var _tile_w: float
var _tile_h: float
var _grid_top: float
var _score: int = 0
var _turn_count: int = 0
var _next_wave_turn: int = TURNS_PER_WAVE
var _shuffles_remaining: int = 3
var _score_label: Label
var _wave_label: Label
var _shuffle_button: Button
var _multiplier_label: Label
var _multiplier_sub_label: Label
var _game_over: bool = false
var _game_over_overlay: ColorRect
var _game_over_score: Label
var _is_dragging := false
var _drag_start_cell: Vector2i = Vector2i(-1, -1)
var _selected: Array[Vector2i] = []
var is_animating := false
var _powerup_spawn_counter: int = 0
var _picker_active := false
var _picker_rects: Array = []   # Array of {rect: Rect2, value: String}
var _picker_chosen := ""
var _picker_done := false
var _pause_overlay: ColorRect = null
var _tile_font: FontFile


# --- Equivalence ---

func are_equivalent(a: Dictionary, b: Dictionary) -> bool:
	if a["is_filler"] or b["is_filler"]:
		return false
	if a["is_wildcard"] or b["is_wildcard"]:
		return false
	return a["num"] * b["den"] == b["num"] * a["den"]


func _chain_anchor(chain: Array) -> Variant:
	for cell in chain:
		var d: Dictionary = grid_data[cell.y][cell.x]
		if not d["is_wildcard"] and not d["is_filler"]:
			return d
	return null


# --- Startup ---

func _ready() -> void:
	_tile_font = load("res://assets/fonts/Silkscreen-Regular.ttf")
	var vp_size := get_viewport().get_visible_rect().size
	_grid_top = MARGIN + TOP_BAR_H
	_tile_w = (vp_size.x - MARGIN * 2.0 - GAP * (GRID_COLS - 1)) / GRID_COLS
	_tile_w = minf(_tile_w, (vp_size.x - MARGIN * 2.0 - GAP * float(GRID_COLS - 1)) / float(GRID_COLS))
	_tile_h = (vp_size.y - _grid_top - MARGIN - GAP * (GRID_ROWS - 1)) / GRID_ROWS

	var bg := ColorRect.new()
	bg.color = Color("#1a1a2e")
	bg.position = Vector2.ZERO
	bg.size = vp_size
	bg.z_index = -2
	add_child(bg)
	move_child(bg, 0)

	var shared_border_style := StyleBoxFlat.new()
	shared_border_style.bg_color = Color(0, 0, 0, 0)
	shared_border_style.set_border_width_all(2)
	shared_border_style.border_color = Color("#4a4a6a")
	shared_border_style.corner_radius_top_left    = CORNER_RADIUS
	shared_border_style.corner_radius_top_right   = CORNER_RADIUS
	shared_border_style.corner_radius_bottom_left  = CORNER_RADIUS
	shared_border_style.corner_radius_bottom_right = CORNER_RADIUS

	var grid_border := Panel.new()
	grid_border.position = Vector2(MARGIN / 2, _grid_top - GAP)
	grid_border.size = Vector2(vp_size.x - MARGIN, vp_size.y - _grid_top - MARGIN / 2)
	grid_border.z_index = -1
	grid_border.add_theme_stylebox_override("panel", shared_border_style)
	add_child(grid_border)
	move_child(grid_border, 1)

	var hud_line := ColorRect.new()
	hud_line.color = Color("#4a4a6a")
	hud_line.position = Vector2(0, _grid_top - GAP)
	hud_line.size = Vector2(vp_size.x, 2)
	hud_line.z_index = -1
	add_child(hud_line)

	_score_label = Label.new()
	_score_label.position = Vector2(0, 0)
	_score_label.size = Vector2(vp_size.x * 0.3, _grid_top)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 20)
	_score_label.add_theme_color_override("font_color", Color.WHITE)
	_score_label.text = "0"
	add_child(_score_label)

	var btn_w := vp_size.x * 0.26
	_shuffle_button = Button.new()
	_shuffle_button.position = Vector2(vp_size.x * 0.3 + 4, 3)
	_shuffle_button.size = Vector2(btn_w - 8, _grid_top - 6)
	_shuffle_button.add_theme_font_size_override("font_size", 12)
	_shuffle_button.add_theme_color_override("font_color", Color.WHITE)
	_shuffle_button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color("#3a3a50")
	btn_normal.corner_radius_top_left    = 6
	btn_normal.corner_radius_top_right   = 6
	btn_normal.corner_radius_bottom_left  = 6
	btn_normal.corner_radius_bottom_right = 6
	var btn_disabled := StyleBoxFlat.new()
	btn_disabled.bg_color = Color("#252530")
	btn_disabled.corner_radius_top_left    = 6
	btn_disabled.corner_radius_top_right   = 6
	btn_disabled.corner_radius_bottom_left  = 6
	btn_disabled.corner_radius_bottom_right = 6
	_shuffle_button.add_theme_stylebox_override("normal",   btn_normal)
	_shuffle_button.add_theme_stylebox_override("hover",    btn_normal)
	_shuffle_button.add_theme_stylebox_override("pressed",  btn_normal)
	_shuffle_button.add_theme_stylebox_override("disabled", btn_disabled)
	_shuffle_button.text = "Shuffle\n%d left" % _shuffles_remaining
	_shuffle_button.pressed.connect(_on_shuffle_pressed)
	add_child(_shuffle_button)

	_wave_label = Label.new()
	_wave_label.position = Vector2(vp_size.x * 0.56, 0)
	_wave_label.size = Vector2(vp_size.x * 0.44 - 54.0, _grid_top)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wave_label.add_theme_font_size_override("font_size", 13)
	_wave_label.add_theme_color_override("font_color", Color.WHITE)
	_wave_label.text = "Next wave: %d" % TURNS_PER_WAVE
	add_child(_wave_label)

	var mb_size := 44.0
	var mb_margin := 6.0
	var menu_btn := Button.new()
	menu_btn.position = Vector2(vp_size.x - mb_size - mb_margin, (_grid_top - mb_size) / 2.0)
	menu_btn.size = Vector2(mb_size, mb_size)
	menu_btn.text = "..."
	menu_btn.add_theme_font_size_override("font_size", 16)
	menu_btn.add_theme_color_override("font_color", Color.WHITE)
	var mb_style := StyleBoxFlat.new()
	mb_style.bg_color = Color("#3a3a50")
	var mb_r := int(mb_size / 2.0)
	mb_style.corner_radius_top_left    = mb_r
	mb_style.corner_radius_top_right   = mb_r
	mb_style.corner_radius_bottom_left  = mb_r
	mb_style.corner_radius_bottom_right = mb_r
	menu_btn.add_theme_stylebox_override("normal",  mb_style)
	menu_btn.add_theme_stylebox_override("hover",   mb_style)
	menu_btn.add_theme_stylebox_override("pressed", mb_style)
	menu_btn.pressed.connect(_on_menu_pressed)
	add_child(menu_btn)

	_multiplier_label = Label.new()
	_multiplier_label.position = Vector2(0, vp_size.y * 0.5 - 40)
	_multiplier_label.size = Vector2(vp_size.x, 80)
	_multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_multiplier_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_multiplier_label.add_theme_font_size_override("font_size", 64)
	_multiplier_label.add_theme_color_override("font_color", Color.YELLOW)
	_multiplier_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_multiplier_label.add_theme_constant_override("outline_size", 8)
	_multiplier_label.text = "2x!"
	_multiplier_label.modulate.a = 0.0
	var multiplier_layer := CanvasLayer.new()
	multiplier_layer.layer = 10
	add_child(multiplier_layer)
	multiplier_layer.add_child(_multiplier_label)

	_multiplier_sub_label = Label.new()
	_multiplier_sub_label.position = Vector2(0, vp_size.y * 0.5 + 40)
	_multiplier_sub_label.size = Vector2(vp_size.x, 80)
	_multiplier_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_multiplier_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_multiplier_sub_label.add_theme_font_size_override("font_size", 64)
	_multiplier_sub_label.add_theme_color_override("font_color", Color.YELLOW)
	_multiplier_sub_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_multiplier_sub_label.add_theme_constant_override("outline_size", 8)
	_multiplier_sub_label.text = ""
	_multiplier_sub_label.modulate.a = 0.0
	multiplier_layer.add_child(_multiplier_sub_label)

	_game_over_overlay = ColorRect.new()
	_game_over_overlay.color = Color(0, 0, 0, 0.82)
	_game_over_overlay.position = Vector2.ZERO
	_game_over_overlay.size = vp_size
	_game_over_overlay.z_index = 10
	_game_over_overlay.visible = false

	var go_title := Label.new()
	go_title.position = Vector2(0, vp_size.y * 0.35)
	go_title.size = Vector2(vp_size.x, 80)
	go_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	go_title.add_theme_font_size_override("font_size", 56)
	go_title.add_theme_color_override("font_color", Color.WHITE)
	go_title.text = "Game Over"
	_game_over_overlay.add_child(go_title)

	_game_over_score = Label.new()
	_game_over_score.position = Vector2(0, vp_size.y * 0.35 + 90)
	_game_over_score.size = Vector2(vp_size.x, 50)
	_game_over_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_game_over_score.add_theme_font_size_override("font_size", 32)
	_game_over_score.add_theme_color_override("font_color", Color.WHITE)
	_game_over_score.text = ""
	_game_over_overlay.add_child(_game_over_score)

	var go_again_btn := Button.new()
	go_again_btn.position = Vector2((vp_size.x - 200.0) / 2.0, vp_size.y * 0.35 + 157.0)
	go_again_btn.size = Vector2(200.0, 54.0)
	go_again_btn.text = "Play Again"
	go_again_btn.add_theme_font_size_override("font_size", 20)
	go_again_btn.add_theme_color_override("font_color", Color.WHITE)
	var go_again_sty := StyleBoxFlat.new()
	go_again_sty.bg_color = Color("#3a3a50")
	go_again_sty.corner_radius_top_left    = 10
	go_again_sty.corner_radius_top_right   = 10
	go_again_sty.corner_radius_bottom_left  = 10
	go_again_sty.corner_radius_bottom_right = 10
	go_again_btn.add_theme_stylebox_override("normal",  go_again_sty)
	go_again_btn.add_theme_stylebox_override("hover",   go_again_sty)
	go_again_btn.add_theme_stylebox_override("pressed", go_again_sty)
	go_again_btn.pressed.connect(func(): get_tree().reload_current_scene())
	_game_over_overlay.add_child(go_again_btn)

	var go_menu_btn := Button.new()
	go_menu_btn.position = Vector2((vp_size.x - 200.0) / 2.0, vp_size.y * 0.35 + 224.0)
	go_menu_btn.size = Vector2(200.0, 54.0)
	go_menu_btn.text = "Main Menu"
	go_menu_btn.add_theme_font_size_override("font_size", 20)
	go_menu_btn.add_theme_color_override("font_color", Color.WHITE)
	var go_btn_sty := StyleBoxFlat.new()
	go_btn_sty.bg_color = Color("#3a3a50")
	go_btn_sty.corner_radius_top_left    = 10
	go_btn_sty.corner_radius_top_right   = 10
	go_btn_sty.corner_radius_bottom_left  = 10
	go_btn_sty.corner_radius_bottom_right = 10
	go_menu_btn.add_theme_stylebox_override("normal",  go_btn_sty)
	go_menu_btn.add_theme_stylebox_override("hover",   go_btn_sty)
	go_menu_btn.add_theme_stylebox_override("pressed", go_btn_sty)
	go_menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://MainMenu.tscn"))
	_game_over_overlay.add_child(go_menu_btn)

	add_child(_game_over_overlay)

	_seed_grid()

	for row in GRID_ROWS:
		for col in GRID_COLS:
			_spawn_tile(row, col)

	print("viewport width:    ", vp_size.x)
	print("tile_w:            ", _tile_w)
	print("grid total width:  ", MARGIN * 2 + GRID_COLS * _tile_w + (GRID_COLS - 1) * GAP)
	print("grid border width: ", vp_size.x - MARGIN)


# --- Grid seeding ---

func _seed_grid() -> void:
	grid_data.clear()
	for _r in GRID_ROWS:
		var row_arr: Array = []
		for _c in GRID_COLS:
			row_arr.append(null)
		grid_data.append(row_arr)
	_active_families = FAMILIES.keys()
	var count := GRID_ROWS * GRID_COLS
	for i in count:
		var row := i / GRID_COLS
		var col := i % GRID_COLS
		grid_data[row][col] = _tick_spawn_counter(_random_tile_initial())



func _empty_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for row in GRID_ROWS:
		for col in GRID_COLS:
			if grid_data[row][col] == null:
				result.append(Vector2i(col, row))
	return result



# --- Tile data constructors ---

func _make_tile(fkey: String, form: Array) -> Dictionary:
	return {
		"family":       fkey,
		"display":      "%d/%d" % [form[0], form[1]],
		"num":          form[0],
		"den":          form[1],
		"is_filler":    false,
		"is_wildcard":  false,
		"powerup_type": "",
		"node":         null,
		"style":        null,
		"base_color":   Color.WHITE,
	}


func _make_filler(num: int, den: int) -> Dictionary:
	return {
		"family":       "",
		"display":      "%d/%d" % [num, den],
		"num":          num,
		"den":          den,
		"is_filler":    true,
		"is_wildcard":  false,
		"powerup_type": "",
		"node":         null,
		"style":        null,
		"base_color":   Color.WHITE,
	}


func _make_powerup(ptype: String) -> Dictionary:
	var mc: Color = TILE_COLORS[randi() % TILE_COLORS.size()]
	return {
		"family":       "",
		"display":      POWERUP_LABELS[ptype],
		"num":          0,
		"den":          0,
		"is_filler":    false,
		"is_wildcard":  true,
		"powerup_type": ptype,
		"node":         null,
		"style":        null,
		"base_color":   POWERUP_COLORS[ptype],
		"match_color":  mc,
	}


# --- Random tile pickers ---

func _pick_powerup_type() -> String:
	var r := randf()
	if r < 0.40: return "bomb"
	if r < 0.70: return "stall"
	if r < 0.90: return "colour_blast"
	return "family_swap"


func _random_tile_initial() -> Dictionary:
	var r := randf()
	if r < 0.02:
		return _make_powerup(_pick_powerup_type())
	if r < 0.07:
		var f: Array = TRAPS[randi() % TRAPS.size()]
		return _make_filler(f[0], f[1])
	var fkey := _pick_weighted_family()
	var forms: Array = FAMILIES[fkey]
	return _make_tile(fkey, forms[randi() % forms.size()])


func _random_tile_wave() -> Dictionary:
	var r := randf()
	if r < 0.05:
		return _make_powerup(_pick_powerup_type())
	if r < 0.13:
		var f: Array = TRAPS[randi() % TRAPS.size()]
		return _make_filler(f[0], f[1])
	var fkey := _pick_weighted_family()
	var forms: Array = FAMILIES[fkey]
	return _make_tile(fkey, forms[randi() % forms.size()])


func _pick_weighted_family() -> String:
	var r := randf()
	var cum := 0.0
	for fkey in _active_families:
		cum += FAMILY_WEIGHTS[fkey]
		if r < cum:
			return fkey
	return _active_families[-1]


func _tick_spawn_counter(tile: Dictionary) -> Dictionary:
	_powerup_spawn_counter += 1
	if _powerup_spawn_counter >= 20:
		_powerup_spawn_counter = 0
		return _make_powerup(_pick_powerup_type())
	if tile["is_wildcard"]:
		_powerup_spawn_counter = 0
	return tile


# --- Tile node management ---

func _add_powerup_icon(tile: Panel, ptype: String) -> void:
	var tw := _tile_w
	var th := _tile_h
	var cx := tw / 2.0
	var cy := th / 2.0
	var unit: float = min(tw, th) * 0.42

	match ptype:
		"bomb":
			var r := unit * 0.62
			var body := Panel.new()
			body.position = Vector2(cx - r, cy - r + unit * 0.08)
			body.size = Vector2(r * 2.0, r * 2.0)
			var bs := StyleBoxFlat.new()
			bs.bg_color = Color(0.08, 0.05, 0.02)
			var ri := int(r)
			bs.corner_radius_top_left    = ri
			bs.corner_radius_top_right   = ri
			bs.corner_radius_bottom_left  = ri
			bs.corner_radius_bottom_right = ri
			body.add_theme_stylebox_override("panel", bs)
			tile.add_child(body)
			var fuse := Line2D.new()
			fuse.width = max(2.0, unit * 0.1)
			fuse.default_color = Color(0.9, 0.7, 0.2)
			fuse.add_point(Vector2(cx + r * 0.5, cy - r * 0.25))
			fuse.add_point(Vector2(cx + r * 0.9, cy - r * 1.05))
			tile.add_child(fuse)

		"stall":
			var arm := unit * 0.82
			for i in 3:
				var angle := PI / 3.0 * i
				var line := Line2D.new()
				line.width = max(2.0, unit * 0.1)
				line.default_color = Color.WHITE
				line.add_point(Vector2(cx + cos(angle) * arm, cy + sin(angle) * arm))
				line.add_point(Vector2(cx - cos(angle) * arm, cy - sin(angle) * arm))
				tile.add_child(line)
			var bar_len := arm * 0.28
			var bar_dist := arm * 0.52
			for i in 6:
				var angle := PI / 3.0 * i
				var mid := Vector2(cx + cos(angle) * bar_dist, cy + sin(angle) * bar_dist)
				var perp := Vector2(-sin(angle), cos(angle))
				var bar := Line2D.new()
				bar.width = max(1.5, unit * 0.08)
				bar.default_color = Color.WHITE
				bar.add_point(mid - perp * bar_len)
				bar.add_point(mid + perp * bar_len)
				tile.add_child(bar)

		"colour_blast":
			var ray_inner := unit * 0.25
			var ray_outer := unit * 0.78
			for i in 8:
				var angle := TAU / 8.0 * i
				var ray := Line2D.new()
				ray.width = max(2.0, unit * 0.1)
				ray.default_color = Color.WHITE
				ray.add_point(Vector2(cx + cos(angle) * ray_inner, cy + sin(angle) * ray_inner))
				ray.add_point(Vector2(cx + cos(angle) * ray_outer, cy + sin(angle) * ray_outer))
				tile.add_child(ray)
			var r := unit * 0.22
			var circ := Panel.new()
			circ.position = Vector2(cx - r, cy - r)
			circ.size = Vector2(r * 2.0, r * 2.0)
			var cs := StyleBoxFlat.new()
			cs.bg_color = Color.WHITE
			var ri := int(r)
			cs.corner_radius_top_left    = ri
			cs.corner_radius_top_right   = ri
			cs.corner_radius_bottom_left  = ri
			cs.corner_radius_bottom_right = ri
			circ.add_theme_stylebox_override("panel", cs)
			tile.add_child(circ)

		"family_swap":
			var aw := unit * 0.78
			var ah := unit * 0.28
			var gap := unit * 0.22
			var x_left  := cx - aw * 0.5
			var x_right := cx + aw * 0.5

			var y1 := cy - gap
			var arr1 := Line2D.new()
			arr1.width = max(2.0, unit * 0.1)
			arr1.default_color = Color.WHITE
			arr1.add_point(Vector2(x_right, y1))
			arr1.add_point(Vector2(x_left, y1))
			tile.add_child(arr1)
			var head1 := Line2D.new()
			head1.width = max(2.0, unit * 0.1)
			head1.default_color = Color.WHITE
			head1.add_point(Vector2(x_left + ah, y1 - ah * 0.65))
			head1.add_point(Vector2(x_left, y1))
			head1.add_point(Vector2(x_left + ah, y1 + ah * 0.65))
			tile.add_child(head1)

			var y2 := cy + gap
			var arr2 := Line2D.new()
			arr2.width = max(2.0, unit * 0.1)
			arr2.default_color = Color.WHITE
			arr2.add_point(Vector2(x_left, y2))
			arr2.add_point(Vector2(x_right, y2))
			tile.add_child(arr2)
			var head2 := Line2D.new()
			head2.width = max(2.0, unit * 0.1)
			head2.default_color = Color.WHITE
			head2.add_point(Vector2(x_right - ah, y2 - ah * 0.65))
			head2.add_point(Vector2(x_right, y2))
			head2.add_point(Vector2(x_right - ah, y2 + ah * 0.65))
			tile.add_child(head2)


func _spawn_tile(row: int, col: int) -> void:
	var x := MARGIN + col * (_tile_w + GAP)
	var y := _grid_top + row * (_tile_h + GAP)
	var data: Dictionary = grid_data[row][col]

	var tile := Panel.new()
	tile.position = Vector2(x, y)
	tile.size = Vector2(_tile_w, _tile_h)

	var color: Color
	if data["is_wildcard"]:
		color = data["base_color"]   # each power-up type has its own colour
	elif data["is_filler"]:
		color = FILLER_COLOR
	else:
		color = TILE_COLORS[randi() % TILE_COLORS.size()]
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left    = CORNER_RADIUS
	style.corner_radius_top_right   = CORNER_RADIUS
	style.corner_radius_bottom_left  = CORNER_RADIUS
	style.corner_radius_bottom_right = CORNER_RADIUS
	style.border_width_bottom = 2
	style.border_color = Color(0, 0, 0, 0.3)
	if data["is_wildcard"] and data.has("match_color"):
		style.set_border_width_all(4)
		style.border_color = data["match_color"]
	tile.add_theme_stylebox_override("panel", style)
	tile.clip_contents = true
	add_child(tile)

	var shine_style := StyleBoxFlat.new()
	shine_style.bg_color = Color(1, 1, 1, 0.2)
	shine_style.corner_radius_top_left    = CORNER_RADIUS
	shine_style.corner_radius_top_right   = CORNER_RADIUS
	shine_style.corner_radius_bottom_left  = 0
	shine_style.corner_radius_bottom_right = 0
	var shine := Panel.new()
	shine.position = Vector2(0, 0)
	shine.size = Vector2(_tile_w, _tile_h / 2)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.add_theme_stylebox_override("panel", shine_style)
	tile.add_child(shine)

	if data["is_wildcard"]:
		_add_powerup_icon(tile, data["powerup_type"])
	else:
		var num_str: String = str(data["num"])
		var den_str: String = str(data["den"])
		var fs_nd: int = int(_tile_h * 0.32)
		var fs_sl: int = int(_tile_h * 0.36)

		var num_lbl := Label.new()
		num_lbl.name = "numerator"
		num_lbl.text = num_str
		num_lbl.position = Vector2(5, -1)
		num_lbl.size = Vector2(_tile_w, _tile_h * 0.5)
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num_lbl.add_theme_font_size_override("font_size", fs_nd)
		num_lbl.add_theme_color_override("font_color", Color("#F0EED0"))
		num_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		num_lbl.add_theme_constant_override("outline_size", 3)
		num_lbl.add_theme_font_override("font", _tile_font)
		tile.add_child(num_lbl)

		var slash_lbl := Label.new()
		slash_lbl.name = "slash"
		slash_lbl.text = "/"
		slash_lbl.position = Vector2(_tile_w / 2.0 - fs_sl / 3.0, _tile_h / 2.0 - fs_sl / 2.0 - 5)
		slash_lbl.size = Vector2(fs_sl, fs_sl * 1.5)
		slash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slash_lbl.add_theme_font_size_override("font_size", fs_sl)
		slash_lbl.add_theme_color_override("font_color", Color("#F0EED0"))
		slash_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		slash_lbl.add_theme_constant_override("outline_size", 3)
		slash_lbl.add_theme_font_override("font", _tile_font)
		tile.add_child(slash_lbl)

		var label_width: float = den_str.length() * fs_nd * 0.6
		var den_lbl := Label.new()
		den_lbl.name = "denominator"
		den_lbl.text = den_str
		den_lbl.position = Vector2(_tile_w - label_width - 5, _tile_h - fs_nd - 9)
		den_lbl.size = Vector2(label_width + fs_nd, fs_nd * 1.5)
		den_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		den_lbl.add_theme_font_size_override("font_size", fs_nd)
		den_lbl.add_theme_color_override("font_color", Color("#F0EED0"))
		den_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		den_lbl.add_theme_constant_override("outline_size", 3)
		den_lbl.add_theme_font_override("font", _tile_font)
		tile.add_child(den_lbl)

	data["node"]       = tile
	data["style"]      = style
	data["base_color"] = color


# --- Game loop: gravity ---

func _apply_gravity() -> void:
	for col in GRID_COLS:
		var tiles: Array = []
		for row in GRID_ROWS:
			if grid_data[row][col] != null:
				tiles.append(grid_data[row][col])
		var gap_rows := GRID_ROWS - tiles.size()
		for row in GRID_ROWS:
			grid_data[row][col] = null if row < gap_rows else tiles[row - gap_rows]


# --- Input ---

func _cell_at(pos: Vector2) -> Vector2i:
	var col := int((pos.x - MARGIN) / (_tile_w + GAP))
	var row := int((pos.y - _grid_top) / (_tile_h + GAP))
	if col < 0 or col >= GRID_COLS or row < 0 or row >= GRID_ROWS:
		return Vector2i(-1, -1)
	var tile_x := MARGIN + col * (_tile_w + GAP)
	var tile_y := _grid_top + row * (_tile_h + GAP)
	if pos.x < tile_x or pos.x > tile_x + _tile_w or pos.y < tile_y or pos.y > tile_y + _tile_h:
		return Vector2i(-1, -1)
	return Vector2i(col, row)


func _is_orthogonal_neighbor(a: Vector2i, b: Vector2i) -> bool:
	return abs(a.x - b.x) + abs(a.y - b.y) == 1


func _set_highlight(col: int, row: int, on: bool) -> void:
	var data: Dictionary = grid_data[row][col]
	var style: StyleBoxFlat = data["style"]
	style.bg_color = data["base_color"].lightened(0.35) if on else data["base_color"]
	if data["is_wildcard"] and data.has("match_color"):
		style.set_border_width_all(4)
		style.border_color = Color.WHITE if on else data["match_color"]
	else:
		if on:
			style.set_border_width_all(3)
			style.border_color = Color.WHITE
		else:
			style.set_border_width_all(0)
			style.border_width_bottom = 2
			style.border_color = Color(0, 0, 0, 0.3)


func _input(event: InputEvent) -> void:
	if _picker_active:
		if event is InputEventScreenTouch and event.pressed:
			for entry in _picker_rects:
				if (entry["rect"] as Rect2).has_point(event.position):
					_picker_chosen = entry["value"]
					_picker_done = true
					return
		return  # block all game input while picker is open

	if _game_over:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if is_animating:
				return
			var cell := _cell_at(event.position)
			var start_data = grid_data[cell.y][cell.x] if cell != Vector2i(-1, -1) else null
			if start_data != null and not start_data["is_filler"]:
				_is_dragging = true
				_drag_start_cell = cell
				# No highlight yet — wait for the player to actually drag
		else:
			if _is_dragging:
				_is_dragging = false
				_drag_start_cell = Vector2i(-1, -1)
				for cell in _selected:
					_set_highlight(cell.x, cell.y, false)
				_process_chain()
				_selected.clear()

	elif event is InputEventScreenDrag and _is_dragging:
		var cell := _cell_at(event.position)
		if cell == Vector2i(-1, -1):
			return

		# First movement: add the touch-down tile to the chain and highlight it
		if _selected.is_empty():
			_selected.append(_drag_start_cell)
			_set_highlight(_drag_start_cell.x, _drag_start_cell.y, true)
			if cell == _drag_start_cell:
				return  # still on the start tile; nothing more to do yet

		if _selected.size() >= 2 and cell == _selected[-2]:
			var tail: Vector2i = _selected.back()
			_set_highlight(tail.x, tail.y, false)
			_selected.resize(_selected.size() - 1)
			return

		if _selected.has(cell) or not _is_orthogonal_neighbor(_selected.back(), cell):
			return

		var candidate = grid_data[cell.y][cell.x]
		if candidate == null:
			return

		if candidate["is_wildcard"]:
			# Power-up can only join the chain if the immediately preceding tile
			# shares its match_color. Exception: it may start the chain (no preceding).
			if candidate.has("match_color") and not _selected.is_empty():
				var prev: Dictionary = grid_data[_selected.back().y][_selected.back().x]
				if (prev["base_color"] as Color) != (candidate["match_color"] as Color):
					return
			_selected.append(cell)
			_set_highlight(cell.x, cell.y, true)
			return

		if candidate["is_filler"]:
			return

		# If the chain's only tile so far is a power-up with no preceding match,
		# this first regular tile must provide the required following colour match.
		if _selected.size() == 1:
			var first_d: Dictionary = grid_data[_selected[0].y][_selected[0].x]
			if first_d["is_wildcard"] and first_d.has("match_color"):
				if (candidate["base_color"] as Color) != (first_d["match_color"] as Color):
					return

		var anchor = _chain_anchor(_selected)
		if anchor != null and not are_equivalent(anchor, candidate):
			return

		_selected.append(cell)
		_set_highlight(cell.x, cell.y, true)


func _show_multiplier(multiplier: float) -> void:
	if fmod(multiplier, 1.0) == 0.0:
		_multiplier_label.text = "×%d!" % int(multiplier)
	else:
		_multiplier_label.text = "×%.1f!" % multiplier
	if multiplier <= 2.0:
		_multiplier_sub_label.text = "NICE"
	elif multiplier <= 3.0:
		_multiplier_sub_label.text = "GREAT WORK"
	elif multiplier <= 4.0:
		_multiplier_sub_label.text = "NUMERATED!"
	else:
		_multiplier_sub_label.text = "TOTAL DENOMINATION!"
	_multiplier_label.modulate.a = 1.0
	_multiplier_sub_label.modulate.a = 1.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_multiplier_label,     "modulate:a", 0.0, 0.8).set_delay(1.2)
	tween.tween_property(_multiplier_sub_label, "modulate:a", 0.0, 0.8).set_delay(1.2)


func _process_chain() -> void:
	# Capture chain — _selected is cleared by the caller once we hit await
	var chain: Array[Vector2i] = []
	for c in _selected:
		chain.append(c)

	if chain.is_empty():
		return

	if chain.size() < 3:
		var plural: String = "s" if chain.size() != 1 else ""
		print("INVALID: too short (%d tile%s)" % [chain.size(), plural])
		return

	var anchor = _chain_anchor(chain)
	if anchor == null:
		print("INVALID: chain is all wildcards")
		return

	# Collect power-ups from the chain before anything is freed.
	# Effect fires only if the tile immediately before or after the power-up in the
	# chain shares its match_color; otherwise it clears for points with no effect.
	var powerups: Array = []
	for i in range(chain.size()):
		var cell: Vector2i = chain[i]
		var d: Dictionary = grid_data[cell.y][cell.x]
		if not d["is_wildcard"] or d["powerup_type"] == "":
			continue
		if not d.has("match_color"):
			continue
		var match_col: Color = d["match_color"]
		var prev_ok := false
		if i > 0:
			var prev: Dictionary = grid_data[chain[i - 1].y][chain[i - 1].x]
			prev_ok = (prev["base_color"] as Color) == match_col
		var next_ok := false
		if i < chain.size() - 1:
			var nxt: Dictionary = grid_data[chain[i + 1].y][chain[i + 1].x]
			next_ok = (nxt["base_color"] as Color) == match_col
		if prev_ok or next_ok:
			powerups.append({"type": d["powerup_type"], "cell": cell})

	var chain_score := (chain.size() - 2) * 10
	var color_counts: Dictionary = {}
	for cell in chain:
		var c: Color = grid_data[cell.y][cell.x]["base_color"]
		color_counts[c] = color_counts.get(c, 0) + 1
	var modal_count: int = 0
	for cnt in color_counts.values():
		if cnt > modal_count:
			modal_count = cnt
	if modal_count >= 2:
		var multiplier := 1.0 + (modal_count - 1) * 0.5
		chain_score = roundi(chain_score * multiplier)
		_show_multiplier(multiplier)
	_score += chain_score
	_score_label.text = str(_score)
	_turn_count += 1
	_update_wave_label()
	print("VALID CLEAR: %d tiles of [%s] +%d (total %d)" % [chain.size(), anchor["family"], chain_score, _score])
	is_animating = true

	# Phase 1: scale cleared tiles to zero
	for cell in chain:
		var node: Panel = grid_data[cell.y][cell.x]["node"]
		node.pivot_offset = Vector2(_tile_w / 2.0, _tile_h / 2.0)
	var clear_tween := create_tween()
	clear_tween.set_parallel(true)
	for cell in chain:
		clear_tween.tween_property(grid_data[cell.y][cell.x]["node"], "scale", Vector2.ZERO, 0.1)
	await clear_tween.finished

	for cell in chain:
		grid_data[cell.y][cell.x]["node"].queue_free()
		grid_data[cell.y][cell.x] = null

	# Bomb chain reaction: detonate sequentially, each blast can trigger more bombs
	var bomb_queue: Array[Vector2i] = []
	var detonated: Dictionary = {}
	for pu in powerups:
		if pu["type"] == "bomb":
			var orig: Vector2i = pu["cell"] as Vector2i
			bomb_queue.append(orig)
			detonated[orig] = true

	var bomb_destroyed_count := 0
	while not bomb_queue.is_empty():
		var origin: Vector2i = bomb_queue.pop_front()
		await _spawn_shockwave(origin)

		var targets: Array[Vector2i] = []
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var cell := Vector2i(origin.x + dx, origin.y + dy)
				if cell.x < 0 or cell.x >= GRID_COLS or cell.y < 0 or cell.y >= GRID_ROWS:
					continue
				if grid_data[cell.y][cell.x] != null:
					targets.append(cell)

		if not targets.is_empty():
			var bomb_tween := create_tween()
			bomb_tween.set_parallel(true)
			for cell in targets:
				var node: Panel = grid_data[cell.y][cell.x]["node"]
				node.pivot_offset = Vector2(_tile_w / 2.0, _tile_h / 2.0)
				bomb_tween.tween_property(node, "scale", Vector2.ZERO, 0.1)
			await bomb_tween.finished

			# Detect chain-reaction bombs before freeing tiles
			for cell in targets:
				if grid_data[cell.y][cell.x] == null:
					continue
				var d = grid_data[cell.y][cell.x]
				if d["is_wildcard"] and d["powerup_type"] == "bomb" and not detonated.has(cell):
					bomb_queue.append(cell)
					detonated[cell] = true
			for cell in targets:
				if grid_data[cell.y][cell.x] == null:
					continue
				grid_data[cell.y][cell.x]["node"].queue_free()
				grid_data[cell.y][cell.x] = null
				bomb_destroyed_count += 1

	if bomb_destroyed_count > 0:
		_score += bomb_destroyed_count * 10
		_score_label.text = str(_score)

	# Colour blast: animated roulette overlay then ripple recolor
	for pu in powerups:
		if pu["type"] == "colour_blast":
			var origin: Vector2i = pu["cell"] as Vector2i
			var new_color: Color = TILE_COLORS[randi() % TILE_COLORS.size()]
			await _animate_colour_blast(origin, new_color)

	_apply_gravity()

	# Phase 2: surviving tiles settle into their gravity positions
	var motion_tween := create_tween()
	motion_tween.set_parallel(true)
	var has_motion := false
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var data = grid_data[row][col]
			if data == null:
				continue
			var node: Panel = data["node"]
			var target := Vector2(MARGIN + col * (_tile_w + GAP), _grid_top + row * (_tile_h + GAP))
			if node.position != target:
				motion_tween.tween_property(node, "position", target, 0.25) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				has_motion = true
	if has_motion:
		await motion_tween.finished

	# Stall: delay next wave; clock animation then flash label green
	var stall_count := 0
	for pu in powerups:
		if pu["type"] == "stall":
			stall_count += 1
	if stall_count > 0:
		_next_wave_turn += stall_count
		_update_wave_label()
		for _s in stall_count:
			await _animate_stall()
		var flash := create_tween()
		flash.tween_property(_wave_label, "modulate", Color(0.4, 1.0, 0.4), 0.12)
		flash.tween_property(_wave_label, "modulate", Color.WHITE, 0.35)

	# Family swap: show picker UI for each swap cleared
	for pu in powerups:
		if pu["type"] == "family_swap":
			await _apply_family_swap()

	var wave_ok := await _run_wave_if_due()
	if not wave_ok:
		return
	is_animating = false


func _trigger_game_over() -> void:
	_game_over = true
	_game_over_score.text = "Score: %d" % _score
	_save_scores()
	_game_over_overlay.visible = true


func _save_scores() -> void:
	var data := {"high_score": 0, "last_score": _score}
	if FileAccess.file_exists("user://save.json"):
		var f := FileAccess.open("user://save.json", FileAccess.READ)
		var existing = JSON.parse_string(f.get_as_text())
		f.close()
		if existing is Dictionary and existing.has("high_score"):
			data["high_score"] = int(existing["high_score"])
	if _score > data["high_score"]:
		data["high_score"] = _score
	var fw := FileAccess.open("user://save.json", FileAccess.WRITE)
	fw.store_string(JSON.stringify(data))
	fw.close()


# --- Wave helper (shared by chain clears and shuffle) ---

func _overflow_game_over_sequence(empty: Array, count: int) -> void:
	var vp := get_viewport().get_visible_rect().size

	# Fill whatever empty cells remain as a normal wave
	if not empty.is_empty():
		empty.shuffle()
		for i in empty.size():
			var cell: Vector2i = empty[i]
			grid_data[cell.y][cell.x] = _tick_spawn_counter(_random_tile_wave())
		_apply_gravity()
		var fill_tween := create_tween()
		fill_tween.set_parallel(true)
		for row in GRID_ROWS:
			for col in GRID_COLS:
				var data = grid_data[row][col]
				if data == null or data["node"] != null:
					continue
				_spawn_tile(row, col)
				var node: Panel = data["node"]
				var target := node.position
				node.position = Vector2(target.x, _grid_top - _tile_h)
				fill_tween.tween_property(node, "position", target, 0.3) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await fill_tween.finished

	# Rain the excess tiles from random positions above the grid
	var overflow_count := count - empty.size()
	var overflow_nodes: Array = []
	var drop_tween := create_tween()
	drop_tween.set_parallel(true)
	for _i in overflow_count:
		var start_x  := randf_range(MARGIN, vp.x - MARGIN - _tile_w)
		var start_y  := randf_range(-_tile_h * 2.5, -_tile_h * 0.5)
		var end_x    := start_x + randf_range(-20.0, 20.0)
		var fall_dur := randf_range(0.45, 0.75)
		var delay    := randf_range(0.0, 0.25)

		var tile := Panel.new()
		tile.position = Vector2(start_x, start_y)
		tile.size = Vector2(_tile_w, _tile_h)
		tile.pivot_offset = Vector2(_tile_w / 2.0, _tile_h / 2.0)
		tile.rotation = randf_range(-0.2, 0.2)
		tile.z_index = 5
		var sty := StyleBoxFlat.new()
		sty.bg_color = TILE_COLORS[randi() % TILE_COLORS.size()]
		sty.corner_radius_top_left    = CORNER_RADIUS
		sty.corner_radius_top_right   = CORNER_RADIUS
		sty.corner_radius_bottom_left  = CORNER_RADIUS
		sty.corner_radius_bottom_right = CORNER_RADIUS
		tile.add_theme_stylebox_override("panel", sty)
		var fkey := _pick_weighted_family()
		var form: Array = FAMILIES[fkey][randi() % FAMILIES[fkey].size()]
		var lbl := Label.new()
		lbl.text = "%d/%d" % [form[0], form[1]]
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
		var fs: int
		match lbl.text.length():
			1, 2, 3: fs = int(_tile_h * 0.34)
			4:       fs = int(_tile_h * 0.27)
			_:       fs = int(_tile_h * 0.21)
		lbl.add_theme_font_size_override("font_size", fs)
		lbl.add_theme_color_override("font_color", Color("#F0EED0"))
		tile.add_child(lbl)
		add_child(tile)
		overflow_nodes.append(tile)

		drop_tween.tween_property(tile, "position", Vector2(end_x, _grid_top), fall_dur) \
			.set_delay(delay) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop_tween.tween_property(tile, "rotation", randf_range(-0.08, 0.08), fall_dur) \
			.set_delay(delay)
	await drop_tween.finished

	# Compress existing grid tiles down ~10px then bounce back
	var grid_nodes: Array = []
	var orig_ys: Array = []
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var d = grid_data[row][col]
			if d != null and d["node"] != null:
				grid_nodes.append(d["node"])
				orig_ys.append(d["node"].position.y)
	var compress := create_tween()
	compress.set_parallel(true)
	for node in grid_nodes:
		compress.tween_property(node, "position:y", node.position.y + 10.0, 0.08)
	await compress.finished
	var decompress := create_tween()
	decompress.set_parallel(true)
	for i in grid_nodes.size():
		decompress.tween_property(grid_nodes[i], "position:y", orig_ys[i], 0.14) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await decompress.finished

	# Overflow tiles fall off the bottom at individual speeds with a fade
	var fall_tween := create_tween()
	fall_tween.set_parallel(true)
	for tile in overflow_nodes:
		var fall_dur := randf_range(0.5, 0.85)
		fall_tween.tween_property(tile, "position:y", vp.y + _tile_h, fall_dur) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall_tween.tween_property(tile, "modulate:a", 0.0, fall_dur)
	await fall_tween.finished

	for tile in overflow_nodes:
		tile.queue_free()

	_trigger_game_over()


func _run_wave_if_due() -> bool:
	if _turn_count < _next_wave_turn:
		return true
	var empty := _empty_cells()
	var count := randi_range(WAVE_MIN, WAVE_MAX)
	if empty.size() < count:
		await _overflow_game_over_sequence(empty, count)
		return false
	empty.shuffle()

	# Place tile data first, then compact so no mid-column gaps form
	for i in count:
		var cell: Vector2i = empty[i]
		grid_data[cell.y][cell.x] = _tick_spawn_counter(_random_tile_wave())
	_apply_gravity()

	# Spawn and animate only newly placed tiles (node == null)
	var wave_tween := create_tween()
	wave_tween.set_parallel(true)
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var data = grid_data[row][col]
			if data == null or data["node"] != null:
				continue
			_spawn_tile(row, col)
			var node: Panel = data["node"]
			var target := node.position
			node.position = Vector2(target.x, _grid_top - _tile_h)
			wave_tween.tween_property(node, "position", target, 0.3) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await wave_tween.finished
	_next_wave_turn = _turn_count + TURNS_PER_WAVE
	_wave_label.text = "Next wave: %d" % TURNS_PER_WAVE
	return true


# --- UI helpers ---

func _update_wave_label() -> void:
	var turns_left := _next_wave_turn - _turn_count
	if turns_left <= 0:
		_wave_label.text = "Wave!"
	else:
		_wave_label.text = "Next wave: %d" % turns_left


func _update_shuffle_button() -> void:
	_shuffle_button.text = "Shuffle\n%d left" % _shuffles_remaining
	_shuffle_button.disabled = _shuffles_remaining == 0


# --- Shuffle ---

func _on_shuffle_pressed() -> void:
	if is_animating or _game_over or _shuffles_remaining == 0:
		return
	is_animating = true
	_shuffles_remaining -= 1
	_turn_count += 1
	_update_wave_label()
	_update_shuffle_button()

	# Shrink all tiles out
	var shrink := create_tween()
	shrink.set_parallel(true)
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var d = grid_data[row][col]
			if d != null and d["node"] != null:
				d["node"].pivot_offset = Vector2(_tile_w / 2.0, _tile_h / 2.0)
				shrink.tween_property(d["node"], "scale", Vector2.ZERO, 0.12)
	await shrink.finished

	# Free all nodes, shuffle data in-place, respawn
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var d = grid_data[row][col]
			if d != null and d["node"] != null:
				d["node"].queue_free()
				d["node"] = null
				d["style"] = null
	_shuffle_grid_data()
	for row in GRID_ROWS:
		for col in GRID_COLS:
			if grid_data[row][col] != null:
				_spawn_tile(row, col)

	# Grow tiles back in
	var grow := create_tween()
	grow.set_parallel(true)
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var d = grid_data[row][col]
			if d != null and d["node"] != null:
				d["node"].pivot_offset = Vector2(_tile_w / 2.0, _tile_h / 2.0)
				d["node"].scale = Vector2.ZERO
				grow.tween_property(d["node"], "scale", Vector2.ONE, 0.12)
	await grow.finished

	var wave_ok := await _run_wave_if_due()
	if not wave_ok:
		return
	is_animating = false


func _shuffle_grid_data() -> void:
	var cells: Array[Vector2i] = []
	var datas: Array = []
	for row in GRID_ROWS:
		for col in GRID_COLS:
			if grid_data[row][col] != null:
				cells.append(Vector2i(col, row))
				datas.append(grid_data[row][col])
	var found := false
	for _attempt in range(20):
		datas.shuffle()
		for i in cells.size():
			grid_data[cells[i].y][cells[i].x] = datas[i]
		if _has_valid_chain():
			found = true
			break
	if not found:
		_force_chain_in_grid()


func _has_valid_chain() -> bool:
	var checked: Dictionary = {}
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var d = grid_data[row][col]
			if d == null or d["is_filler"] or d["is_wildcard"]:
				continue
			var start := Vector2i(col, row)
			if checked.has(start):
				continue
			var component: Array[Vector2i] = [start]
			var queue: Array[Vector2i] = [start]
			checked[start] = true
			while not queue.is_empty():
				var cur: Vector2i = queue.pop_front()
				for dir in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
					var nb: Vector2i = cur + dir
					if nb.x < 0 or nb.x >= GRID_COLS or nb.y < 0 or nb.y >= GRID_ROWS:
						continue
					if checked.has(nb):
						continue
					var nd = grid_data[nb.y][nb.x]
					if nd == null or nd["is_filler"] or nd["is_wildcard"]:
						continue
					if are_equivalent(d, nd):
						checked[nb] = true
						component.append(nb)
						queue.append(nb)
			if component.size() >= 3:
				return true
	return false


func _force_chain_in_grid() -> void:
	var family_cells: Dictionary = {}
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var d = grid_data[row][col]
			if d == null or d["is_filler"] or d["is_wildcard"]:
				continue
			var fkey: String = d["family"]
			if not family_cells.has(fkey):
				family_cells[fkey] = []
			(family_cells[fkey] as Array).append(Vector2i(col, row))
	var best_fkey := ""
	var best_count := 0
	for fkey in family_cells:
		if (family_cells[fkey] as Array).size() > best_count:
			best_count = (family_cells[fkey] as Array).size()
			best_fkey = fkey
	if best_count < 3 or best_fkey.is_empty():
		return
	for row in GRID_ROWS:
		for col in range(GRID_COLS - 2):
			if grid_data[row][col] == null or grid_data[row][col+1] == null or grid_data[row][col+2] == null:
				continue
			var targets: Array[Vector2i] = [Vector2i(col, row), Vector2i(col+1, row), Vector2i(col+2, row)]
			var sources: Array = (family_cells[best_fkey] as Array).slice(0, 3)
			for i in 3:
				var src: Vector2i = sources[i]
				var dst: Vector2i = targets[i]
				if src == dst:
					continue
				var tmp = grid_data[dst.y][dst.x]
				grid_data[dst.y][dst.x] = grid_data[src.y][src.x]
				grid_data[src.y][src.x] = tmp
				for j in range(i + 1, 3):
					if (sources[j] as Vector2i) == dst:
						sources[j] = src
			return


# --- Power-up effects ---

func _apply_family_swap() -> void:
	var on_grid := _families_on_grid()
	if on_grid.is_empty():
		return
	var from_fam: String = await _pick_option("Convert FROM:", on_grid)

	# Collect target tiles now so flash and glow have a stable list
	var target_tiles: Array = []
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var d = grid_data[row][col]
			if d == null or d["family"] != from_fam:
				continue
			target_tiles.append(d)

	# Flash (0.3s): all targets → white → back to original colour
	if not target_tiles.is_empty():
		var f1 := create_tween()
		f1.set_parallel(true)
		for d in target_tiles:
			var st: StyleBoxFlat = d["style"]
			var orig: Color = d["base_color"]
			f1.tween_method(func(c: Color): st.bg_color = c, orig, Color.WHITE, 0.15) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await f1.finished

		var f2 := create_tween()
		f2.set_parallel(true)
		for d in target_tiles:
			var st: StyleBoxFlat = d["style"]
			var orig: Color = d["base_color"]
			f2.tween_method(func(c: Color): st.bg_color = c, Color.WHITE, orig, 0.15) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await f2.finished

	# Player picks the target family
	var to_options: Array = []
	for f in _active_families:
		if f != from_fam:
			to_options.append(f)
	if to_options.is_empty():
		return
	var to_fam: String = await _pick_option("Convert TO:", to_options)
	var to_forms: Array = FAMILIES[to_fam]

	# Change (instant): apply data and label updates to all targets at once
	for d in target_tiles:
		var new_form: Array = to_forms[randi() % to_forms.size()]
		d["family"]  = to_fam
		d["display"] = "%d/%d" % [new_form[0], new_form[1]]
		d["num"]     = new_form[0]
		d["den"]     = new_form[1]
		if d["node"] != null:
			(d["node"].get_node("numerator") as Label).text = str(d["num"])
			(d["node"].get_node("denominator") as Label).text = str(d["den"])

	# Glow (0.8s): bright white border → tint of base_color → fade out
	if not target_tiles.is_empty():
		for d in target_tiles:
			var st: StyleBoxFlat = d["style"]
			st.set_border_width_all(5)
			st.border_color = Color.WHITE

		var g1 := create_tween()
		g1.set_parallel(true)
		for d in target_tiles:
			var st: StyleBoxFlat = d["style"]
			var bright: Color = (d["base_color"] as Color).lightened(0.4)
			g1.tween_method(func(c: Color): st.border_color = c, Color.WHITE, bright, 0.35) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await g1.finished

		var g2 := create_tween()
		g2.set_parallel(true)
		for d in target_tiles:
			var st: StyleBoxFlat = d["style"]
			var bright: Color = (d["base_color"] as Color).lightened(0.4)
			var fade := Color(bright.r, bright.g, bright.b, 0.0)
			g2.tween_method(func(c: Color): st.border_color = c, bright, fade, 0.45) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await g2.finished

		for d in target_tiles:
			(d["style"] as StyleBoxFlat).set_border_width_all(0)


func _pick_option(title: String, options: Array) -> String:
	var vp := get_viewport().get_visible_rect().size
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.72)
	overlay.position = Vector2.ZERO
	overlay.size = vp
	overlay.z_index = 20
	add_child(overlay)

	var panel_w := vp.x * 0.7
	var panel_h := 62.0 + options.size() * 50.0
	var panel_x := (vp.x - panel_w) / 2.0
	var panel_y := (vp.y - panel_h) / 2.0
	var panel := Panel.new()
	panel.position = Vector2(panel_x, panel_y)
	panel.size = Vector2(panel_w, panel_h)
	overlay.add_child(panel)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.position = Vector2(0.0, 8.0)
	title_lbl.size = Vector2(panel_w, 44.0)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 20)
	panel.add_child(title_lbl)

	# Build visual rows and register their screen rects for touch detection
	_picker_rects.clear()
	var btn_y := 56.0
	for opt in options:
		var btn_panel := Panel.new()
		btn_panel.position = Vector2(panel_w * 0.1, btn_y)
		btn_panel.size = Vector2(panel_w * 0.8, 44.0)
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color("#3a3a50")
		btn_style.corner_radius_top_left    = 6
		btn_style.corner_radius_top_right   = 6
		btn_style.corner_radius_bottom_left  = 6
		btn_style.corner_radius_bottom_right = 6
		btn_panel.add_theme_stylebox_override("panel", btn_style)
		panel.add_child(btn_panel)

		var lbl := Label.new()
		lbl.text = opt
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		btn_panel.add_child(lbl)

		# Screen-space rect for touch hit-testing in _input()
		_picker_rects.append({
			"rect":  Rect2(panel_x + panel_w * 0.1, panel_y + btn_y, panel_w * 0.8, 44.0),
			"value": opt,
		})
		btn_y += 50.0

	_picker_active = true
	_picker_done   = false
	_picker_chosen = ""

	while not _picker_done:
		await get_tree().process_frame

	_picker_active = false
	_picker_rects.clear()
	overlay.queue_free()
	return _picker_chosen


func _animate_stall() -> void:
	var vp := get_viewport().get_visible_rect().size

	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)

	# Background panel
	var panel_size := 200.0
	var clock_panel := Panel.new()
	clock_panel.position = Vector2((vp.x - panel_size) / 2.0, (vp.y - panel_size) / 2.0)
	clock_panel.size = Vector2(panel_size, panel_size)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.05, 0.18, 0.92)
	panel_style.corner_radius_top_left    = 20
	panel_style.corner_radius_top_right   = 20
	panel_style.corner_radius_bottom_left  = 20
	panel_style.corner_radius_bottom_right = 20
	clock_panel.add_theme_stylebox_override("panel", panel_style)
	canvas.add_child(clock_panel)

	# Clock face — all children positioned in screen space
	var cx := vp.x / 2.0
	var cy := vp.y / 2.0
	var clock_radius := 72.0

	# Outer circle outline (Line2D)
	var face := Line2D.new()
	face.width = 2.5
	face.default_color = Color.WHITE
	face.closed = true
	face.position = Vector2(cx, cy)
	for s in 36:
		var angle := TAU * s / 36.0
		face.add_point(Vector2(cos(angle), sin(angle)) * clock_radius)
	canvas.add_child(face)

	# Centre dot
	var dot_r := 5.0
	var dot := Panel.new()
	dot.position = Vector2(cx - dot_r, cy - dot_r)
	dot.size = Vector2(dot_r * 2.0, dot_r * 2.0)
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = Color.WHITE
	dot_style.corner_radius_top_left    = int(dot_r)
	dot_style.corner_radius_top_right   = int(dot_r)
	dot_style.corner_radius_bottom_left  = int(dot_r)
	dot_style.corner_radius_bottom_right = int(dot_r)
	dot.add_theme_stylebox_override("panel", dot_style)
	canvas.add_child(dot)

	# Clock hand — points up (12 o'clock) at rotation 0; winds counter-clockwise to -TAU
	var hand := Line2D.new()
	hand.width = 3.5
	hand.default_color = Color.WHITE
	hand.position = Vector2(cx, cy)
	hand.add_point(Vector2.ZERO)
	hand.add_point(Vector2(0.0, -clock_radius * 0.68))
	canvas.add_child(hand)

	var tween := create_tween()
	tween.tween_property(hand, "rotation", -TAU, 2.0) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished

	canvas.queue_free()


func _spawn_shockwave(origin: Vector2i) -> void:
	var cx := MARGIN + origin.x * (_tile_w + GAP) + _tile_w / 2.0
	var cy := _grid_top + origin.y * (_tile_h + GAP) + _tile_h / 2.0

	var ring := Line2D.new()
	ring.width = 3.0
	ring.default_color = Color.WHITE
	ring.closed = true
	ring.z_index = 20
	ring.position = Vector2(cx, cy)

	var radius := (_tile_w + _tile_h) / 4.0
	for s in 24:
		var angle := TAU * s / 24.0
		ring.add_point(Vector2(cos(angle), sin(angle)) * radius)
	add_child(ring)

	var end_scale := 2.0 * _tile_w / radius
	var shock_tween := create_tween()
	shock_tween.set_parallel(true)
	shock_tween.tween_property(ring, "scale", Vector2(end_scale, end_scale), 0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	shock_tween.tween_property(ring, "modulate:a", 0.0, 0.35)
	await shock_tween.finished
	ring.queue_free()


func _animate_colour_blast(origin: Vector2i, new_color: Color) -> void:
	var vp := get_viewport().get_visible_rect().size
	var target_idx := TILE_COLORS.find(new_color)
	if target_idx < 0:
		target_idx = 0

	# --- Roulette overlay ---
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.78)
	overlay.position = Vector2.ZERO
	overlay.size = vp
	overlay.z_index = 15
	add_child(overlay)

	var title := Label.new()
	title.text = "COLOUR BLAST!"
	title.position = Vector2(0, vp.y * 0.32)
	title.size = Vector2(vp.x, 60)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color.WHITE)
	overlay.add_child(title)

	var swatch_size := 54.0
	var swatch_gap := 10.0
	var total_w := TILE_COLORS.size() * swatch_size + (TILE_COLORS.size() - 1) * swatch_gap
	var sw_x := (vp.x - total_w) / 2.0
	var sw_y := vp.y * 0.45

	var swatches: Array = []
	for i in TILE_COLORS.size():
		var sw := Panel.new()
		sw.position = Vector2(sw_x + i * (swatch_size + swatch_gap), sw_y)
		sw.size = Vector2(swatch_size, swatch_size)
		sw.pivot_offset = Vector2(swatch_size / 2.0, swatch_size / 2.0)
		var st := StyleBoxFlat.new()
		st.bg_color = TILE_COLORS[i]
		st.corner_radius_top_left    = 10
		st.corner_radius_top_right   = 10
		st.corner_radius_bottom_left  = 10
		st.corner_radius_bottom_right = 10
		sw.add_theme_stylebox_override("panel", st)
		overlay.add_child(sw)
		swatches.append({"panel": sw, "style": st})

	# Build spin sequence: 2 full rapid cycles (always ends at idx 0),
	# then step towards target_idx so it clearly decelerates onto the result.
	var sequence: Array = []
	var cur_idx := 0
	for _i in (TILE_COLORS.size() * 2):
		sequence.append(cur_idx)
		cur_idx = (cur_idx + 1) % TILE_COLORS.size()
	while cur_idx != target_idx:
		sequence.append(cur_idx)
		cur_idx = (cur_idx + 1) % TILE_COLORS.size()
	sequence.append(target_idx)

	var n := sequence.size()
	var active_swatch := -1
	for i in n:
		var next_idx: int = sequence[i]
		if active_swatch >= 0:
			(swatches[active_swatch]["style"] as StyleBoxFlat).set_border_width_all(0)
			(swatches[active_swatch]["panel"] as Panel).scale = Vector2.ONE
		(swatches[next_idx]["style"] as StyleBoxFlat).set_border_width_all(4)
		(swatches[next_idx]["style"] as StyleBoxFlat).border_color = Color.WHITE
		(swatches[next_idx]["panel"] as Panel).scale = Vector2(1.2, 1.2)
		active_swatch = next_idx
		var t := float(i) / float(max(n - 1, 1))
		await get_tree().create_timer(lerp(0.05, 0.25, t * t)).timeout

	await get_tree().create_timer(0.2).timeout
	overlay.queue_free()

	# --- Ripple recolor outward from origin, one ring at a time ---
	var rings: Array = [[], [], []]
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var dist: int = abs(dx) + abs(dy)
			if dist > 2:
				continue
			var cell := Vector2i(origin.x + dx, origin.y + dy)
			if cell.x < 0 or cell.x >= GRID_COLS or cell.y < 0 or cell.y >= GRID_ROWS:
				continue
			var d = grid_data[cell.y][cell.x]
			if d == null or d["is_filler"] or d["is_wildcard"]:
				continue
			rings[dist].append(cell)

	for ring_idx in 3:
		if not rings[ring_idx].is_empty():
			var ring_tween := create_tween()
			ring_tween.set_parallel(true)
			for cell in rings[ring_idx]:
				var d = grid_data[cell.y][cell.x]
				if d == null:
					continue
				d["base_color"] = new_color
				var st: StyleBoxFlat = d["style"]
				if st == null:
					continue
				var flash_color := new_color.lightened(0.55)
				st.bg_color = flash_color
				ring_tween.tween_method(func(c: Color): st.bg_color = c, flash_color, new_color, 0.22)
		if ring_idx < 2:
			await get_tree().create_timer(0.15).timeout

	# Wait for the outer ring's flash to settle before gravity runs
	await get_tree().create_timer(0.22).timeout


func _families_on_grid() -> Array:
	var seen: Dictionary = {}
	for row in GRID_ROWS:
		for col in GRID_COLS:
			var d = grid_data[row][col]
			if d != null and not d["is_filler"] and not d["is_wildcard"] and d["family"] != "":
				seen[d["family"]] = true
	return seen.keys()


# --- In-game pause menu ---

func _on_menu_pressed() -> void:
	if _game_over or is_animating or _picker_active:
		return
	get_tree().paused = true
	_show_pause_menu()


func _show_pause_menu() -> void:
	var vp := get_viewport().get_visible_rect().size
	_pause_overlay = ColorRect.new()
	_pause_overlay.color = Color(0, 0, 0, 0.75)
	_pause_overlay.position = Vector2.ZERO
	_pause_overlay.size = vp
	_pause_overlay.z_index = 15
	_pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_overlay)

	var btn_w := vp.x * 0.62
	var btn_h := 54.0
	var btn_x := (vp.x - btn_w) / 2.0
	var start_y := vp.y * 0.38

	var entries: Array = [
		["Restart",  _on_pause_restart],
		["Give Up",  _on_pause_give_up],
		["Exit",     _on_pause_exit],
	]
	for i in entries.size():
		var label_text: String = entries[i][0]
		var cb: Callable = entries[i][1]
		var btn := Button.new()
		btn.position = Vector2(btn_x, start_y + i * 68.0)
		btn.size = Vector2(btn_w, btn_h)
		btn.text = label_text
		btn.add_theme_font_size_override("font_size", 20)
		btn.add_theme_color_override("font_color", Color.WHITE)
		var sty := StyleBoxFlat.new()
		sty.bg_color = Color("#3a3a50")
		sty.corner_radius_top_left    = 10
		sty.corner_radius_top_right   = 10
		sty.corner_radius_bottom_left  = 10
		sty.corner_radius_bottom_right = 10
		btn.add_theme_stylebox_override("normal",  sty)
		btn.add_theme_stylebox_override("hover",   sty)
		btn.add_theme_stylebox_override("pressed", sty)
		btn.pressed.connect(cb)
		_pause_overlay.add_child(btn)


func _dismiss_pause_menu() -> void:
	if _pause_overlay != null:
		_pause_overlay.queue_free()
		_pause_overlay = null
	get_tree().paused = false


func _on_pause_restart() -> void:
	_dismiss_pause_menu()
	get_tree().reload_current_scene()


func _on_pause_give_up() -> void:
	_dismiss_pause_menu()
	_trigger_game_over()


func _on_pause_exit() -> void:
	get_tree().paused = false
	get_tree().quit()
