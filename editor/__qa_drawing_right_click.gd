extends SceneTree
func _init(): call_deferred("run")
func mouse(ui, point: Vector2i, button: int, down: bool):
	var e := InputEventMouseButton.new()
	e.position = ui.offset+ (Vector2(point)+Vector2(.5,.5))*ui.zoom
	e.button_index = button
	e.pressed = down
	ui.board.gui_input.emit(e)

func run():
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6: await process_frame
	ui.end_lesson()
	ui.blank()
	ui.change_workspace(2)
	var sample := Vector2i(15,15)
	var ink := Color8(23,149,205,173)
	ui.m.paint(sample.x,sample.y,ink)
	ui.changed()
	var before: String = ui.m.save_json()
	var steps: int = ui.m.history.size()
	ui.brush.color = Color.RED
	ui.set_center_background(4)
	mouse(ui,Vector2i(20,20),MOUSE_BUTTON_RIGHT,true)
	assert(ui.brush.color.is_equal_approx(Color.RED))
	mouse(ui,sample,MOUSE_BUTTON_RIGHT,true)
	assert(ui.brush.color.to_rgba32()==ink.to_rgba32())
	assert(ui.m.save_json()==before and ui.m.history.size()==steps)
	mouse(ui,Vector2i(21,21),MOUSE_BUTTON_LEFT,true)
	mouse(ui,Vector2i(21,21),MOUSE_BUTTON_LEFT,false)
	assert(ui.m.render(0).get_pixel(21,21).to_rgba32()==ink.to_rgba32())
	assert(ui.m.render(1).get_pixel(21,21).a==0)
	assert(ui.m.history.size()==steps+1)
	var menu: MenuButton = ui.menu_buttons["Selección"]
	menu.set_pressed_no_signal(true)
	menu.get_popup().popup_hide.emit()
	assert(not menu.button_pressed)
	print("PASS right click samples RGBA only, left paints; Selection button resets")
	quit()
