extends SceneTree

func _init():
	call_deferred("run")


func run():
	if OS.get_environment("FORJA_TEST") != "1":
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await create_timer(.25).timeout
	ui.end_lesson()
	ui.reset_demo()
	var m = ui.m
	var exported = m.render(0).get_data()
	ui.toggle_bone_button(ui.tree_items[12], 0, 0, 1)
	var isolated = m.render(0, true).get_data()
	ui.toggle_bone_button(ui.tree_items[1], 0, 0, 1)
	assert(m.hidden_in_preview(0) and m.hidden_in_preview(8))
	assert(m.render(0, true).get_used_rect().size == Vector2i.ZERO)
	assert(m.hit(Vector2(40, 40)) == -1)
	assert(m.render(0).get_data() == exported)
	ui.toggle_bone_button(ui.tree_items[1], 0, 0, 1)
	assert(m.hidden_in_preview(12) and not m.hidden_in_preview(0))
	assert(m.render(0, true).get_data() == isolated)
	ui.all_branches(true)
	ui.tree_items[-1].collapsed = false
	ui.tree_items[1].collapsed = false
	ui.rig_split.split_offset = 400
	await process_frame
	await process_frame
	var pos = ui.bones.get_item_area_rect(ui.tree_items[0]).get_center()
	ui.rig_source = 0
	var data = {"forja_bone":0}
	assert(ui.rig_target(pos) == -1)
	assert(ui.rig_target(Vector2(70, pos.y)) == 0)
	assert(not ui.rig_can_drop(Vector2(70, pos.y), data))
	var poses = []
	for row in m.p.frames:
		poses.append(m.world(row, 0))
	ui.rig_drop(pos, data)
	assert(m.p.rig[0][0] == -1 and m.p.rig[12][0] == 0)
	for j in poses.size():
		assert(poses[j].is_equal_approx(m.world(m.p.frames[j], 0)))
	ui.undo(true)
	assert(m.p.rig[0][0] == 1)
	ui.all_branches(true)
	await process_frame
	ui.rig_source = 0
	var empty = Vector2(20, ui.bones.size.y - 6)
	assert(ui.bones.get_item_at_position(empty) == null)
	ui.rig_drop(empty, data)
	assert(m.p.rig[0][0] == -1)
	print("PASS branches, restore, export, drop, undo")
	quit()
