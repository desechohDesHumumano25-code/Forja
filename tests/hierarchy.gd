extends SceneTree

func _init(): call_deferred("run")

func press(code):
	var e = InputEventKey.new()
	e.keycode = code
	e.alt_pressed = true
	e.pressed = true
	root.push_input(e)

func run():
	if OS.get_environment("FORJA_TEST") != "1":
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await create_timer(.3).timeout
	ui.end_lesson()
	ui.reset_demo()
	var m = ui.m
	ui.all_branches(false)
	ui.select_bone(0)
	ui.bones.grab_focus()
	var original = m.render(0).get_data()
	var saved = m.p.order.duplicate()
	var after = ui.sibling(1)
	assert(after >= 0)
	press(KEY_DOWN)
	assert(ui.sibling(-1)==after and m.k==0)
	assert(m.p.order==saved and m.render(0).get_data()==original)
	press(KEY_RIGHT)
	assert(m.p.rig[0][0]==after and m.p.rig[12][0]==0)
	press(KEY_LEFT)
	assert(m.p.rig[0][0]==1)
	press(KEY_LEFT)
	assert(m.p.rig[0][0]==-1)
	m.p.names[1]="Torso"
	m.p.names[0]="Cabeza"
	ui.rebuild_ui()
	ui.bones.scroll_to_item(ui.tree_items[-1])
	await process_frame
	await process_frame
	ui.rig_source=0
	var data={"forja_bone":0}
	var pos=Vector2(132,ui.bones.get_item_area_rect(ui.tree_items[1]).get_center().y)
	assert(ui.rig_target(pos)==1)
	ui.rig_drop(pos,data)
	assert(m.p.rig[0][0]==1 and m.p.rig[12][0]==0)
	ui.rig_source=1
	pos=Vector2(132,ui.bones.get_item_area_rect(ui.tree_items[0]).get_center().y)
	assert(not ui.rig_can_drop(pos,{"forja_bone":1}))
	ui.undo(true)
	assert(m.p.rig[0][0]==-1)
	ui.undo(false)
	assert(m.p.rig[0][0]==1)
	print("PASS hierarchy, sibling order, nesting, promotion, wide drop, cycles, undo")
	quit()
