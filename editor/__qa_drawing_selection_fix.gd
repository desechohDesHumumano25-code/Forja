extends SceneTree
## Input-path QA for Drawing: use root.push_input rather than calling tool methods.
const Ops = preload("res://frame_center_ops.gd")
const INK := Color8(51,198,153,230)
var failures := PackedStringArray()
var passed := 0

func _init():
	run.call_deferred()

func check(ok: bool, description: String):
	if ok:
		passed += 1
		print("GESTURE_PASS ",description)
	else:
		failures.append(description)
		printerr("GESTURE_FAIL ",description)

func input_key(code: Key, down := true, shift := false, ctrl := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.shift_pressed = shift
	e.ctrl_pressed = ctrl
	root.push_input(e)

func point(ui, px: Vector2i) -> Vector2:
	var local: Vector2 = ui.offset + (Vector2(px)+Vector2(.5,.5))*ui.zoom
	return ui.board.get_global_transform_with_canvas()*local

func mouse_button(where: Vector2, down: bool, shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = where
	e.global_position = where
	e.shift_pressed = shift
	root.push_input(e)

func motion(where: Vector2, from: Vector2, held := true, shift := false) -> void:
	var e := InputEventMouseMotion.new()
	e.position = where
	e.global_position = where
	e.relative = where-from
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	e.shift_pressed = shift
	root.push_input(e)

func click_at(where: Vector2, shift := false) -> void:
	mouse_button(where,true,shift)
	mouse_button(where,false,shift)

func count_ink(im: Image) -> int:
	var count := 0
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x,y).to_rgba32() == INK.to_rgba32():
				count += 1
	return count

func path_equals(im: Image, cells: Array[Vector2i]) -> bool:
	return cells.all(func(v: Vector2i): return im.get_pixelv(v).to_rgba32() == INK.to_rgba32())

func run() -> void:
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.blank()
	ui.change_workspace(2)
	await process_frame
	ui.fit()
	ui.brush.color = INK
	ui.frame_size.value = 1
	var a := Vector2i(12,15)
	var b := Vector2i(37,19)
	var c := Vector2i(17,32)
	var d := Vector2i(40,46)
	var bounds := Rect2i(0,0,ui.m.w(),ui.m.h())
	var before_next: PackedByteArray = ui.m.render(1).get_data()
	var blank: PackedByteArray = ui.m.render(0).get_data()

	click_at(point(ui,a))
	var after_dab: PackedByteArray = ui.m.render(0).get_data()
	check(count_ink(ui.m.render(0)) == 1 and ui.m.history.size() == 1 and ui.center_pen_anchor == a,"plain click makes one pixel and remembers the endpoint")
	input_key(KEY_SHIFT,true,true)
	input_key(KEY_SHIFT,false,false)
	check(ui.m.history.size() == 1 and ui.m.render(0).get_data() == after_dab,"Shift without a pointer click is harmless")

	mouse_button(point(ui,b),true,true)
	check(ui.center_drag.get("shift_click",false) and ui.center_path.front() == a and ui.center_path.back() == b,"Ctrl-free Shift-click previews from the previous pixel")
	check(ui.m.render(0).get_data() == after_dab and ui.m.history.size() == 1,"preview does not mutate the frame or history")
	mouse_button(point(ui,b),false,true)
	var expected := Ops.line_cells(a,b,bounds)
	var anchored: PackedByteArray = ui.m.render(0).get_data()
	check(path_equals(ui.m.render(0),expected) and count_ink(ui.m.render(0)) == expected.size() and ui.m.history.size() == 2,"Shift-click writes exactly the full line on release; one undo step")
	check(ui.m.render(1).get_data() == before_next,"line does not affect another frame")
	input_key(KEY_Z,true,false,true)
	check(ui.m.render(0).get_data() == after_dab,"Ctrl+Z undoes only the complete line")
	input_key(KEY_Y,true,false,true)
	check(ui.m.render(0).get_data() == anchored,"Ctrl+Y restores the exact line")

	# Re-establish a valid pen anchor, then disambiguate Shift+drag from Shift+click.
	click_at(point(ui,b))
	mouse_button(point(ui,c),true,true)
	motion(point(ui,d),point(ui,c),true,true)
	check(ui.center_drag.get("start",Vector2i.ZERO) == c and not ui.center_drag.get("shift_click",true),"Shift-drag starts at press, not the old anchor")
	check(ui.m.render(0).get_data() == anchored,"drag previews without writes")
	mouse_button(point(ui,d),false,true)
	var second := Ops.line_cells(c,d,bounds)
	check(path_equals(ui.m.render(0),second) and count_ink(ui.m.render(0)) == expected.size()+second.size() and ui.m.history.size() == 3,"Shift-drag commits its own line in one action")
	ui.step_frame(1)
	click_at(point(ui,Vector2i(43,52)),true)
	check(count_ink(ui.m.render(1)) == 1,"changing frame clears the old line anchor")

	ui.drawing_board_hover(true)
	check(ui.drawing_custom_cursor == "pen" and ui.board.mouse_default_cursor_shape == Control.CURSOR_CROSS,"pencil cursor is not the Move cursor")
	input_key(KEY_U)
	check(ui.drawing_custom_cursor == "erase" and ui.board.mouse_default_cursor_shape == Control.CURSOR_CROSS,"eraser has its own cursor")
	ui.set_center_tool("rect")
	check(ui.drawing_custom_cursor.is_empty() and ui.board.mouse_default_cursor_shape == Control.CURSOR_CROSS,"selection leaves the native crosshair")
	ui.set_center_tool("move")
	check(ui.board.mouse_default_cursor_shape == Control.CURSOR_MOVE,"move alone uses the move cursor")

	var zoom_button: MenuButton = ui.drawing_zoom_menu
	click_at(zoom_button.get_global_rect().get_center())
	check(ui.center_tool == "zoom" and not zoom_button.get_popup().visible,"click on the magnifier directly selects it")
	ui.drawing_board_hover(true)
	check(ui.drawing_custom_cursor == "zoom","magnifier has its own cursor")
	var persisted: String = ui.m.save_json()
	var history_count: int = ui.m.history.size()
	var mouse: Vector2 = point(ui,Vector2i(35,38))
	var dest := mouse + Vector2(105,-25)
	var initial_zoom: float = ui.zoom
	var inv: Transform2D = ui.board.get_global_transform_with_canvas().affine_inverse()
	var local: Vector2 = inv * mouse
	var world_point: Vector2 = (local-ui.offset)/ui.zoom
	mouse_button(mouse,true)
	motion(dest,mouse)
	check(ui.zoom > initial_zoom and (ui.offset+world_point*ui.zoom-local).abs().length() <= .72,"zoom follows the drag and preserves the pressed canvas point")
	mouse_button(dest,false)
	check(ui.m.save_json() == persisted and ui.m.history.size() == history_count,"camera drag never paints or writes history")
	var before_out: float = ui.zoom
	click_at(mouse,true)
	check(ui.zoom < before_out,"Shift-click with the magnifier zooms out")
	input_key(KEY_ESCAPE)
	check(ui.workspace == 2 and ui.center_tool.is_empty(),"Escape leaves magnifier without leaving Drawing")
	ui.blank()
	ui.change_workspace(2)
	await process_frame
	ui.fit()
	ui.brush.color = INK
	click_at(point(ui,a))
	ui.brush.color = Color8(255,100,25,255)
	var occupied := a + Vector2i(1,0)
	click_at(point(ui,occupied))
	check(not ui.circle and not ui.axes and not ui.gizmo_buttons[0].button_pressed and not ui.gizmo_buttons[1].button_pressed,"circle and axes start off in state and UI")
	var drawn: PackedByteArray = ui.m.render(0).get_data()
	ui.set_center_tool("rect")
	click_at(point(ui,a))
	mouse_button(point(ui,a),true)
	motion(point(ui,occupied),point(ui,a))
	mouse_button(point(ui,occupied),false)
	var moved: Image = ui.m.render(0)
	check(moved.get_pixelv(a).a == 0.0 and moved.get_pixelv(occupied).to_rgba32() == INK.to_rgba32(),"move selected pixel onto occupied drawing ink")
	input_key(KEY_Z,true,false,true)
	check(ui.m.render(0).get_data() == drawn,"undo restores both original colors")
	var fixture := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	fixture.set_pixelv(Vector2i(1,1),INK)
	check(Ops.shifted_ink(fixture,{Vector2i.ZERO: INK},Vector2i(1,1)).is_empty(),"an unpainted rig destination stays protected")
	ui.drawing_board_hover(false)
	check(ui.drawing_custom_cursor.is_empty(),"custom cursor resets outside the canvas")
	print("DRAWING_GESTURES ",JSON.stringify({"passed":passed,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

