extends SceneTree
func _init():
	call_deferred("run")
func worlds(m) -> Array:
	var result := []
	for i in m.images.size():
		result.append(m.world(m.p.frames[0],i).origin)
	return result
func verify(m, before: Array, moved: Array, shift: Vector2):
	for i in m.images.size():
		assert(m.world(m.p.frames[0],i).origin.distance_to(before[i]+(shift if i in moved else Vector2.ZERO)) < .0001)
func run():
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.reset_demo()
	ui.change_workspace(0)
	await process_frame
	var m = ui.m
	ui.select_bone(8)
	var before := worlds(m)
	var row = m.p.frames[0].duplicate(true)
	var delta := Vector2(3,1)
	m.record()
	ui.move_selection(row,delta)
	verify(m,before,range(14),delta)
	ui.undo(true)
	verify(m,before,[],Vector2.ZERO)
	ui.toggle_bone_button(ui.tree_items[7],0,ui.LINK_BUTTON,1)
	ui.select_bone(8)
	before = worlds(m)
	row = m.p.frames[0].duplicate(true)
	ui.move_selection(row,delta)
	verify(m,before,[7,8],delta)
	ui.select_bone(0)
	before = worlds(m)
	row = m.p.frames[0].duplicate(true)
	ui.move_selection(row,delta)
	verify(m,before,[0,1,2,3,4,5,6,9,10,11,12,13],delta)
	print("PASS Retoque: hijo enlazado mueve el grupo, rama separada independiente, undo")
	quit()
