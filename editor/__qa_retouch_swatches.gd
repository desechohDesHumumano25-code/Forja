extends SceneTree
func _init():
	call_deferred("run")
func run():
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.reset_demo()
	ui.change_workspace(0)
	ui.select_bone(1)
	var before = ui.drawing_swatches()
	assert(ui.retouch_swatch_buttons.size() == 3)
	for color in [Color.RED,Color.GREEN,Color.BLUE,Color.GOLD]:
		ui.parts_canvas.sampled.emit(color)
	assert(ui.retouch_recent == [Color.GOLD.to_html(true),Color.BLUE.to_html(true),Color.GREEN.to_html(true)])
	ui.retouch_swatch_buttons[1].pressed.emit()
	assert(ui.parts_canvas.ink == Color.BLUE)
	assert(ui.retouch_recent[0] == Color.BLUE.to_html(true))
	assert(ui.drawing_swatches() == before)
	print("PASS Retoque: tres colores recientes, recuperables y separados de Dibujo")
	quit()
