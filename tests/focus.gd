extends SceneTree

func _init():
	call_deferred("run")

func click(pos):
	var event = InputEventMouseButton.new()
	event.position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func key(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func run():
	if OS.get_environment("FORJA_TEST") != "1":
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await create_timer(.2).timeout
	ui.end_lesson()
	ui.reset_demo()
	ui.all_branches(false)
	ui.bones.scroll_to_item(ui.tree_items[-1])
	await process_frame
	await process_frame
	var frames = ui.m.p.frames.duplicate(true)
	var origin = ui.m.p.origin.duplicate()
	click(ui.bones.global_position + ui.bones.get_item_area_rect(ui.tree_items[1]).get_center())
	assert(ui.bones.has_focus() and ui.m.k == 1)
	key(KEY_DOWN)
	assert(ui.m.k == 0)
	key(KEY_UP)
	assert(ui.m.k == 1)
	key(KEY_ENTER)
	assert(ui.tree_items[1].collapsed and ui.bones.has_focus())
	var held = InputEventKey.new()
	held.keycode = KEY_ENTER
	held.pressed = true
	held.echo = true
	root.push_input(held)
	assert(ui.tree_items[1].collapsed)
	key(KEY_ENTER)
	assert(not ui.tree_items[1].collapsed and ui.m.k == 1)
	key(KEY_KP_ENTER)
	assert(ui.tree_items[1].collapsed)
	key(KEY_KP_ENTER)
	assert(not ui.tree_items[1].collapsed)
	key(KEY_LEFT)
	assert(ui.tree_items[1].collapsed)
	key(KEY_RIGHT)
	assert(not ui.tree_items[1].collapsed)
	for n in 20:
		key(KEY_UP)
		assert(ui.bones.has_focus())
	assert(ui.root_mode)
	key(KEY_LEFT)
	key(KEY_LEFT)
	assert(ui.bones.has_focus() and ui.tree_items[-1].collapsed)
	key(KEY_RIGHT)
	for n in 20:
		key(KEY_DOWN)
		assert(ui.bones.has_focus())
	assert(ui.m.k == ui.timeline_ids.back())
	key(KEY_ENTER)
	assert(ui.bones.has_focus() and ui.m.k == ui.timeline_ids.back())
	key(KEY_RIGHT)
	assert(ui.bones.has_focus() and ui.m.k == ui.timeline_ids.back())
	ui.filter_bones("Penacho")
	key(KEY_UP)
	key(KEY_DOWN)
	assert(ui.bones.has_focus() and ui.m.k == 1)
	ui.filter_bones("")
	ui.tree_filter.grab_focus()
	key(KEY_DOWN)
	ui.tree_filter.release_focus()
	key(KEY_RIGHT)
	assert(ui.m.p.frames == frames and ui.m.p.origin == origin)
	click(ui.board.global_position + Vector2(10, 10))
	assert(ui.board.has_focus())
	ui.select_bone(-1)
	key(KEY_RIGHT)
	assert(ui.m.p.origin[0] == origin[0]+1)
	click(ui.track_scroll.global_position + Vector2(90, 10))
	key(KEY_RIGHT)
	assert(ui.m.p.origin[0] == origin[0]+1)
	print("PASS Enter, repeat, numpad, focus, navigation, collapse, expand, nudge, timeline")
	quit()
