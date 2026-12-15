extends SceneTree

func _init():
	call_deferred("run")


func shortcut(code):
	var event = InputEventKey.new()
	event.pressed = true
	event.ctrl_pressed = true
	event.keycode = code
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
	var m = ui.m
	for mask in range(1,16):
		ui.gizmo_buttons[0].button_pressed = bool(mask & 1)
		ui.gizmo_buttons[1].button_pressed = bool(mask & 2)
		ui.center_toggle.button_pressed = bool(mask & 4)
		ui.grid_toggle.button_pressed = bool(mask & 8)
		ui.gizmo_eye.pressed.emit()
		assert(not ui.circle and not ui.axes and not ui.center_toggle.button_pressed and not ui.grid_toggle.button_pressed)
		ui.gizmo_eye.pressed.emit()
		assert([ui.circle,ui.axes,ui.center_toggle.button_pressed,ui.grid_toggle.button_pressed] == [bool(mask & 1),bool(mask & 2),bool(mask & 4),bool(mask & 8)])
	ui.all_branches(true)
	ui.filter_bones("Torso")
	ui.all_links.pressed.emit()
	assert(m.unlocked.size() == m.images.size()-1)
	ui.toggle_bone_button(ui.tree_items[6],0,ui.BRANCH_BUTTON,1)
	assert(m.unlocked.has(6) and not m.unlocked.has(7) and not m.unlocked.has(8))
	ui.toggle_bone_button(ui.tree_items[1],0,ui.BRANCH_BUTTON,1)
	assert(m.unlocked.is_empty())
	ui.toggle_bone_button(ui.tree_items[8],0,ui.LINK_BUTTON,1)
	ui.all_links.pressed.emit()
	assert(m.unlocked.is_empty())
	ui.toggle_bone_button(ui.tree_items[6],0,ui.BRANCH_BUTTON,1)
	assert(m.unlocked.size() == 2 and m.unlocked.has(7) and m.unlocked.has(8))
	ui.select_bone(8)
	var before = m.p.frames[0].duplicate(true)
	ui.movement(1,0,0)
	assert(m.world(before,7).origin.is_equal_approx(m.world(m.p.frames[0],7).origin))
	assert((m.world(before,8).origin + Vector2.RIGHT).is_equal_approx(m.world(m.p.frames[0],8).origin))
	ui.all_links.pressed.emit()
	ui.filter_bones("")
	ui.bones.grab_focus()
	ui.select_bone(6)
	var n = m.images.size()
	shortcut(KEY_C)
	ui.select_bone(2)
	shortcut(KEY_V)
	assert(m.images.size() == n+1 and m.p.names[n] == m.p.names[6] + " copia")
	assert(m.images[n] != m.images[6] and m.images[n].get_data() == m.images[6].get_data())
	shortcut(KEY_V)
	assert(m.images.size() == n+2)
	ui.undo(true)
	assert(m.images.size() == n+1)
	ui.bones.grab_focus()
	ui.choose_piece(6)
	ui.choose_piece(7,true)
	shortcut(KEY_C)
	shortcut(KEY_V)
	assert(m.images.size() == n+3 and m.p.rig[n+2][0] == n+1)
	ui.undo(true)
	assert(m.images.size() == n+1)
	print("PASS 15 guide combinations, recursive links, Ctrl+C/V, multi, undo")
	quit()
