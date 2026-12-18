extends SceneTree
# Run in isolated XDG dirs with FORJA_DRAW_TEST=1. No real project is touched.
const Ops = preload("res://frame_center_ops.gd")
const INK := Color8(98, 28, 31, 201)
const START := Vector2i(10, 10)
const END := Vector2i(38, 23)
const BOUNDS := Rect2i(0, 0, 80, 80)
var failures: Array[String] = []
var passed := 0


func _init() -> void:
	call_deferred("run")


func check(ok: bool, description: String) -> void:
	if ok:
		passed += 1
		print("DRAW_PASS ", description)
	else:
		failures.append(description)
		printerr("DRAW_FAIL ", description)


func mouse(ui, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.position = point
	event.pressed = pressed
	ui.board.gui_input.emit(event)


func motion(ui, first: Vector2, target: Vector2, held := true) -> void:
	var event := InputEventMouseMotion.new()
	event.position = target
	event.relative = target - first
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	ui.board.gui_input.emit(event)


func key(code: Key, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = ctrl
	event.pressed = true
	root.push_input(event)


func at(ui, pos: Vector2i) -> Vector2:
	return ui.offset + (Vector2(pos) + Vector2(0.5, 0.5)) * ui.zoom


func drag_cells(ui, start: Vector2i, destination: Vector2i) -> void:
	var first := at(ui, start)
	var last := at(ui, destination)
	mouse(ui, first, true)
	motion(ui, first, last)
	mouse(ui, last, false)


func rgba_equals(a: Image, b: Image) -> bool:
	return a != null and b != null and a.get_size() == b.get_size() and a.get_format() == b.get_format() and a.get_data() == b.get_data()


func nontransparent(im: Image) -> Dictionary:
	var cells := {}
	for y in im.get_height():
		for x in im.get_width():
			var pixel := im.get_pixel(x, y)
			if pixel.a > 0.0:
				cells[Vector2i(x, y)] = pixel.to_rgba32()
	return cells


func file_path(name: String) -> String:
	return ProjectSettings.globalize_path("user://draw-center-qa-" + name)


func run() -> void:
	if OS.get_environment("FORJA_DRAW_TEST") != "1":
		printerr("Set FORJA_DRAW_TEST=1 with fresh XDG paths.")
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.blank()
	ui.change_workspace(2)
	ui.zoom = 4.0
	ui.offset = Vector2(31.0, 23.0)
	ui.brush.color = INK
	var m = ui.m
	check(ui.workspace == 2 and m.w() == 80 and m.h() == 80 and m.n() == 8, "Nuevo creates 80×80, 8-frame drawing workspace")
	var source: PackedByteArray = m.images[0].get_data()
	var blank: Image = m.render(0)
	var neighbor: Image = m.render(1)
	check(nontransparent(blank).is_empty() and nontransparent(neighbor).is_empty(), "blank fixture has transparent current and neighbor frames")
	check(Ops.line_cells(START, END, BOUNDS) == Ops.line_cells(END, START, BOUNDS), "raster stable when endpoints reverse")
	ui.set_center_tool("line")
	var first := at(ui, START)
	var last := at(ui, END)
	var before_history: int = m.history.size()
	mouse(ui, first, true)
	motion(ui, first, last)
	check(ui.center_path.size() == 29 and ui.center_drag.get("end", Vector2i(-1, -1)) == END, "single motion yields 29 preview cells")
	var preview_path := file_path("preview.png")
	ui.file_action(preview_path, "png")
	var before_release := Image.load_from_file(preview_path)
	check(rgba_equals(before_release, blank) and rgba_equals(m.render(0), blank) and m.history.size() == before_history, "preview not in exported PNG/model nor Undo before release")
	mouse(ui, last, false)
	var line: Image = m.render(0)
	var painted := nontransparent(line)
	var prior := START
	var path: Array[Vector2i] = Ops.line_cells(START, END, BOUNDS)
	var valid := painted.size() == 29 and painted.has(START) and painted.has(END)
	for point in path:
		valid = valid and painted.get(point, -1) == INK.to_rgba32() and (point - prior).abs().x <= 1 and (point - prior).abs().y <= 1
		prior = point
	check(valid, "line 8-connected, 29 pixels, exact semitransparent RGBA including both ends")
	# Independent geometric oracle: the steepest valid vertical error is one half cell.
	var geometry := true
	var columns := {}
	for pixel in painted:
		var ideal_y := float(START.y) + float((pixel.x - START.x) * (END.y - START.y)) / float(END.x - START.x)
		geometry = geometry and not columns.has(pixel.x) and absf(float(pixel.y) - ideal_y) <= 0.500001
		columns[pixel.x] = true
	check(geometry and columns.size() == END.x - START.x + 1, "raster independent oracle: one cell per column and at most half-cell vertical error")
	check(m.history.size() == before_history + 1 and rgba_equals(m.render(1), neighbor) and m.images[0].get_data() == source, "one released stroke is one Undo, neighbor/source unchanged")
	key(KEY_Z, true)
	check(rgba_equals(m.render(0), blank), "Ctrl+Z restores blank")
	key(KEY_Y, true)
	check(rgba_equals(m.render(0), line), "Ctrl+Y restores exact rendered stroke")

	ui.set_center_tool("line")
	var abandoned_start := at(ui, Vector2i(4, 2))
	var abandoned_end := at(ui, Vector2i(12, 3))
	mouse(ui, abandoned_start, true)
	motion(ui, abandoned_start, abandoned_end)
	var keep_history: int = m.history.size()
	ui.step_frame(1)
	mouse(ui, abandoned_end, false)
	check(ui.center_drag.is_empty() and m.f == 1 and rgba_equals(m.render(0), line) and rgba_equals(m.render(1), neighbor) and m.history.size() == keep_history, "frame change cancels pending stroke, late release cannot affect either frame")
	ui.step_frame(-1)

	ui.set_center_tool("pixel")
	drag_cells(ui, START, START)
	check(ui.center_selection == Rect2i(START, Vector2i.ONE) and m.history.size() == keep_history, "selecting one pixel does not create edit")
	ui.set_center_tool("move")
	drag_cells(ui, START, END)
	check(rgba_equals(m.render(0), line) and m.history.size() == keep_history, "move to already occupied pixel rejects atomically")
	var dest := Vector2i(6, 15)
	drag_cells(ui, START, dest)
	var moved: Image = m.render(0)
	var expected := line.duplicate() as Image
	expected.set_pixelv(START, Color(0, 0, 0, 0))
	expected.set_pixelv(dest, INK)
	check(rgba_equals(moved, expected) and ui.center_selection.position == dest and m.history.size() == keep_history + 1, "moves exactly the selected RGBA pixel, advances selection and adds one Undo")
	check(rgba_equals(m.render(1), neighbor) and m.images[0].get_data() == source, "move also leaves neighbor and source intact")

	ui.set_center_tool("rect")
	var left := Vector2i(11, 10)
	var right := Vector2i(15, 14)
	drag_cells(ui, right, left)
	check(ui.center_selection == Rect2i(left, Vector2i(5, 5)), "reverse rectangle respects inclusive bounds")
	var moved_rect := expected.duplicate() as Image
	var touched := 0
	for y in range(left.y, right.y + 1):
		for x in range(left.x, right.x + 1):
			var p := Vector2i(x, y)
			var c := expected.get_pixelv(p)
			if c.a > 0.0:
				moved_rect.set_pixelv(p, Color(0, 0, 0, 0))
				moved_rect.set_pixelv(p + Vector2i(0, 12), c)
				touched += 1
	ui.set_center_tool("move")
	drag_cells(ui, left, left + Vector2i(0, 12))
	check(touched > 0 and rgba_equals(m.render(0), moved_rect) and ui.center_selection.position == left + Vector2i(0, 12), "moves rectangle's visible texels only, preserving blank cells")

	ui.set_center_tool("pan")
	var old_offset: Vector2 = ui.offset
	var old_zoom: float = ui.zoom
	var pan_at := Vector2(160, 96)
	var pan_to := pan_at + Vector2(31, -21)
	var pan_history: int = m.history.size()
	mouse(ui, pan_at, true)
	motion(ui, pan_at, pan_to)
	mouse(ui, pan_to, false)
	check(ui.offset == old_offset + Vector2(31, -21) and ui.zoom == old_zoom and m.history.size() == pan_history, "hand pans only the view")
	ui.set_center_background(4)
	check(ui.center_background == 4 and ui.center_paper().to_html(false) == "9d4876" and rgba_equals(m.render(0), moved_rect) and m.history.size() == pan_history, "magenta contrast background is view-only")
	var png_path := file_path("actual.png")
	ui.file_action(png_path, "png")
	check(rgba_equals(Image.load_from_file(png_path), moved_rect), "PNG uses exact frame pixels with transparent background after pan/background changes")

	ui.set_center_tool("line")
	mouse(ui, at(ui, Vector2i(7, 7)), true)
	motion(ui, at(ui, Vector2i(7, 7)), at(ui, Vector2i(13, 7)))
	key(KEY_ESCAPE)
	check(ui.workspace == 2 and ui.center_drag.is_empty() and rgba_equals(m.render(0), moved_rect) and m.history.size() == pan_history, "first Esc cancels preview without edit or leaving drawing")
	mouse(ui, at(ui, Vector2i(13, 7)), false)
	key(KEY_ESCAPE)
	check(ui.workspace == 2 and not ui.center_selection.has_area() and rgba_equals(m.render(0), moved_rect), "second Esc clears remaining selection without leaving Drawing")
	key(KEY_ESCAPE)
	check(ui.workspace == 1 and rgba_equals(m.render(0), moved_rect), "Esc with no active gesture or selection returns to animation")

	var json_path := file_path("canvas.json")
	ui.file_action(json_path, "save")
	if FileAccess.file_exists(json_path):
		ui.file_action(json_path, "open")
		check(ui.m != m and rgba_equals(ui.m.render(0), moved_rect) and rgba_equals(ui.m.render(1), neighbor), "real JSON save/open preserves edited frame and neighbor")
	else:
		check(false, "real JSON save/open preserves edited frame and neighbor")
	var target := file_path("sheet")
	var ok: bool = ui.m.pack(target)
	var info = JSON.parse_string(FileAccess.get_file_as_string(target.path_join(ui.m.export_prefix() + "_godot.json"))) if ok else null
	var sheet: Image
	if info is Dictionary and info.get("cuadros_exportados") == 8:
		sheet = Image.load_from_file(target.path_join(info.archivo_hoja))
	var cell_matches := false
	if sheet != null:
		cell_matches = rgba_equals(sheet.get_region(BOUNDS), moved_rect) and rgba_equals(sheet.get_region(Rect2i(80, 0, 80, 80)), neighbor)
	check(cell_matches, "sheet PNG read-back matches edited first and untouched second cells")

	print("DRAW_RESULT ", JSON.stringify({"checks_ok":passed,"failures":failures,"status":"PASS" if failures.is_empty() else "FAIL"}))
	quit(0 if failures.is_empty() else 1)
