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
	ui.change_workspace(1)
	var m = ui.m
	var sun := Vector2(47.5,29.75)
	assert(ui.experimental_light_canvas_sun()==null)
	ui.open_experimental_light()
	ui.experimental_light_set_position(sun)
	var opts := {"assignments":{0:"metal",1:"glass",3:"wood"},"strength":1.1,"range":5,"whole_cycle":true}
	ui.experimental_light_apply(opts)
	var b: PackedByteArray = m.render(0).get_data()
	ui.experimental_light_set_position(Vector2(10.0,15.0))
	ui.experimental_light_cancel()
	assert(ui.experimental_light_canvas_sun()==sun)
	assert(m.render(0).get_data()==b)
	for j in m.n():
		m.f=j
		assert(ui.experimental_light_canvas_sun()==sun)
	m.f=0
	var saved: Dictionary = JSON.parse_string(m.save_json())
	var reopened = preload("res://model.gd").new()
	assert(reopened.install(saved) and reopened.experimental_light_saved_position(0)==sun)
	assert(reopened.render(0).get_data()==b)
	ui.undo(true)
	assert(ui.experimental_light_canvas_sun()==null)
	ui.undo(false)
	assert(ui.experimental_light_canvas_sun()==sun)
	var legacy: Dictionary = JSON.parse_string(reopened.save_json())
	for key in legacy.experimental_light:
		legacy.experimental_light[key].erase("sun")
	assert(reopened.install(legacy) and reopened.experimental_light_saved_position(0)==null and reopened.render(0).get_data()==b)
	print("PASS: marker persists through close, cycle, reload and Redo without touching output PNG; legacy files supported.")
	quit()
