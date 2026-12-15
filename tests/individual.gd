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
	ui.all_branches(false)
	ui.bones.scroll_to_item(ui.tree_items[-1])
	await process_frame
	await process_frame
	for i in m.images.size():
		var item = ui.tree_items[i]
		assert((item.get_button_by_id(0, ui.LINK_BUTTON) >= 0) == (m.p.rig[i][0] >= 0))
	# Press the actual button on the plume, a leaf.
	var pos = ui.bones.get_item_area_rect(ui.tree_items[12]).get_center()
	for x in int(ui.bones.size.x):
		pos.x = x
		if ui.bones.get_button_id_at_position(pos) == ui.LINK_BUTTON:
			break
	assert(ui.bones.get_button_id_at_position(pos) == ui.LINK_BUTTON)
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = ui.bones.global_position + pos + Vector2(5, 0)
	if DisplayServer.get_name() == "headless":
		ui.bones.button_clicked.emit(ui.tree_items[12], 0, ui.LINK_BUTTON, MOUSE_BUTTON_LEFT)
	else:
		Input.warp_mouse(event.position)
		await create_timer(.15).timeout
		var motion = InputEventMouseMotion.new()
		motion.position = event.position
		root.push_input(motion,true)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		event.pressed = true
		root.push_input(event, true)
		await process_frame
		event.button_mask = 0
		event.pressed = false
		root.push_input(event, true)
		await process_frame
	assert(m.unlocked.has(12))
	var before = m.p.frames[0].duplicate(true)
	ui.select_bone(12)
	ui.movement(2, 0, 0)
	verify(m, before, [12])
	ui.toggle_bone_button(ui.tree_items[12], 0, ui.LINK_BUTTON, 1)
	ui.toggle_bone_button(ui.tree_items[0], 0, ui.LINK_BUTTON, 1)
	before = m.p.frames[0].duplicate(true)
	ui.select_bone(0)
	ui.movement(2, 0, 0)
	verify(m, before, [0, 12])
	ui.toggle_bone_button(ui.tree_items[0], 0, ui.LINK_BUTTON, 1)
	before = m.p.frames[0].duplicate(true)
	ui.movement(2, 0, 0)
	verify(m, before, range(14))
	var image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	m.add_png(image, "Extra", 1, false)
	ui.rebuild_ui()
	ui.select_bone(14)
	ui.reparent_part(2)
	assert(ui.tree_items[14].get_button_by_id(0, ui.LINK_BUTTON) >= 0)
	ui.toggle_bone_button(ui.tree_items[14], 0, ui.LINK_BUTTON, 1)
	before = m.p.frames[0].duplicate(true)
	ui.movement(2, 0, 0)
	verify(m, before, [14])
	ui.reparent_part(0)
	assert(not m.unlocked.has(14))
	assert(ui.tree_items[14].get_button_by_id(0, ui.LINK_BUTTON) == -1)
	print("PASS individual links, click, siblings, subtree, reconnect, new PNG, reparent")
	quit()


func verify(m, before, moved):
	for i in m.images.size():
		var expected = m.world(before, i).origin + (Vector2(2, 0) if i in moved else Vector2.ZERO)
		assert(expected.distance_to(m.world(m.p.frames[0], i).origin) < .0001)
