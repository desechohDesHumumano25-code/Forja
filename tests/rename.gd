extends SceneTree

func _init():
	call_deferred("run")

func run():
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await create_timer(.3).timeout
	ui.end_lesson()
	ui.select_bone(1)
	var key = InputEventKey.new()
	key.keycode = KEY_F2
	key.pressed = true
	root.push_input(key)
	await process_frame
	var dialog = root.get_last_exclusive_window()
	assert(dialog != root and dialog.title == "Renombrar pieza")
	var edit = dialog.find_children("*","LineEdit",true,false)[0]
	assert(edit.text == ui.m.p.names[1])
	edit.text = "Nuevo"
	key.keycode = KEY_ENTER
	dialog.push_input(key)
	await process_frame
	assert(ui.m.p.names[1] == "Nuevo")
	var pos = ui.bones.get_item_area_rect(ui.tree_items[0]).get_center() + ui.bones.global_position
	var move = InputEventMouseMotion.new()
	move.position = pos
	root.push_input(move,true)
	key.keycode = KEY_F2
	root.push_input(key)
	await process_frame
	dialog = root.get_last_exclusive_window()
	assert(dialog != root and ui.m.k == 1 and dialog.find_children("*","LineEdit",true,false)[0].text == "Nuevo")
	key.keycode = KEY_ESCAPE
	dialog.push_input(key)
	await process_frame
	var click = InputEventMouseButton.new()
	click.position = pos
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.double_click = true
	root.push_input(click,true)
	await process_frame
	await process_frame
	dialog = root.get_last_exclusive_window()
	assert(dialog == root and ui.row_edit.has_focus() and ui.row_edit.has_selection())
	assert(ui.row_edit.get_rect().has_point(pos - ui.bones.global_position))
	var original = ui.m.p.names[0]
	ui.row_edit.text = "Cancelar"
	root.push_input(key)
	assert(ui.m.p.names[0] == original and not ui.row_edit.visible)
	ui.start_row_edit(0)
	ui.row_edit.text = "Casco"
	key.keycode = KEY_ENTER
	root.push_input(key)
	await process_frame
	assert(ui.m.p.names[0] == "Casco" and not ui.row_edit.visible)
	ui.start_row_edit(0)
	ui.row_edit.text = "Casco azul"
	ui.row_edit.release_focus()
	assert(ui.m.p.names[0] == "Casco azul")
	ui.rig_action(0)
	await process_frame
	assert(root.get_last_exclusive_window().title == "Renombrar pieza")
	print("PASS inline rename, Enter, Esc, focus, F2, context menu")
	quit()
