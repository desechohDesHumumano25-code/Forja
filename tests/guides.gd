extends SceneTree

func _init():
	call_deferred("run")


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
	var tip = ui.tree_items[6].get_tooltip_text(0)
	assert(tip.contains("1 hijo directo · 2 en total · Escala 1×"))
	assert(ui.tree_items[8].get_text(0) == "Pie cercano")
	ui.all_branches(true)
	ui.toggle_bone_button(ui.tree_items[7], 0, 0, 1)
	ui.filter_bones("Muslo")
	assert(ui.tree_items[6].get_tooltip_text(0) == tip)
	ui.filter_bones("")
	ui.select_bone(8)
	ui.reparent_part(7)
	assert(ui.tree_items[6].get_tooltip_text(0).contains("2 hijos directos · 2 en total"))
	assert(ui.tree_items[7].get_child_count() == 0)
	ui.rig_action(1)
	assert(ui.tree_items[6].get_child_count() == 3)
	ui.remove_piece()
	assert(ui.tree_items[6].get_child_count() == 2)
	ui.undo(true)
	assert(ui.tree_items[6].get_child_count() == 3)
	m.set_size(200, 150)
	ui.zoom = 3
	ui.offset = Vector2(13, -20)
	assert(ui.canvas_center() == Vector2(313, 205))
	ui.zoom = 2
	ui.offset = Vector2(0, 0)
	assert(ui.canvas_center() == Vector2(200, 150))
	var png = m.render(0).get_data()
	ui.gizmo_eye.pressed.emit()
	assert(not ui.circle and not ui.axes and not ui.center_toggle.button_pressed)
	ui.gizmo_eye.pressed.emit()
	assert(ui.circle and ui.axes)
	ui.gizmo_buttons[0].button_pressed = false
	ui.toggle_gizmos()
	ui.toggle_gizmos()
	assert(not ui.circle and ui.axes)
	var key = InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	root.push_input(key)
	assert(not ui.center_toggle.button_pressed)
	key.ctrl_pressed = true
	root.push_input(key)
	assert(not ui.center_toggle.button_pressed)
	key.keycode = KEY_H
	key.ctrl_pressed = false
	root.push_input(key)
	assert(ui.grid_toggle.button_pressed and not ui.center_toggle.button_pressed)
	assert(not ui.grid_visible())
	ui.zoom = 3
	assert(ui.grid_visible())
	ui.toggle()
	assert(not ui.grid_visible())
	ui.toggle()
	ui.change_workspace(3)
	assert(not ui.grid_visible())
	ui.change_workspace(1)
	assert(ui.grid_toggle.button_pressed and not ui.center_toggle.button_pressed)
	assert(m.render(0).get_data() == png)
	print("PASS counts, filters, edit, undo, center, zoom, pan, gizmos, export")
	quit()
