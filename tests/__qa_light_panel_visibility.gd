extends SceneTree
func _init(): call_deferred("run")
func run():
	root.size=Vector2i(1320,850)
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 8:
		await process_frame
	ui.open_experimental_light()
	var control: Button = ui.experimental_light_panel.find_child("SunVisibilityButton",true,false)
	var baked: String = ui.m.save_json()
	var original: PackedByteArray = ui.m.render(ui.m.f).get_data()
	assert(control.text=="Ocultar sol y brillo")
	control.pressed.emit()
	assert(ui.experimental_light_visible() and ui.experimental_light_canvas_sun()==null)
	assert(control.text=="Mostrar sol y brillo")
	assert(ui.texture_for(ui.m.f).get_image().get_data()==ui.m.render(ui.m.f,true,ui.checks.effects.button_pressed,-1,false).get_data())
	assert(ui.m.render(ui.m.f).get_data()==original and ui.m.save_json()==baked)
	for entry in ui.view_entries():
		if not entry.is_empty() and entry[0]=="Mostrar sol y brillo":
			entry[1].call()
	assert(ui.experimental_light_canvas_sun() is Vector2 and control.text=="Ocultar sol y brillo")
	ui.experimental_light_panel.set_english(true)
	assert(control.text=="Hide sun and highlights")
	control.pressed.emit()
	assert(control.text=="Show sun and highlights")
	print("PASS panel button, canvas-only hide, shared menu state, English labels")
	quit()
