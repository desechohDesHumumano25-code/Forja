extends SceneTree

func _init():
	call_deferred("run")


func key(code, shift = false):
	var e = InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.shift_pressed = shift
	root.push_input(e)


func move_handle(split, shift, twice = false):
	var handle = split.get_drag_area_control()
	var pos = handle.get_global_rect().get_center()
	var event = InputEventMouseButton.new()
	event.button_index = 1
	event.button_mask = 1
	event.pressed = true
	event.double_click = twice
	event.position = pos
	root.push_input(event,true)
	var motion = InputEventMouseMotion.new()
	motion.button_mask = 1
	motion.position = pos + shift
	motion.relative = shift
	root.push_input(motion,true)
	event.position = motion.position
	event.button_mask = 0
	event.pressed = false
	root.push_input(event,true)
	await process_frame
	await process_frame


func run():
	if OS.get_environment("FORJA_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	root.size = Vector2i(1120,700)
	var scene = load("res://main.tscn")
	var ui = scene.instantiate()
	root.add_child(ui)
	await create_timer(.18).timeout
	ui.end_lesson()
	ui.reset_demo()
	ui.select_bone(2)
	ui.step_frame(2)
	var before = ui.m.p.frames.duplicate(true)
	var history = ui.m.history.size()
	for skin in [1,0]:
		ui.choose_theme(skin)
		for i in [0,2,3,1]:
			ui.workspace_tabs[i].pressed.emit()
			await process_frame
			await process_frame
			var minimum = ui.ui_root.get_combined_minimum_size()
			print("workspace ",i," ",minimum)
			assert(ui.workspace == i and minimum.x <= 1120 and minimum.y <= 700)
			assert(ui.m.k == 2 and ui.m.f == 2 and ui.m.p.frames == before and ui.m.history.size() == history)
	for i in 3:
		[ui.bones,ui.piece,ui.length_field.get_line_edit()][i].grab_focus()
		key(KEY_F6+i)
		assert(not ui.docks()[i].visible and ui.board.has_focus())
		ui.edges[i].pressed.emit()
		assert(ui.docks()[i].visible)
		await process_frame
		await process_frame
	for entry in [[ui.prop_split,Vector2(-34,0)],[ui.divider,Vector2(0,-30)],[ui.rig_split,Vector2(25,0)]]:
		var split = entry[0]
		var old = split.split_offset
		await move_handle(split,entry[1])
		print("drag ",old," -> ",split.split_offset)
		assert(split.split_offset == old + entry[1].x + entry[1].y)
		await move_handle(split,Vector2.ZERO,true)
		print("reset ",split.split_offset)
		assert(split.split_offset == old)
	ui.prop_split.split_offset = -304
	ui.divider.split_offset = -252
	key(KEY_F6)
	key(KEY_TAB)
	assert(not ui.timeline_panel.visible and not ui.side_panel.visible)
	key(KEY_TAB)
	assert(not ui.left_panel.visible and ui.side_panel.visible and ui.timeline_panel.visible)
	key(KEY_TAB,true)
	assert(ui.timeline_panel.visible and not ui.side_panel.visible)
	key(KEY_TAB,true)
	ui.store_named("Sax")
	ui.change_workspace(2)
	ui.restore_named("Sax")
	assert(ui.workspace == 1 and ui.prop_split.split_offset == -304 and ui.divider.split_offset == -252 and not ui.left_panel.visible)
	ui.reset_layout()
	ui.restore_named("Sax")
	for caption in ui.menu_buttons:
		var popup = ui.menu_buttons[caption].get_popup()
		for count in 2:
			popup.about_to_popup.emit()
			assert(popup.item_count > 0)
	ui.save_layout()
	ui.queue_free()
	await process_frame
	ui = scene.instantiate()
	root.add_child(ui)
	await create_timer(.15).timeout
	assert(not ui.left_panel.visible and ui.prop_split.split_offset == -304 and ui.divider.split_offset == -252)
	ui.restore_named("Sax")
	assert(ui.workspace == 1)
	ui.current_path = "user://Lancero_New.json"
	ui.changed()
	assert(ui.project_label.text == "Lancero_New.json" and ui.dirty_star.visible)
	ui.file_action(ui.current_path,"save")
	assert(not ui.dirty_star.visible and ui.recent_paths[0] == ui.current_path)
	ui.change_workspace(2)
	await process_frame
	await process_frame
	var frame = ui.m.render(ui.m.f,true,ui.checks.effects.button_pressed)
	var rect = frame.get_used_rect()
	var px = rect.position
	while frame.get_pixelv(px).a == 0:
		px.x += 1
		assert(px.x < rect.end.x)
	var tap = InputEventMouseButton.new()
	tap.button_index = 1
	tap.pressed = true
	tap.position = ui.offset + (Vector2(px)+Vector2(.5,.5))*ui.zoom
	ui.dropper.button_pressed = true
	ui.dropper.pressed.emit()
	ui.canvas_input(tap)
	assert(ui.brush.color == frame.get_pixelv(px) and not ui.sampling and not ui.session_modified)
	print("PASS workspaces, panel focus, drag, resets, named layouts, persistence, menus")
	quit()
