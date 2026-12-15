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
	ui.select_bone(8)
	var before = m.p.frames[0].duplicate(true)
	m.record()
	ui.movement(0, -1, 0)
	check(m, before, range(14), Vector2.UP)
	ui.undo(true)
	check(m, before, [], Vector2.ZERO)
	ui.toggle_bone_button(ui.tree_items[7], 0, ui.LINK_BUTTON, 1)
	ui.select_bone(8)
	ui.move_selection(before, Vector2(2, 1))
	ui.move_selection(before, Vector2(6, 3))
	check(m, before, [7, 8], Vector2(6, 3))
	var next = m.p.frames[0].duplicate(true)
	ui.select_bone(0)
	ui.movement(1, 0, 0)
	check(m, next, [0,1,2,3,4,5,6,9,10,11,12,13], Vector2.RIGHT)
	next = m.p.frames[0].duplicate(true)
	m.move_linked(next, [0, 7, 8], Vector2.DOWN)
	check(m, next, range(14), Vector2.DOWN)
	print("PASS links, nudge, undo, nested split, multiselect")
	quit()

func check(m, before, moved, delta):
	for i in m.images.size():
		var expected = m.world(before, i).origin + (delta if i in moved else Vector2.ZERO)
		assert(expected.distance_to(m.world(m.p.frames[0], i).origin) < .0001)
