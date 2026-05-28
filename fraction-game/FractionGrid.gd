extends Node2D

const GRID_COLS := 7
const GRID_ROWS := 12
const MARGIN := 20.0
const GAP := 6.0
const CORNER_RADIUS := 10

const FAMILIES: Dictionary = {
	"1/2": [[1,2],[2,4],[3,6],[4,8],[5,10],[6,12],[7,14],[8,16],[9,18],[10,20]],
	"1/3": [[1,3],[2,6],[3,9],[4,12],[5,15],[6,18],[7,21]],
	"1/4": [[1,4],[2,8],[3,12],[4,16],[5,20]],
	"1/5": [[1,5],[2,10],[3,15],[4,20]],
}

const TRAPS: Array = [
	[2,3],[3,4],[2,5],[3,5],[4,5],[1,6],[5,6],[3,7],[5,8],[7,8],[4,9],[5,9]
]

const TILE_COLORS: Array[Color] = [
	Color("#e05a5a"),
	Color("#5a9de0"),
	Color("#5abe6e"),
	Color("#e0b84a"),
	Color("#a05ae0"),
]

const SEED_LENGTH      := 3
const EXTRA_PER_FAMILY := 4
const WILDCARD_COUNT   := 4
const TRAP_COUNT       := 8
const WILDCARD_COLOR   := Color("#c8a020")

# grid_data[row][col] = { family, display, num, den, is_filler, node, style, base_color }
# null during mid-clear before refill — should be full at all other times.
var grid_data: Array = []
var _active_families: Array = []
var _tile_w: float
var _tile_h: float
var _is_dragging := false
var _selected: Array[Vector2i] = []
var is_animating := false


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
	var vp_size := get_viewport().get_visible_rect().size
	_tile_w = (vp_size.x - MARGIN * 2.0 - GAP * (GRID_COLS - 1)) / GRID_COLS
	_tile_h = (vp_size.y - MARGIN * 2.0 - GAP * (GRID_ROWS - 1)) / GRID_ROWS

	_seed_grid()

	for row in GRID_ROWS:
		for col in GRID_COLS:
			_spawn_tile(row, col)


# --- Grid seeding ---

func _seed_grid() -> void:
	grid_data.clear()
	for _r in GRID_ROWS:
		var row_arr: Array = []
		for _c in GRID_COLS:
			row_arr.append(null)
		grid_data.append(row_arr)

	_active_families = FAMILIES.keys()

	for fkey in _active_families:
		_plant_seed_chain(fkey)
		for _i in EXTRA_PER_FAMILY:
			_scatter_tile(fkey)

	for _i in WILDCARD_COUNT:
		var empty := _empty_cells()
		if empty.is_empty():
			break
		var cell: Vector2i = empty[randi() % empty.size()]
		grid_data[cell.y][cell.x] = _make_wildcard()

	var trap_slots := _empty_cells()
	trap_slots.shuffle()
	for i in min(TRAP_COUNT, trap_slots.size()):
		var cell: Vector2i = trap_slots[i]
		var f: Array = TRAPS[randi() % TRAPS.size()]
		grid_data[cell.y][cell.x] = _make_filler(f[0], f[1])

	for row in GRID_ROWS:
		for col in GRID_COLS:
			if grid_data[row][col] == null:
				var fkey: String = _active_families[randi() % _active_families.size()]
				var forms: Array = FAMILIES[fkey]
				grid_data[row][col] = _make_tile(fkey, forms[randi() % forms.size()])


func _plant_seed_chain(fkey: String) -> bool:
	var forms: Array = FAMILIES[fkey].duplicate()
	forms.shuffle()

	for _attempt in range(100):
		var empty := _empty_cells()
		if empty.size() < SEED_LENGTH:
			return false

		var c1: Vector2i = empty[randi() % empty.size()]
		var n1 := _empty_neighbors(c1)
		if n1.is_empty():
			continue

		var c2: Vector2i = n1[randi() % n1.size()]
		var n2: Array[Vector2i] = []
		for nb in _empty_neighbors(c2):
			if nb != c1:
				n2.append(nb)
		if n2.is_empty():
			continue

		var c3: Vector2i = n2[randi() % n2.size()]
		grid_data[c1.y][c1.x] = _make_tile(fkey, forms[0 % forms.size()])
		grid_data[c2.y][c2.x] = _make_tile(fkey, forms[1 % forms.size()])
		grid_data[c3.y][c3.x] = _make_tile(fkey, forms[2 % forms.size()])
		return true

	return false


