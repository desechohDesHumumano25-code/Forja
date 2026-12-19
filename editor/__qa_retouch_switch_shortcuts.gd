extends SceneTree
func _init():
	call_deferred("run")
func key(ui, value: Key):
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = value
	e.physical_keycode = value
	ui._input(e)
func click_piece(ui, id):
	var m = ui.m
	for y in m.h():
		for x in m.w():
			var pos := Vector2(x+.5,y+.5)
			if m.hit(pos) != id:
				continue
			var e := InputEventMouseButton.new()
			e.position = ui.offset + pos*ui.zoom
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			ui.canvas_input(e)
			e.pressed = false
			ui.canvas_input(e)
			return true
	return false
func run():
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.reset_demo()
	ui.change_workspace(0)
	await process_frame
	var m = ui.m
	ui.select_bone(1)
	ui.parts_canvas.choose(1)
	var old = ui.parts_canvas.raw
	assert(click_piece(ui,0))
	assert(ui.workspace == 0 and ui.assembly and ui.parts_panel.visible)
	assert(m.k == 0 and ui.parts_canvas.raw == m.images[0] and ui.parts_canvas.raw != old)
	ui.tree_items[1].select(0)
	ui.on_tree_select()
	assert(m.k == 1 and ui.parts_canvas.raw == old and ui.parts_panel.visible)
	ui.board.grab_focus()
	key(ui,KEY_E)
	assert(ui.workspace == 0 and ui.parts_canvas.erase and ui.parts_canvas.tool == 0)
	key(ui,KEY_P)
	assert(ui.workspace == 0 and not ui.parts_canvas.erase)
	ui.tree_filter.grab_focus()
	key(ui,KEY_E)
	assert(not ui.parts_canvas.erase)
	ui.change_workspace(2)
	await process_frame
	key(ui,KEY_E)
	assert(ui.workspace == 2 and ui.mode.selected == 7)
	key(ui,KEY_P)
	assert(ui.mode.selected == 6)
	ui.change_workspace(1)
	await process_frame
	key(ui,KEY_E)
	assert(ui.mode.selected not in [6,7] and ui.workspace == 1)
	print("PASS cambiar pieza en Retoque por lienzo/RIG; P y E en Dibujo/Retoque, texto y Animación intactos")
	quit()
