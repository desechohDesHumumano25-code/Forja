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
	assert(ui.parts_canvas.source != null)
	var original: PackedByteArray = m.images[1].get_data()
	m.record()
	m.images[1].set_pixel(0,0,Color.MAGENTA)
	m.p.png[1] = "data:image/png;base64," + Marshalls.raw_to_base64(m.images[1].save_png_to_buffer())
	ui.changed(true)
	ui.zoom = 7.0
	ui.offset = Vector2(12,34)
	ui.parts_canvas.factor = 9.0
	ui.parts_canvas.origin = Vector2(21,43)
	ui.undo(true)
	await process_frame
	assert(m.images[1].get_data() == original)
	assert(ui.zoom == 7.0 and ui.offset == Vector2(12,34))
	assert(ui.parts_canvas.factor == 9.0 and ui.parts_canvas.origin == Vector2(21,43))
	ui.undo(false)
	await process_frame
	assert(m.images[1].get_pixel(0,0) == Color.MAGENTA)
	assert(ui.parts_canvas.factor == 9.0 and ui.parts_canvas.origin == Vector2(21,43))
	ui.change_workspace(2)
	await process_frame
	m.record()
	m.p.W += 8
	ui.changed(true)
	ui.zoom = 4.0
	ui.offset = Vector2(37,29)
	ui.undo(true)
	await process_frame
	assert(ui.zoom == 4.0 and ui.offset == Vector2(37,29))
	ui.undo(false)
	await process_frame
	assert(ui.zoom == 4.0 and ui.offset == Vector2(37,29))
	print("PASS historial conserva zoom y desplazamiento, Deshacer y Rehacer, Retoque y Dibujo")
	quit()