func _scatter_tile(fkey: String) -> void:
	var empty := _empty_cells()
	if empty.is_empty():
		return
	var cell: Vector2i = empty[randi() % empty.size()]
	var forms: Array = FAMILIES[fkey]
	grid_data[cell.y][cell.x] = _make_tile(fkey, forms[randi() % forms.size()])


func _empty_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for row in GRID_ROWS:
		for col in GRID_COLS:
			if grid_data[row][col] == null:
				result.append(Vector2i(col, row))
	return result


func _empty_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
		var nb: Vector2i = cell + d
		if nb.x >= 0 and nb.x < GRID_COLS and nb.y >= 0 and nb.y < GRID_ROWS:
			if grid_data[nb.y][nb.x] == null:
				result.append(nb)
	return result


# --- Tile data constructors ---

func _make_tile(fkey: String, form: Array) -> Dictionary:
	return {
		"family":      fkey,
		"display":     "%d/%d" % [form[0], form[1]],
		"num":         form[0],
		"den":         form[1],
		"is_filler":   false,
		"is_wildcard": false,
		"node":        null,
		"style":       null,
		"base_color":  Color.WHITE,
	}


func _make_filler(num: int, den: int) -> Dictionary:
	return {
		"family":      "",
		"display":     "%d/%d" % [num, den],
		"num":         num,
		"den":         den,
		"is_filler":   true,
		"is_wildcard": false,
		"node":        null,
		"style":       null,
		"base_color":  Color.WHITE,
	}


func _make_wildcard() -> Dictionary:
	return {
		"family":      "",
		"display":     "★",
		"num":         0,
		"den":         0,
		"is_filler":   false,
		"is_wildcard": true,
		"node":        null,
		"style":       null,
		"base_color":  WILDCARD_COLOR,
	}


# --- Tile node management ---

func _spawn_tile(row: int, col: int) -> void:
	var x := MARGIN + col * (_tile_w + GAP)
	var y := MARGIN + row * (_tile_h + GAP)
	var data: Dictionary = grid_data[row][col]

	var tile := Panel.new()
	tile.position = Vector2(x, y)
	tile.size = Vector2(_tile_w, _tile_h)

	var color := WILDCARD_COLOR if data["is_wildcard"] else TILE_COLORS[randi() % TILE_COLORS.size()]
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left    = CORNER_RADIUS
	style.corner_radius_top_right   = CORNER_RADIUS
	style.corner_radius_bottom_left  = CORNER_RADIUS
	style.corner_radius_bottom_right = CORNER_RADIUS
	tile.add_theme_stylebox_override("panel", style)
	add_child(tile)

	var label := Label.new()
	label.text = data["display"]
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	var font_size: int
	match data["display"].length():
		1, 2, 3: font_size = int(_tile_h * 0.34)
		4:       font_size = int(_tile_h * 0.27)
		_:       font_size = int(_tile_h * 0.21)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	tile.add_child(label)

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
	var row := int((pos.y - MARGIN) / (_tile_h + GAP))
	if col < 0 or col >= GRID_COLS or row < 0 or row >= GRID_ROWS:
		return Vector2i(-1, -1)
	var tile_x := MARGIN + col * (_tile_w + GAP)
	var tile_y := MARGIN + row * (_tile_h + GAP)
	if pos.x < tile_x or pos.x > tile_x + _tile_w or pos.y < tile_y or pos.y > tile_y + _tile_h:
		return Vector2i(-1, -1)
	return Vector2i(col, row)


