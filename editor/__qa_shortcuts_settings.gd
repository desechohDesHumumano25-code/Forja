extends SceneTree
## Use FORJA_DRAW_TEST=1 and temporary XDG directories; writes user://shortcuts.cfg.
var failures: Array[String] = []
var passed := 0
var app_ui: Control

func _init():
	run.call_deferred()

func check(ok: bool, label: String):
	if ok:
		passed += 1
		print("KEYMAP_PASS ", label)
	else:
		failures.append(label)
		printerr("KEYMAP_FAIL ", label)

func key(code: Key, mask := 0, repeat := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	e.echo = repeat
	e.ctrl_pressed = (mask & KEY_MASK_CTRL) != 0
	e.shift_pressed = (mask & KEY_MASK_SHIFT) != 0
	e.alt_pressed = (mask & KEY_MASK_ALT) != 0
	root.push_input(e)
	e.pressed = false
	e.echo = false
	root.push_input(e)

func open_app() -> Control:
	var next: Control = load("res://main.tscn").instantiate()
	root.add_child(next)
	await process_frame
	await process_frame
	if next.tutorial_step >= 0:
		next.end_lesson()
	next.change_workspace(1)
	next.board.grab_focus()
	return next

func run():
	if OS.get_environment("FORJA_DRAW_TEST") != "1" or FileAccess.file_exists("user://shortcuts.cfg"):
		printerr("Use a new XDG profile and FORJA_DRAW_TEST=1")
		quit(2)
		return
	root.size = Vector2i(1320,850)
	app_ui = await open_app()
	var binds = app_ui.key_bindings
	check(binds.binding("rotate") == KEY_R and binds.binding("pivot") == KEY_E and binds.binding("depth") == KEY_P, "default settings store R rotate, E axis, P depth")
	var baseline: String = app_ui.m.save_json()
	var changes: int = app_ui.m.history.size()
	key(KEY_R)
	check(app_ui.mode.selected == 1, "R selects rotate through viewport")
	key(KEY_E)
	check(app_ui.mode.selected == 2, "E selects axis/pivot through viewport")
	key(KEY_E,0,true)
	check(app_ui.mode.selected == 2 and baseline == app_ui.m.save_json() and changes == app_ui.m.history.size(), "E no longer performs or repeats a +1-degree edit")
	key(KEY_P)
	check(app_ui.mode.selected == 5, "P selects depth, not axis")
	check(binds.conflict("rotate",KEY_P) != "" and not binds.set_binding("rotate",KEY_P) and binds.binding("rotate") == KEY_R, "rebinding to another action is rejected without replacing the prior value")
	var secret := KEY_F12 | KEY_MASK_CTRL | KEY_MASK_ALT | KEY_MASK_SHIFT
	check(not binds.set_binding("rotate",KEY_ESCAPE) and not binds.set_binding("rotate",secret), "Escape and private developer chord are reserved")
	check(binds.set_binding("rotate",KEY_F11), "free binding can be reassigned")
	app_ui.refresh_shortcuts()
	check("F11" in app_ui.shortcut_label("rotate"), "descriptive shortcut reflects rebinding")
	key(KEY_P)
	key(KEY_R)
	check(app_ui.mode.selected == 5, "old R stops dispatching after remap")
	key(KEY_F11)
	check(app_ui.mode.selected == 1, "new shortcut dispatches through viewport")
	var text := LineEdit.new()
	app_ui.add_child(text)
	text.grab_focus()
	app_ui.select_mode(5)
	key(KEY_F11)
	check(app_ui.mode.selected == 5 and text.has_focus(), "typing fields retain focus and bypass tool remaps")
	text.queue_free()
	app_ui.queue_free()
	await process_frame
	app_ui = await open_app()
	check(app_ui.key_bindings.binding("rotate") == KEY_F11 and "F11" in app_ui.shortcut_label("rotate"), "new editor reloads persisted keymap")
	key(KEY_P)
	key(KEY_F11)
	check(app_ui.mode.selected == 1, "persisted remap works after reopening editor")
	check(app_ui.key_bindings.reset_all(), "restore defaults clears the custom mapping")
	app_ui.refresh_shortcuts()
	key(KEY_P)
	key(KEY_R)
	check(app_ui.mode.selected == 1 and app_ui.key_bindings.binding("rotate") == KEY_R, "restored default action dispatches immediately")
	print("KEYMAP_RESULT ", JSON.stringify({"failures":failures,"passed":passed}))
	quit(0 if failures.is_empty() else 1)
