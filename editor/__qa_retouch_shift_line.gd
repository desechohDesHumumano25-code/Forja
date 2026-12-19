extends SceneTree
const INK := Color("#c57733")
func _init():
	call_deferred("run")
func click(canvas, p: Vector2i, shifted := false):
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = canvas.origin+(Vector2(p)+Vector2(.5,.5))*canvas.factor
	e.shift_pressed = shifted
	e.pressed = true
	canvas._gui_input(e)
	e.pressed = false
	canvas._gui_input(e)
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
	var m = ui.m
	for i in [0,1]:
		var im := Image.create(16,16,false,Image.FORMAT_RGBA8)
		m.images[i] = im
		m.p.sizes[i] = 1
		m.p.png[i] = "data:image/png;base64,"+Marshalls.raw_to_base64(im.save_png_to_buffer())
	ui.changed(true)
	var c = ui.parts_canvas
	c.ink = INK
	click(c,Vector2i(3,5))
	var h: int = m.history.size()
	click(c,Vector2i(9,5),true)
	for x in range(3,10):
		assert(m.images[1].get_pixel(x,5) == INK)
	assert(m.images[1].get_pixel(1,1).a == 0.0 and m.images[1].get_pixel(6,6).a == 0.0)
	assert(m.history.size() == h+1)
	ui.undo(true)
	assert(m.images[1].get_pixel(3,5) == INK and m.images[1].get_pixel(4,5).a == 0.0)
	ui.select_bone(0)
	click(c,Vector2i(12,12),true)
	assert(m.images[0].get_pixel(12,12) == INK and m.images[0].get_used_rect().size == Vector2i.ONE)
	c.fill_mode = true
	var before: PackedByteArray = m.images[0].get_data()
	click(c,Vector2i.ONE,true)
	assert(m.images[0].get_data() == before)
	click(c,Vector2i.ONE)
	assert(m.images[0].get_pixel(0,0) == INK)
	print("PASS Mayús+clic solo traza; un Deshacer, no hereda punto de otra pieza, relleno explícito")
	quit()
