extends SceneTree
func _init(): call_deferred("run")
func run():
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	var valid: bool = ui.m.p.name=="QA Sesion propia" and ui.experimental_light_canvas_sun()==null
	print("Saved session takes priority, no phantom light: ",valid)
	quit(0 if valid else 1)
