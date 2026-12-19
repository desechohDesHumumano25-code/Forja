extends SceneTree
func _init():
	call_deferred("run")
func run():
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.reset_demo()
	ui.change_workspace(0)
	ui.select_bone(1)
	await process_frame
	var m = ui.m
	var c = ui.parts_canvas
	var original: PackedByteArray = m.images[1].get_data()
	c.choose(1)
	c.draft = m.images[1].duplicate()
	c.draft.set_pixel(0,0,Color.MAGENTA)
	ui.select_bone(0)
	assert(m.k == 1 and is_instance_valid(ui.pending_piece_dialog))
	assert(c.draft != null and m.images[1].get_data() == original)
	ui.pending_piece_dialog.canceled.emit()
	await process_frame
	assert(m.k == 1 and c.draft != null)
	ui.select_bone(0)
	ui.pending_piece_dialog.confirmed.emit()
	await process_frame
	assert(m.k == 0 and m.images[1].get_pixel(0,0) == Color.MAGENTA and c.draft == null)
	ui.select_bone(1)
	assert(m.k == 1 and not is_instance_valid(ui.pending_piece_dialog))
	c.choose(1)
	c.draft = m.images[1].duplicate()
	c.draft.set_pixel(0,0,Color.LIME)
	ui.select_bone(0)
	ui.pending_piece_dialog.custom_action.emit("discard")
	await process_frame
	assert(m.k == 0 and m.images[1].get_pixel(0,0) == Color.MAGENTA and c.draft == null)
	print("PASS Retoque: cambio directo sin cambios pendientes, aviso que preserva edición y aplicar/descartar/cancelar")
	quit()