func _is_orthogonal_neighbor(a: Vector2i, b: Vector2i) -> bool:
	return abs(a.x - b.x) + abs(a.y - b.y) == 1


func _set_highlight(col: int, row: int, on: bool) -> void:
	var data: Dictionary = grid_data[row][col]
	var style: StyleBoxFlat = data["style"]
	style.bg_color = data["base_color"].lightened(0.35) if on else data["base_color"]
	style.set_border_width_all(3 if on else 0)
	style.border_color = Color.WHITE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if is_animating:
				return
			var cell := _cell_at(event.position)
			if cell != Vector2i(-1, -1):
				_is_dragging = true
				_selected = [cell]
				_set_highlight(cell.x, cell.y, true)
		else:
			if _is_dragging:
				_is_dragging = false
				for cell in _selected:
					_set_highlight(cell.x, cell.y, false)
				_process_chain()
				_selected.clear()

	elif event is InputEventScreenDrag and _is_dragging:
		var cell := _cell_at(event.position)
		if cell == Vector2i(-1, -1):
			return

		if _selected.size() >= 2 and cell == _selected[-2]:
			var tail: Vector2i = _selected.back()
			_set_highlight(tail.x, tail.y, false)
			_selected.resize(_selected.size() - 1)
			return

		if _selected.has(cell) or not _is_orthogonal_neighbor(_selected.back(), cell):
			return

		var candidate: Dictionary = grid_data[cell.y][cell.x]

		if candidate["is_wildcard"]:
			_selected.append(cell)
			_set_highlight(cell.x, cell.y, true)
			return

		var anchor = _chain_anchor(_selected)
		if anchor != null and not are_equivalent(anchor, candidate):
			return

		_selected.append(cell)
		_set_highlight(cell.x, cell.y, true)


func _process_chain() -> void:
	# Capture the chain locally — _selected is cleared by the caller once we hit await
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

	print("VALID CLEAR: %d tiles of [%s]" % [chain.size(), anchor["family"]])
	is_animating = true

	# Set pivot to tile centre so scale-to-zero shrinks inward
	for cell in chain:
		var node: Panel = grid_data[cell.y][cell.x]["node"]
		node.pivot_offset = Vector2(_tile_w / 2.0, _tile_h / 2.0)

	# Phase 1: scale cleared tiles to zero over 0.1s
	var clear_tween := create_tween()
	clear_tween.set_parallel(true)
	for cell in chain:
		clear_tween.tween_property(grid_data[cell.y][cell.x]["node"], "scale", Vector2.ZERO, 0.1)
	await clear_tween.finished

	for cell in chain:
		grid_data[cell.y][cell.x]["node"].queue_free()
		grid_data[cell.y][cell.x] = null

	# Rearrange grid_data; surviving nodes still have their old screen positions
	_apply_gravity()

	# Phase 2: surviving tiles fall + new tiles spawn and fall, all in parallel
	var motion_tween := create_tween()
	motion_tween.set_parallel(true)

	for row in GRID_ROWS:
		for col in GRID_COLS:
			var data = grid_data[row][col]
			if data == null:
				continue
			var node: Panel = data["node"]
			var target := Vector2(MARGIN + col * (_tile_w + GAP), MARGIN + row * (_tile_h + GAP))
			if node.position != target:
				motion_tween.tween_property(node, "position", target, 0.25) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Spawn new tiles one tile-height above the grid, then tween them into their slots
	for row in GRID_ROWS:
		for col in GRID_COLS:
			if grid_data[row][col] != null:
				continue
			var fkey: String = _active_families[randi() % _active_families.size()]
			var forms: Array = FAMILIES[fkey]
			grid_data[row][col] = _make_tile(fkey, forms[randi() % forms.size()])
			_spawn_tile(row, col)
			var node: Panel = grid_data[row][col]["node"]
			var target := node.position
			node.position = Vector2(target.x, MARGIN - _tile_h)
			motion_tween.tween_property(node, "position", target, 0.25) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await motion_tween.finished
	is_animating = false
