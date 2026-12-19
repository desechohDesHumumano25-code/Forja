extends SceneTree

const WALL := Color("#314758")
const INK := Color("#c99446")
const BOX := Rect2i(5,5,5,5)

func _init():
	call_deferred("run")

func click(where: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = where
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e

func border() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(BOX.position.y,BOX.end.y):
		for x in range(BOX.position.x,BOX.end.x):
			if x in [BOX.position.x,BOX.end.x-1] or y in [BOX.position.y,BOX.end.y-1]:
				cells.append(Vector2i(x,y))
	return cells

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
	for p in border():
		m.paint(p.x,p.y,WALL)
	ui.changed()
	var base: PackedByteArray = m.render(0).get_data()
	var next: PackedByteArray = m.render(1).get_data()
	assert(ui.center_buttons.fill.icon != null and ui.center_buttons.fill.text.is_empty())
	ui.center_buttons.fill.pressed.emit()
	ui.brush.color = INK
	var n: int = m.history.size()
	var location: Vector2 = ui.offset + Vector2(7.5,7.5)*ui.zoom
	ui.center_input(click(location))
	var img: Image = m.render(0)
	assert(img.get_pixel(7,7) == INK and img.get_pixel(5,6) == WALL and img.get_pixel(4,7).a == 0)
	assert(m.render(1).get_data() == next and m.history.size() == n+1)
	ui.center_input(click(location))
	assert(m.history.size() == n+1)
	ui.undo(true)
	assert(m.render(0).get_data() == base)
	print("PASS Dibujo: ícono, relleno contiguo, sin escape, un Deshacer, sin cambios en otro cuadro")

	ui.reset_demo()
	ui.change_workspace(0)
	ui.select_bone(1)
	await process_frame
	var part := Image.create(16,16,false,Image.FORMAT_RGBA8)
	for p in border():
		part.set_pixelv(p,WALL)
	m.images[1] = part
	m.p.sizes[1] = 1
	m.p.png[1] = "data:image/png;base64," + Marshalls.raw_to_base64(part.save_png_to_buffer())
	ui.changed(true)
	var canvas = ui.parts_canvas
	canvas.ink = INK
	var actions = canvas.get_parent().find_children("*","Button",true,false)
	var fill = null
	for button in actions:
		if button.tooltip_text in ["Rellenar una zona contigua","Fill a connected area"]:
			fill = button
			break
	assert(fill != null and fill.icon != null and fill.text.is_empty())
	fill.pressed.emit()
	assert(canvas.fill_mode)
	n = m.history.size()
	canvas._gui_input(click(canvas.origin + Vector2(7.5,7.5)*canvas.factor))
	assert(part.get_pixel(7,7) == INK and part.get_pixel(5,6) == WALL and part.get_pixel(4,7).a == 0)
	assert(m.history.size() == n+1)
	ui.undo(true)
	assert(m.images[1].get_pixel(7,7).a == 0)
	ui.undo(false)
	assert(m.images[1].get_pixel(7,7) == INK)
	print("PASS Retoque: ícono, relleno contiguo, sin escape, Deshacer y Rehacer")
	quit()
