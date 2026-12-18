extends SceneTree


func _init():
	call_deferred("run")


func button_at(ui, button: MouseButton, point: Vector2, press: bool):
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = press
	ui.board.gui_input.emit(event)


func click_cell(ui, cell: Vector2i):
	var point: Vector2 = ui.offset + (Vector2(cell) + Vector2(.5, .5)) * ui.zoom
	button_at(ui, MOUSE_BUTTON_LEFT, point, true)
	button_at(ui, MOUSE_BUTTON_LEFT, point, false)


func run():
	if OS.get_environment("FORJA_TEST") != "1":
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for _i in 6:
		await process_frame
	ui.end_lesson()
	ui.blank()
	ui.change_workspace(2)
	var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var ink := Color8(99, 28, 31, 201)
	im.set_pixel(0, 0, ink)
	im.set_pixel(1, 0, Color.WHITE)
	assert(im.save_png("user://retouch-ui-fixture.png") == OK)
	ui.scale_png.select(0)
	ui.file_action(ProjectSettings.globalize_path("user://retouch-ui-fixture.png"), "add")
	var m = ui.m
	var i: int = m.k
	m.p.rig[i] = [-1, 34, 28, 0, 0]
	m.p.origin = [0, 0]
	m.p.rotation_modes[i] = 1
	m.p.seams = false
	m.p.clean = false
	ui.update_view()
	var frame: int = m.f
	var source := Vector2i(34, 28)
	var destination := source + Vector2i(0, 1)
	var old: PackedByteArray = m.render(frame).get_data()
	var old_next: PackedByteArray = m.render(frame + 1).get_data()
	var history: int = m.history.size()
	assert(ui.retouch_bar.visible and ui.clear_retouch_button.disabled and not ui.continuous())
	ui.set_language("en")
	assert(ui.retouch_button.text == "Retouch this frame")
	ui.set_language("es")
	assert(ui.retouch_button.text == "Retocar solo este cuadro")
	assert(ui.retouch_button.disabled)
	ui.set_center_tool("pixel")
	click_cell(ui,source)
	assert(not ui.retouch_button.disabled)
	ui.retouch_button.pressed.emit()
	assert(ui.retouch_active)
	click_cell(ui, source)
	assert(ui.retouch_source == source and m.history.size() == history)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	root.push_input(key)
	assert(not ui.retouch_active and not m.has_frame_retouch() and m.history.size() == history)

	ui.set_center_tool("pixel")
	click_cell(ui,source)
	ui.retouch_button.pressed.emit()
	click_cell(ui, source)
	click_cell(ui, source + Vector2i.RIGHT)
	assert(ui.retouch_status == "occupied" and ui.retouch_source == source and m.history.size() == history)
	var local: Vector2 = ui.offset + (Vector2(destination) + Vector2(.5, .5)) * ui.zoom
	var prev_zoom: float = ui.zoom
	button_at(ui, MOUSE_BUTTON_WHEEL_UP, local, true)
	assert(ui.zoom > prev_zoom and ui.retouch_source == source)
	var prev_offset: Vector2 = ui.offset
	button_at(ui, MOUSE_BUTTON_RIGHT, local, true)
	var move := InputEventMouseMotion.new()
	move.position = local + Vector2(12, 8)
	ui.board.gui_input.emit(move)
	button_at(ui, MOUSE_BUTTON_RIGHT, move.position, false)
	assert(ui.offset == prev_offset + Vector2(12, 8) and ui.retouch_source == source)

	click_cell(ui, destination)
	assert(ui.retouch_status == "done" and m.has_frame_retouch() and not ui.clear_retouch_button.disabled)
	assert(m.history.size() == history + 1 and m.render(frame).get_pixelv(destination).is_equal_approx(ink))
	assert(m.render(frame).get_pixelv(source).a == 0 and m.render(frame + 1).get_data() == old_next)
	ui.step_frame(1)
	assert(not ui.retouch_active and ui.clear_retouch_button.disabled)
	ui.step_frame(-1)
	ui.clear_retouch_button.pressed.emit()
	assert(not m.has_frame_retouch() and m.render(frame).get_data() == old)
	ui.undo(true)
	assert(m.has_frame_retouch() and m.render(frame).get_pixelv(destination).is_equal_approx(ink))
	ui.change_workspace(1)
	assert(not ui.retouch_bar.visible)
	ui.blank()
	assert(ui.m.images.size() == 1 and not ui.m.has_frame_retouch())
	print("PASS frame retouch UI: Spanish/English, source, cancel, occupied, wheel, pan, apply, frame isolation, clear/undo, new project")
	quit()
