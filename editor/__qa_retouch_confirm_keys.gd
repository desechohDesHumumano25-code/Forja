extends SceneTree
func _init():
	call_deferred("run")
func key(ui, k: Key, ctrl := false):
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = k
	e.physical_keycode = k
	e.ctrl_pressed = ctrl
	ui._input(e)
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
	ui.board.grab_focus()
	c.choose(1)
	c.draft = m.images[1].duplicate()
	c.draft.set_pixel(0,0,Color.MAGENTA)
	key(ui,KEY_ENTER)
	assert(c.draft != null and m.images[1].get_pixel(0,0) != Color.MAGENTA)
	key(ui,KEY_S,true)
	assert(c.draft == null and m.images[1].get_pixel(0,0) == Color.MAGENTA)
	assert(ui.current_path.is_empty())
	c.choose(1)
	c.draft = m.images[1].duplicate()
	c.draft.set_pixel(0,0,Color.LIME)
	key(ui,KEY_ESCAPE)
	assert(c.draft == null and m.images[1].get_pixel(0,0) == Color.MAGENTA and ui.workspace == 0)
	var project := "user://qa_ctrl_s_project.json"
	ui.current_path = ProjectSettings.globalize_path(project)
	key(ui,KEY_S,true)
	assert(FileAccess.file_exists(project))
	print("PASS Ctrl+S aplica retoque pendiente, Esc cancela sin salir, Enter no aplica y Ctrl+S normal guarda")
	quit()
