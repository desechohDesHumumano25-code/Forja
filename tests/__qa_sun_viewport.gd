extends SceneTree
func _init():
	call_deferred("run")
func click(at: Vector2, down: bool):
	var e := InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	e.pressed=down
	root.push_input(e,true)
func move(at: Vector2, before: Vector2):
	var e := InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	e.relative=at-before
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
func attempt(ui) -> bool:
	var marker = ui.experimental_light_canvas_sun()
	var m = ui.m
	if not marker is Vector2:
		return false
	var before: PackedByteArray = m.render(m.f).get_data()
	var doc: String = m.save_json()
	var xform: Transform2D = ui.board.get_global_transform_with_canvas()
	var start: Vector2 = xform * (ui.offset+marker*ui.zoom)
	var dest: Vector2 = xform * (ui.offset+Vector2(83,54)*ui.zoom)
	click(start,true)
	move(dest,start)
	await process_frame
	var preview = ui.experimental_light_preview
	var pass_step: bool = preview != null and preview.get_image().get_data()!=before and m.render(m.f).get_data()==before and m.save_json()==doc and not ui.experimental_light_visible()
	if pass_step:
		var expected: Image = m.experimental_light_preview_frame(m.f,Vector2(83,54),ui.experimental_light_options)
		pass_step = preview.get_image().get_data()==expected.get_data() and ui.experimental_light_options.assignments.size()==14
	click(dest,false)
	return pass_step
func run():
	root.size=Vector2i(1320,850)
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	for j in 10:
		await process_frame
	ui.change_workspace(1)
	await process_frame
	var demo: Dictionary = ui.experimental_light_demo_data()
	var fresh: bool = ui.m.p.png == demo.png and ui.m.experimental_light_saved_options(0).assignments.size()==14 and await attempt(ui)
	ui.experimental_light_cancel()
	for key in demo.experimental_light:
		demo.experimental_light[key].erase("recipe")
	const LEGACY := "user://qa_no_recipe.json"
	var f := FileAccess.open(LEGACY,FileAccess.WRITE)
	f.store_string(JSON.stringify(demo))
	f.close()
	ui.file_action(ProjectSettings.globalize_path(LEGACY),"open")
	await process_frame
	var legacy: bool = ui.m.experimental_light_saved_options(0).is_empty() and await attempt(ui)
	var png := ProjectSettings.globalize_path("user://qa_demo_export.png")
	ui.file_action(png,"png")
	var export_ok: bool = Image.load_from_file(png).get_data()==ui.m.render(ui.m.f).get_data()
	print("Fresh startup live pixels: ",fresh," | Older bundled JSON live pixels: ",legacy," | Export unchanged: ",export_ok)
	quit(0 if fresh and legacy and export_ok else 1)
