extends SceneTree

func _init():
	call_deferred("run")

func run():
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	ui.reset_demo()
	ui.change_workspace(0)
	var m = ui.m
	m.f = 0
	m.p.frames[0][4][0] += .37
	m.p.frames[0][4][1] += .61
	m.p.frames[0][4][2] = 0.0
	m.p.frames[2] = m.p.frames[0].duplicate(true)
	ui.update_view(true)
	var baseline: PackedByteArray = ui.board_texture.get_image().get_data()
	var authored: String = m.save_json()
	ui.change_workspace(1)
	ui.baked.set_pressed_no_signal(false)
	ui.checks.effects.set_pressed_no_signal(false)
	ui.update_view(false)
	assert(m.f == 0 and not ui.continuous())
	assert(ui.board_texture.get_image().get_data() == baseline and m.save_json() == authored)
	ui.toggle()
	assert(ui.playing and ui.continuous())
	ui.toggle()
	assert(not ui.playing and not ui.continuous())
	ui.step_frame(1)
	assert(m.f == 1 and ui.continuous())
	ui.step_frame(1)
	assert(m.f == 2 and not ui.continuous() and ui.board_texture.get_image().get_data() == baseline)
	ui.step_frame(-2)
	assert(m.f == 0 and not ui.continuous())
	ui.change_workspace(2)
	assert(ui.board_texture.get_image().get_data() == baseline and m.save_json() == authored)
	print("PASS F1 en pausa idéntico en Retoque/Animación/Dibujo; poses intactas; reproducción y F2 siguen continuos")
	quit()
