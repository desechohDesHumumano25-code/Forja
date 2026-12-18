extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func tap(code: int) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.pressed = true
	root.push_input(press)
	var release: InputEventKey = press.duplicate()
	release.pressed = false
	root.push_input(release)

func run() -> void:
	root.size = Vector2i(1120, 700)
	var welcome := FileAccess.open("user://welcome-v1", FileAccess.WRITE)
	welcome.store_string("1")
	welcome.close()
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	await process_frame
	var failures: Array[String] = []
	for tab in ui.workspace_tabs:
		if tab.icon != null or tab.text.is_empty():
			failures.append("workspace tab is not plain text")
	ui.change_workspace(1)
	ui.board.grab_focus()
	tap(KEY_M)
	if ui.mode.selected != 0:
		failures.append("M does not move")
	tap(KEY_R)
	if ui.mode.selected != 1:
		failures.append("R does not rotate")
	tap(KEY_E)
	if ui.mode.selected != 2:
		failures.append("E does not engage Axis")
	tap(KEY_P)
	if ui.mode.selected != 5:
		failures.append("P does not engage Depth order")
	for lang in ["es", "en"]:
		ui.set_language(lang)
		await process_frame
		await process_frame
		var button = ui.tools_group.filter(func(b): return b.get_meta("mode") == 1)[0]
		if button.text != ("Rotar" if lang == "es" else "Rotate"):
			failures.append(lang + " rotate shortcut mismatch: " + button.text)
		if ui.ui_root.get_combined_minimum_size().x > 1120:
			failures.append(lang + " animation overflows: " + str(ui.ui_root.get_combined_minimum_size()))
		if not ui.brush_tip_menu_label(1).begins_with("Brocha redonda" if lang == "es" else "Round brush"):
			failures.append(lang + " brush tip text")
	print("READABLE_CONTROLS " + JSON.stringify({"failures": failures}))
	quit(int(not failures.is_empty()))
