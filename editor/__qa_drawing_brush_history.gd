extends SceneTree
## Input regression for the private Drawing workspace. No production code changes.
const Ops = preload("res://frame_center_ops.gd")
const INK := Color8(21, 147, 219, 189)
const TIPS := ["■", "●", "▨"]
const COUNTS := [25, 21, 13]
const CENTERS := [Vector2i(12, 12), Vector2i(24, 12), Vector2i(36, 12)]
var passed := 0
var failures: Array[String] = []


func _init() -> void:
	call_deferred("run")


func check(ok: bool, description: String) -> void:
	if ok:
		passed += 1
		print("BRUSH_PASS ", description)
	else:
		failures.append(description)
		printerr("BRUSH_FAIL ", description)


func input_key(code: Key, ctrl := false, alt := false, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	e.ctrl_pressed = ctrl
	e.alt_pressed = alt
	e.echo = echo
	root.push_input(e)


func mouse_button(which: MouseButton, where: Vector2, down := true) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = where
	e.button_index = which
	e.pressed = down
	if down and which == MOUSE_BUTTON_LEFT:
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	return e


func canvas_click(ui, cell: Vector2i) -> void:
	var where: Vector2 = ui.offset + (Vector2(cell) + Vector2(0.5, 0.5)) * ui.zoom
	ui.board.gui_input.emit(mouse_button(MOUSE_BUTTON_LEFT, where))
	ui.board.gui_input.emit(mouse_button(MOUSE_BUTTON_LEFT, where, false))


func expected_tip(center: Vector2i, tip: int, bounds: Rect2i) -> Dictionary:
	# Independent 5x5 reference: the circle drops corners, dither keeps even parity.
	var out := {}
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var cell := center + Vector2i(dx, dy)
			if not bounds.has_point(cell):
				continue
			if tip == 1 and absi(dx) == 2 and absi(dy) == 2:
				continue
			if tip == 2 and posmod(cell.x + cell.y, 2) != 0:
				continue
			out[cell] = true
	return out


func actual_tip(center: Vector2i, tip: int, bounds: Rect2i) -> Dictionary:
	var out := {}
	for rect in Ops.tip_rects(center, 5, tip, bounds):
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				out[Vector2i(x, y)] = true
	return out


func count_diff(a: Image, b: Image) -> int:
	var ax := a.get_data()
	var bx := b.get_data()
	if ax.size() != bx.size():
		return -1
	var count := 0
	for j in range(0, ax.size(), 4):
		if ax[j] != bx[j] or ax[j+1] != bx[j+1] or ax[j+2] != bx[j+2] or ax[j+3] != bx[j+3]:
			count += 1
	return count


func run() -> void:
	root.size = Vector2i(1120, 700)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.set_language("es")
	ui.blank()
	ui.change_workspace(2)
	await process_frame
	var board_size := Vector2i(ui.m.w(), ui.m.h())
	var bounds := Rect2i(Vector2i.ZERO, board_size)
	for tip in TIPS.size():
		var stamp := actual_tip(CENTERS[tip], tip, bounds)
		check(stamp.size() == COUNTS[tip] and stamp == expected_tip(CENTERS[tip], tip, bounds), "5 px tip %s: exact mask (%d cells)" % [TIPS[tip], COUNTS[tip]])
		check(actual_tip(Vector2i.ZERO, tip, bounds) == expected_tip(Vector2i.ZERO, tip, bounds), "tip %s clips safely at top-left" % TIPS[tip])

	var blank: PackedByteArray = ui.m.render(0).get_data()
	var blank_neighbor: PackedByteArray = ui.m.render(1).get_data()
	var before_tools: String = ui.m.save_json()
	var pencil: Button = ui.pencil_button
	var tips_menu: PopupMenu = ui.pencil_menu
	pencil.gui_input.emit(mouse_button(MOUSE_BUTTON_RIGHT, pencil.size * 0.5))
	await process_frame
	check(tips_menu.visible and tips_menu.item_count == 3, "right-click Pencil opens a three-tip menu")
	for tip in TIPS.size():
		check(tips_menu.get_item_id(tip) == tip and tips_menu.get_item_text(tip).begins_with(["Brocha cuadrada","Brocha redonda","Brocha tramada"][tip]) and not tips_menu.get_item_text(tip).contains("Ctrl"), "tip menu item %d has a plain name without glyph or shortcut" % (tip+1))
	tips_menu.id_pressed.emit(2)
	check(ui.brush_tip == 2 and pencil.text.is_empty() and ui.mode.selected == 6, "menu choice selects stipple pencil")
	tips_menu.hide()
	await process_frame
	ui.board.grab_focus()
	for tip in TIPS.size():
		input_key(KEY_1 + tip, true, true)
		check(ui.brush_tip == tip and pencil.text.is_empty() and ui.mode.selected == 6, "Ctrl+Alt+%d changes the tip without painting" % (tip+1))
	for language in ["es", "en"]:
		ui.set_language(language)
		await process_frame
		var magnifier: MenuButton = ui.drawing_zoom_menu
		check(magnifier.is_visible_in_tree() and magnifier.text.is_empty() and magnifier.icon != null and not magnifier.tooltip_text.is_empty(), "%s magnifier is icon-only, visible, and discoverable" % language)
	ui.set_language("es")
	await process_frame
	var width: SpinBox = ui.frame_size
	width.value = 5
	var where := width.get_global_rect().get_center()
	var before_zoom: float = ui.zoom
	var before_offset: Vector2 = ui.offset
	root.push_input(mouse_button(MOUSE_BUTTON_WHEEL_UP, where))
	check(width.value == 6 and ui.zoom == before_zoom and ui.offset == before_offset, "wheel up over width changes 5 to 6, not camera")
	root.push_input(mouse_button(MOUSE_BUTTON_WHEEL_DOWN, where))
	check(width.value == 5 and ui.zoom == before_zoom and ui.offset == before_offset, "wheel down over width changes 6 to 5, not camera")
	check(ui.m.save_json() == before_tools and ui.m.history.is_empty() and ui.m.future.is_empty(), "UI-only controls do not change project/history")

	var snapshots: Array[PackedByteArray] = [blank]
	ui.brush.color = INK
	for tip in TIPS.size():
		input_key(KEY_1 + tip, true, true)
		var before: Image = ui.m.render(0)
		canvas_click(ui, CENTERS[tip])
		var after: Image = ui.m.render(0)
		var color_ok := true
		for cell in expected_tip(CENTERS[tip], tip, bounds):
			if after.get_pixelv(cell).to_rgba32() != INK.to_rgba32():
				color_ok = false
		check(color_ok and count_diff(before, after) == COUNTS[tip], "canvas stamp %s changes exactly %d cells with exact ink RGBA" % [TIPS[tip], COUNTS[tip]])
		check(ui.m.history.size() == tip+1 and ui.m.render(1).get_data() == blank_neighbor, "stamp %s is one undo step and touches only its own frame" % TIPS[tip])
		snapshots.append(after.get_data())

	# Send both initial and repeated key-press events through the viewport.
	for workspace in [2, 1]:
		ui.change_workspace(workspace)
		await process_frame
		ui.board.grab_focus()
		for step in 3:
			input_key(KEY_Z, true, false, step > 0)
			check(ui.m.history.size() == 2-step and ui.m.future.size() == step+1 and ui.m.render(0).get_data() == snapshots[2-step], "workspace %d Ctrl+Z step %d (echo=%s)" % [workspace, step+1, step>0])
		for step in 3:
			input_key(KEY_Y, true, false, step > 0)
			check(ui.m.history.size() == step+1 and ui.m.future.size() == 2-step and ui.m.render(0).get_data() == snapshots[step+1], "workspace %d Ctrl+Y step %d (echo=%s)" % [workspace, step+1, step>0])
		check(ui.m.render(1).get_data() == blank_neighbor, "workspace %d history preserves the adjacent frame" % workspace)
	print("DRAWING_BRUSH_HISTORY ", JSON.stringify({"passed":passed,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
