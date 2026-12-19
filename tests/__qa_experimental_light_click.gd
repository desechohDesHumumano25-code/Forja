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
	assert(ui.experimental_light_canvas_sun() == null)
	ui.open_experimental_light()
	assert(ui.experimental_light_canvas_sun() is Vector2)
	assert(ui.experimental_light_options.range == 5)
	ui.experimental_light_cancel()
	assert(ui.experimental_light_canvas_sun() == null)
	var m = ui.m
	var sun := Vector2(46,30)
	var opts := {"assignments":{0:"metal",1:"glass",3:"wood"},"strength":1.1,"range":5,"whole_cycle":false}
	assert(m.experimental_light_bake(sun,opts).is_empty())
	var path := ProjectSettings.globalize_path("user://qa_sun_click.json")
	ui.file_action(path,"save")
	ui.file_action(path,"open")
	m=ui.m
	assert(m.experimental_light_saved_options(0).assignments["1"]=="glass")
	var original: PackedByteArray = m.render(0).get_data()
	var saved: String = m.save_json()
	var e := InputEventMouseButton.new()
	e.pressed=true
	e.button_index=MOUSE_BUTTON_LEFT
	assert(ui.experimental_light_canvas_sun()==sun)
	e.position=ui.offset+Vector2(28,16)*ui.zoom
	assert(not ui.experimental_light_input(e))
	e.position=ui.offset+sun*ui.zoom+Vector2(5,3)
	assert(ui.experimental_light_input(e))
	assert(not ui.experimental_light_visible() and ui.experimental_light_canvas_sun()==sun)
	var motion := InputEventMouseMotion.new()
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	motion.position=e.position+Vector2(1,1)
	assert(ui.experimental_light_input(motion))
	assert(ui.experimental_light_canvas_sun()==sun)
	motion.position=ui.offset+Vector2(28,16)*ui.zoom+Vector2(5,3)
	assert(ui.experimental_light_input(motion))
	assert(ui.experimental_light_position.is_equal_approx(Vector2(28,16)))
	e.pressed=false
	e.position=motion.position
	assert(ui.experimental_light_input(e))
	await process_frame
	assert(not ui.experimental_light_visible())
	assert(ui.experimental_light_canvas_sun().is_equal_approx(Vector2(28,16)))
	assert(ui.experimental_light_preview != null)
	assert(m.render(0).get_data()==original and m.save_json()==saved)
	e.pressed=true
	assert(ui.experimental_light_input(e))
	e.pressed=false
	assert(ui.experimental_light_input(e))
	assert(ui.experimental_light_visible() and ui.experimental_light_options.assignments["1"]=="glass")
	assert(ui.experimental_light_canvas_sun().is_equal_approx(Vector2(28,16)))
	ui.experimental_light_cancel()
	assert(ui.experimental_light_canvas_sun()==sun)
	assert(m.render(0,false,true,-1,false).get_data()!=original)
	ui.experimental_light_toggle_visibility()
	assert(ui.experimental_light_canvas_sun()==null)
	assert(ui.texture_for(0).get_image().get_data()==m.render(0,true,ui.checks.effects.button_pressed,-1,false).get_data())
	assert(m.render(0).get_data()==original and m.save_json()==saved)
	ui.experimental_light_toggle_visibility()
	assert(ui.experimental_light_canvas_sun()==sun)
	assert(ui.texture_for(0).get_image().get_data()==m.render(0,true,ui.checks.effects.button_pressed).get_data())
	DirAccess.remove_absolute(path)
	print("PASS: direct closed-panel drag, click on release, no phantom sun, toggle marker and highlight, save/export unchanged.")
	quit()
