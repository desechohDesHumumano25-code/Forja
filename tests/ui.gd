extends SceneTree

func _init():
	call_deferred("run")


func run():
	if OS.get_environment("FORJA_TEST") != "1":
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	ui.end_lesson()
	await create_timer(.12).timeout
	assert(ui.left_panel.size.x == 269)
	for delta in [100, -126]:
		var before = ui.left_panel.size.x
		var pos = ui.left_panel.global_position + Vector2(before + 5, 80)
		var press = InputEventMouseButton.new()
		press.position = pos
		press.button_index = MOUSE_BUTTON_LEFT
		press.button_mask = MOUSE_BUTTON_MASK_LEFT
		press.pressed = true
		root.push_input(press, true)
		var motion = InputEventMouseMotion.new()
		motion.relative = Vector2(delta, 0)
		motion.position = pos + motion.relative
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		press.position = motion.position
		press.button_mask = 0
		press.pressed = false
		root.push_input(press, true)
		await process_frame
		await process_frame
		print("RIG ", before, " -> ", ui.left_panel.size.x)
		assert(ui.left_panel.size.x == before + delta)
	ui.toggle_panels()
	await process_frame
	ui.toggle_panels()
	await process_frame
	await process_frame
	assert(ui.left_panel.size.x == 243)
	ui.rig_split.split_offset = 269
	for theme_index in [0, 1]:
		ui.apply_skin(theme_index)
		for width in [1120, 1310]:
			root.size = Vector2i(width, 700)
			ui.compact_tools()
			for i in [0, 1, 2, 6, 7, 0]:
				ui.select_mode(i)
				await process_frame
				await process_frame
				var minimum = ui.ui_root.get_combined_minimum_size()
				print(ui.skins[theme_index], " ", width, " ", i, " ", minimum)
				assert(minimum.x <= width and minimum.y <= 700)
				var active = ui.tools_group.filter(func(b): return b.button_pressed)
				assert(active.size() == 1 and active[0].get_meta("mode") == i)
				assert(active[0].get_theme_stylebox("pressed").bg_color == ui.skin.colors.primary)
		assert(ui.hotkeys["Guardar"].tooltip_text.contains("Ctrl+S"))
		assert(ui.hotkeys["Exportar"].tooltip_text.contains("Ctrl+E"))
		ui.toggle()
		assert(ui.play_button.icon == ui.icons.pause)
		ui.toggle()
		assert(ui.play_button.icon == ui.icons.play)
	ui.current_path = "user://ui.json"
	var key = InputEventKey.new()
	key.keycode = KEY_S
	key.ctrl_pressed = true
	key.pressed = true
	root.push_input(key)
	await process_frame
	assert(ui.receipt.visible and ui.receipt.text == "Guardado")
	ui.file_action("user://preview.png", "png")
	assert(ui.receipt.visible and ui.receipt.text == "Exportado")
	await create_timer(1.8).timeout
	assert(not ui.receipt.visible)
	key.keycode = KEY_E
	root.push_input(key)
	await process_frame
	assert(ui.review_panel.visible)
	print("PASS UI")
	quit()
