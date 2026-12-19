extends SceneTree

func _init():
	call_deferred("run")

func click_piece(ui, id):
	var m = ui.m
	for y in m.h():
		for x in m.w():
			var p := Vector2(x+.5,y+.5)
			if m.hit(p) != id:
				continue
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = ui.offset+p*ui.zoom
			e.pressed = true
			ui.canvas_input(e)
			e.pressed = false
			ui.canvas_input(e)
			return true
	return false

func del(ui):
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = KEY_DELETE
	e.physical_keycode = KEY_DELETE
	ui._input(e)

func run():
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	for workspace in [0,1]:
		ui.reset_demo()
		ui.change_workspace(workspace)
		await process_frame
		ui.select_mode(0)
		var m = ui.m
		var count: int = m.images.size()
		var id := -1
		for i in m.images.size():
			var can_remove: bool = not m.p.rig.any(func(r): return int(r[0]) == i)
			if can_remove and click_piece(ui,i):
				id = i
				break
		assert(id >= 0)
		assert(ui.canvas_delete_target == id)
		var name: String = m.p.names[id]
		ui.tree_filter.grab_focus()
		del(ui)
		assert(m.images.size() == count)
		ui.board.grab_focus()
		del(ui)
		assert(m.images.size() == count-1 and name not in m.p.names)
		ui.undo(true)
		assert(m.images.size() == count and m.p.names[id] == name)
		print("PASS Supr lienzo %d: una pieza, no desde texto y Ctrl+Z recupera" % workspace)
	quit()
