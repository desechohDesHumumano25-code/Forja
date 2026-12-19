extends SceneTree

func _init():
	call_deferred("run")

func local(ui, point: Vector2) -> Vector2:
	return ui.offset + point * ui.zoom

func mouse(ui, point: Vector2, down: bool):
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = local(ui, point)
	e.pressed = down
	ui.canvas_input(e)

func move(ui, point: Vector2):
	var e := InputEventMouseMotion.new()
	e.position = local(ui, point)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	ui.canvas_input(e)

func run():
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	for workspace in [0,1]:
		ui.blank()
		ui.change_workspace(workspace)
		ui.zoom = 3.75
		ui.offset = Vector2(13,19)
		ui.choose_piece(-1)
		ui.select_mode(0)
		var before := Vector2(float(ui.m.p.origin[0]),float(ui.m.p.origin[1]))
		var history: int = ui.m.history.size()
		mouse(ui,Vector2(14.2,13.2),true)
		move(ui,Vector2(14.8,13.9))
		assert(Vector2(float(ui.m.p.origin[0]),float(ui.m.p.origin[1])) == before)
		assert(ui.m.history.size() == history)
		move(ui,Vector2(15.02,13.99))
		assert(Vector2(float(ui.m.p.origin[0]),float(ui.m.p.origin[1])) == before + Vector2.RIGHT)
		move(ui,Vector2(13.02,14.02))
		assert(Vector2(float(ui.m.p.origin[0]),float(ui.m.p.origin[1])) == before + Vector2(-1,1))
		mouse(ui,Vector2(13.02,14.02),false)
		assert(ui.m.history.size() == history + 1)
	print("PASS canvas drag snaps on cell crossings in Animación and Retoque; fractional zoom, both directions, one undo")
	quit()
