extends "res://__qa_dock_hold.gd"

# The Windows driver performs these gestures outside Godot's input pipeline.
# Use the actual window origin independently of the docking implementation.
func screen_point(control, local):
	return Vector2(control.get_window().position) + control.get_screen_transform() * local


func cmd(action, point):
	print("MOUSE ", action, " ", roundi(point.x), " ", roundi(point.y))
	await wait_ms(240)

func gap(ui, i):
	if i == 0: return ui.bones.get_global_rect().get_center()+Vector2(11, 49)
	var box = ui.docks()[i].get_global_rect()
	for y in range(9, int(box.size.y)-6, 4):
		for x in range(int(box.size.x/2), int(box.size.x)-6, 4):
			var p = box.position+Vector2(x, y)
			if ui.dock_clear_space(ui.docks()[i], p) and not caption(ui, i).get_global_rect().has_point(p):
				return p
	return Vector2.ZERO

var short_events: Array[int] = []

func record_button(e):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var now := Time.get_ticks_msec()
		short_events.append(now if e.pressed else -now)
		print("ROOT ", e.pressed, " ", e.position, " ms=", now)


func run():
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless" or OS.get_environment("FORJA_DRAW_TEST") != "1":
		printerr("Use tests/dock_windows.ps1 with an interactive Windows desktop.")
		quit(2)
		return
	Engine.max_fps = 90
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await wait_ms(400)
	ui.end_lesson()
	ui.blank()
	ui.set_language("es")
	ui.change_workspace(1)
	root.always_on_top = true
	root.grab_focus()
	await wait_ms(900)
	root.always_on_top = false
	await wait_ms(250)
	ui.ensure_dock_preview()
	ui.dock_preview.attach_requested.connect(on_attach)
	root.focus_exited.connect(func():print("FOCUS OUT active=", ui.dock_preview.active, " left=", DisplayServer.mouse_get_button_state()))
	root.window_input.connect(record_button)
	var doc = ui.m.save_json()
	var frames = ui.m.p.frames.duplicate(true)
	var hist = ui.m.history.duplicate(true)
	var future = ui.m.future.duplicate(true)
	var baseline = layout(ui)
	print("ORIGIN ", root.position, " ui=", ui.get_screen_transform(), " root=", root.get_screen_transform()); print("SCREEN ", DisplayServer.screen_get_size(), " dpi=", DisplayServer.screen_get_dpi(), " root=", root.get_screen_transform(), " size=", root.size)
	for i in 3:
		var dock = ui.docks()[i]
		var parent = dock.get_parent()
		var slot = dock.get_index()
		var rect = dock.get_global_rect()
		var p = gap(ui, i)
		print("TEST ", i, " rect=", rect, " gap=", p)
		if p == Vector2.ZERO or not ui.dock_clear_space(dock, p):
			quit(3)
			return
		var start = screen_point(ui, p)
		# Wait for a real down/up pair, then outlast the hold and double-click intervals.
		short_events.clear()
		await cmd("short", start)
		var deadline := Time.get_ticks_msec() + 2000
		while short_events.size() < 2 and Time.get_ticks_msec() < deadline:
			await process_frame
		await wait_ms(700)
		var pair := short_events.size() == 2 and short_events[0] > 0 and short_events[1] < 0
		var elapsed := -short_events[1] - short_events[0] if pair else -1
		print("SHORT ", HEADINGS[i], " received_ms=", elapsed)
		var ok: bool = pair and elapsed >= 0 and elapsed < 650 and inactive(ui) and not floating(ui, i)
		check(ok, "short " + HEADINGS[i])
		if not ok:
			quit(9)
			return
		await cmd("down", start)
		await wait_ms(620)
		print("HELD ", i, " active=", active(ui), " mask=", DisplayServer.mouse_get_button_state(), " poll=", ui.dock_system_poll)
		if not floating(ui, i):
			printerr("Hold failed ", HEADINGS[i])
			quit(4)
			return
		var w = ui.dock_windows[i].window
		print("WINDOW ", w.position, " transform=", w.get_screen_transform(), " target=", ui.dock_snap_rects(i)[0])
		w.window_input.connect(func(e):
			if e is InputEventMouseButton: print("FLOAT ", e.pressed, " ", e.position, " mask=", DisplayServer.mouse_get_button_state()))
		check(not w.is_embedded() and active(ui) and ui.dock_preview.visible and ui.dock_preview._outline.has_area(), "native + outline")
		var away = p
		if i == 0: away.x = rect.end.x+25
		if i == 1: away.x = rect.position.x-25
		if i == 2: away.y = rect.position.y-25
		await cmd("move", screen_point(ui, away))
		await cmd("up", screen_point(ui, away))
		check(floating(ui, i) and inactive(ui) and emitted.count(i) == 0, "release outside "+HEADINGS[i])
		if not floating(ui, i) or not inactive(ui):
			quit(5)
			return
		var h = ui.dock_windows[i].grab_handle
		var press = screen_point(h, h.size / 2)
		print("HEADER ", press, " window=", w.position)
		await cmd("down", press)
		print("DRAG ", active(ui), " grab=", ui.dock_grab)
		var dest = screen_point(ui, rect.get_center())
		await cmd("move", dest)
		check(active(ui) and ui.dock_preview.over_target, "snap "+HEADINGS[i])
		print("SNAP ", ui.dock_preview.over_target, " window=", w.position)
		await cmd("up", dest)
		check(not floating(ui, i) and inactive(ui) and emitted.count(i) == 1 and dock.get_parent() == parent and dock.get_index() == slot and dock.get_global_rect() == rect and layout(ui) == baseline, "return "+str(i))
		if floating(ui, i):
			quit(6)
			return
		root.grab_focus()
		await wait_ms(240)
		# Use a different blank point, independent of the floating title and handle.
		var other = rect.position + Vector2(4, rect.size.y * 0.65)
		if i == 0:
			var tree: Rect2 = ui.bones.get_global_rect()
			other = tree.position + Vector2(tree.size.x * 0.65, 12)
		if i == 2:
			other = rect.position + Vector2(rect.size.x * 0.7, 3)
		var local = other - rect.position
		check(ui.dock_clear_space(dock, other), "second gap " + HEADINGS[i])
		await cmd("down", screen_point(ui, other))
		var shift = [Vector2(335, 0), Vector2(-335, 0), Vector2(0, -270)][i]
		var moved = screen_point(ui, other + shift)
		await cmd("move", moved)
		check(floating(ui, i) and active(ui), "drag from body " + HEADINGS[i])
		await cmd("up", moved)
		if not floating(ui, i):
			quit(10)
			return
		var body = screen_point(dock, local)
		check(body.distance_to(moved) < 12, "pointer stays on panel " + HEADINGS[i])
		await cmd("down", body)
		await cmd("move", dest)
		await cmd("up", dest)
		check(not floating(ui, i) and emitted.count(i) == 2 and layout(ui) == baseline, "body return " + HEADINGS[i])
		if floating(ui, i):
			quit(11)
			return
		root.grab_focus()
		await wait_ms(240)
		for action in ["button", "close"]:
			await cmd("down", start)
			await wait_ms(640)
			await cmd("up", start)
			if not floating(ui, i):
				quit(7)
				return
			w = ui.dock_windows[i].window
			var b = ui.dock_windows[i].dock_action
			var pt = screen_point(b, b.size / 2)
			if action == "close":
				pt = Vector2(w.position)+Vector2(w.size.x-20,-14)
			await cmd("click", pt)
			await wait_ms(220)
			check(not floating(ui, i) and dock.get_global_rect() == rect and layout(ui) == baseline and emitted.count(i) == 2, action+" "+str(i))
			if floating(ui, i):
				quit(8)
				return
			root.grab_focus()
			await wait_ms(160)
	var field = screen_point(ui.tree_filter, ui.tree_filter.size / 2)
	await cmd("down", field)
	await wait_ms(650)
	await cmd("up", field)
	check(ui.tree_filter.has_focus() and ui.dock_windows.is_empty(), "filter")
	check(frames == ui.m.p.frames and doc == ui.m.save_json() and hist == ui.m.history and future == ui.m.future, "document")
	check(emitted == [0, 0, 1, 1, 2, 2], "single return per panel")
	print("DOCK_WINDOWS ", "PASS" if failures.is_empty() else "FAIL", " checks=", passed, " signals=", emitted)
	quit(int(not failures.is_empty()))
