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
	ui.blank()
	ui.change_workspace(2)
	await process_frame
	var m = ui.m
	var empty: PackedByteArray = m.render(0).get_data()
	var project: String = m.save_json()
	var image := Image.create(12,12,false,Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	var path := "user://reference_qa.png"
	assert(image.save_png(path) == OK)
	assert(ui.load_canvas_reference(path))
	assert(ui.reference_visible and ui.reference_opacity == .45)
	assert(ui.reference_texture.get_size() == Vector2(12,12))
	assert(m.render(0).get_data() == empty and m.save_json() == project)
	ui.open_reference_controls()
	await process_frame
	assert(ui.reference_dialog.visible)
	ui.reference_dialog.hide()
	await process_frame
	var point := Vector2i(ui.reference_position) + Vector2i(3,3)
	var pixel := Color("#6dcca6")
	ui.brush.color = pixel
	ui.select_mode(6)
	var e := InputEventMouseButton.new()
	e.position = ui.offset + (Vector2(point)+Vector2(.5,.5))*ui.zoom
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	assert(ui.center_input(e))
	e.pressed = false
	assert(ui.center_input(e))
	var painted: Image = m.render(0)
	assert(painted.get_pixelv(point) == pixel)
	assert(painted.get_pixelv(point + Vector2i.RIGHT).a == 0.0)
	ui.change_workspace(0)
	assert(ui.reference_visible)
	var after_edit: String = m.save_json()
	ui.clear_canvas_reference()
	assert(not ui.reference_visible and m.save_json() == after_edit)
	print("PASS referencia: PNG y opacidad, clic atraviesa, Retoque/Dibujo, no se mezcla al render ni se guarda en el JSON")
	quit()
