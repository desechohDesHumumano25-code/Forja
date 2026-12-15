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
	ui.blank()
	assert(ui.tree_items.size() == 1 and ui.root_mode and ui.parent_menu.item_count == 1)
	assert(ui.m.available_slots() == 64 and ui.timeline_ids.is_empty())
	var png = Image.create(3, 3, false, Image.FORMAT_RGBA8)
	png.fill(Color.RED)
	png.save_png("user://Pieza.png")
	ui.file_action("user://Pieza.png", "add")
	assert(ui.m.images.size() == 1 and ui.tree_items.size() == 2 and not ui.root_mode)
	assert(ui.m.p.names[0] == "Pieza" and ui.m.p.rig[0][1] == 40)
	ui.undo(true)
	assert(ui.tree_items.size() == 1 and ui.root_mode)
	ui.undo(false)
	assert(ui.tree_items.size() == 2)
	ui.blank()
	ui.m.p.names[0] = "Ancla"
	ui.m.add_png(png, "Sprite", 1, false)
	ui.m.p.names[0] = "Raíz"
	ui.rebuild_ui()
	assert(ui.tree_items.size() == 2 and ui.m.images.size() == 2)
	assert(ui.parent_menu.get_item_id(1) == 2)
	ui.toggle_bone_button(ui.tree_items[1], 0, 0, 1)
	ui.m.p.rig[1][0] = 0
	ui.rebuild_ui()
	assert(ui.tree_items.size() == 3)
	print("PASS single root, first PNG, undo, legacy helper")
	quit()
