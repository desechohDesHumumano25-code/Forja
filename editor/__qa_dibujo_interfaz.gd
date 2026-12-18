extends SceneTree

func _init():
	call_deferred("run")


func check(ok: bool, label: String, failures: Array):
	if not ok:
		failures.append(label)
	print(label," ",ok)


func keyboard(control,alt,shift,echo := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_F12
	e.pressed = true
	e.ctrl_pressed = control
	e.alt_pressed = alt
	e.shift_pressed = shift
	e.echo = echo
	return e


func run():
	root.size = Vector2i(1120,700)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await create_timer(.12).timeout
	ui.end_lesson()
	ui.blank()
	ui.change_workspace(2)
	await process_frame
	var failures := []
	var source: String = ui.m.save_json()
	for language in ["es","en"]:
		ui.set_language(language)
		await process_frame
		var minimum: Vector2 = ui.ui_root.get_combined_minimum_size()
		var area: Vector2 = ui.board.size
		check(minimum.x<=1120 and minimum.y<=700, language+" minimum "+str(minimum),failures)
		check(area.x>=780 and area.y>=290,language+" canvas "+str(area),failures)
		check(not ui.center_buttons.has("line"),language+" no separate Line button",failures)
		for button in [ui.center_buttons.move]:
			var line: Control = button
			check(line.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(root.size)).encloses(line.get_global_rect()), language+" button "+line.text,failures)
		for icon_button: Button in ui.drawing_tools_labels:
			check(icon_button.text.is_empty() and icon_button.icon.get_width() == 24
				and icon_button.custom_minimum_size.x >= 36 and not icon_button.accessibility_name.is_empty(),
				language+" prominent icon "+icon_button.accessibility_name,failures)
		check(ui.drawing_select_button.accessibility_name == ui.retouch_text("Selección", "Selection"),
			language+" selection accessible name",failures)
		check(ui.m.save_json()==source and ui.m.history.is_empty(),language+" layout is view-only",failures)
	ui.center_buttons.pan.pressed.emit()
	check(ui.drawing_cursor_kind() == "pan" and ui.center_buttons.pan.button_pressed, "hand button activates pan",failures)
	ui.set_center_tool("pixel")
	check(ui.drawing_select_button.theme_type_variation == "Primary" and not ui.center_buttons.pan.button_pressed,
		"select remains visibly active after the popup closes",failures)
	check(not ui.is_developer_shortcut(keyboard(false,false,false)) and not ui.is_developer_shortcut(keyboard(true,true,false)) and not ui.is_developer_shortcut(keyboard(true,true,true,true)), "wrong key combinations do not open developer panel",failures)
	root.push_input(keyboard(true,true,true))
	await process_frame
	var panel := ui.get_node_or_null("ForjaDeveloperPanel") as Window
	check(panel!=null and panel.visible,"exact shortcut opened the hidden panel",failures)
	check(ui.m.save_json()==source and ui.m.history.is_empty(),"opening panel leaves document untouched",failures)
	print("DRAW_LAYOUT ",JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
