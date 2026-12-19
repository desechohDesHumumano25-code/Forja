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
	var before = m.p.frames[0].duplicate(true)
	var candidate = 7
	var parent = int(m.p.rig[candidate][0])
	assert(parent >= 0)
	ui.select_bone(parent)
	var group = m.linked_depth_pieces(parent)
	assert(candidate in group)
	m.record()
	ui.edit_number(before[parent][3] + 3, "z")
	for i in m.images.size():
		assert(m.p.frames[0][i][3] == before[i][3] + (3 if i in group else 0))
		assert(m.p.frames[0][i].slice(0,3) == before[i].slice(0,3))
	ui.undo(true)
	assert(m.p.frames[0] == before)
	m.unlocked[candidate] = true
	group = m.linked_depth_pieces(parent)
	assert(candidate not in group)
	for i in m.images.size():
		if int(m.p.rig[i][0]) == candidate:
			assert(i not in group)
	ui.select_bone(parent)
	ui.select_mode(5)
	ui.movement(0, -1, 0)
	var d = m.p.frames[0][parent][3] - before[parent][3]
	assert(d > 0)
	for i in m.images.size():
		assert(m.p.frames[0][i][3] == before[i][3] + (d if i in group else 0))
	m.set_linked_depth(before, parent, before[parent][3], true)
	assert(m.p.frames[0] == before)
	m.set_linked_depth(before, parent, 999)
	for i in group:
		assert(m.p.frames[0][i][3] <= 999)
	print("PASS linked-depth: relative offsets, detached branch, numeric edit, nudge, undo, drag reset, limits")
	quit()
