extends SceneTree
func _init(): call_deferred("run")

func press(at: Vector2, down: bool):
	var e := InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	e.pressed=down
	root.push_input(e,true)

func motion(from: Vector2, to: Vector2):
	var e := InputEventMouseMotion.new()
	e.position=to
	e.global_position=to
	e.relative=to-from
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func at(ui, pos: Vector2) -> Vector2:
	return ui.board.get_global_transform_with_canvas() * (ui.offset+pos*ui.zoom)

func visible_matches(ui, pos: Vector2) -> bool:
	if not ui.playing or ui.experimental_light_frame!=ui.m.f or ui.experimental_light_preview==null:
		return false
	var expected: Image = ui.m.experimental_light_preview_frame(ui.m.f,pos,ui.experimental_light_options)
	var actual: Image = ui.experimental_light_preview.get_image()
	return expected.get_data()==actual.get_data() and actual.get_data()!=ui.m.render(ui.m.f).get_data()

func run():
	root.size=Vector2i(1320,850)
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	for j in 12: await process_frame
	ui.change_workspace(1)
	await process_frame
	var doc: String = ui.m.save_json()
	var m=ui.m
	var baked: Array[PackedByteArray] = []
	for j in m.n(): baked.append(m.render(j).get_data())
	ui.toggle()
	var from := at(ui,ui.experimental_light_canvas_sun())
	var one := at(ui,Vector2(84,51))
	var two := at(ui,Vector2(11,61))
	press(from,true)
	motion(from,one)
	await process_frame
	assert(visible_matches(ui,Vector2(84,51)) and not ui.experimental_light_visible())
	await create_timer(0.24).timeout
	motion(one,two)
	press(two,false)
	await process_frame
	assert(visible_matches(ui,Vector2(11,61)) and not ui.experimental_light_visible())
	var frames := {}
	var end := Time.get_ticks_msec()+1400
	var slowest := 0
	while Time.get_ticks_msec()<end and frames.size()<m.n():
		await process_frame
		if ui.experimental_light_frame==m.f and not frames.has(m.f):
			var t := Time.get_ticks_usec()
			assert(visible_matches(ui,Vector2(11,61)))
			slowest = maxi(slowest,Time.get_ticks_usec()-t)
			frames[m.f]=true
	assert(frames.size()==m.n())
	assert(m.save_json()==doc)
	for j in m.n(): assert(m.render(j).get_data()==baked[j])
	ui.open_experimental_light()
	assert(ui.playing)
	ui.experimental_light_set_position(Vector2(86,48))
	await process_frame
	assert(visible_matches(ui,Vector2(86,48)))
	ui.experimental_light_apply({"whole_cycle":true})
	assert(not ui.playing and m.save_json()!=doc and m.history.size()==1)
	for j in m.n(): assert(m.experimental_light_saved_position(j)==Vector2(86,48))
	print("PASS started from playback, two drags, all ",frames.size()," frames lit, export untouched until Apply; reference peak ",slowest," us")
	quit()
