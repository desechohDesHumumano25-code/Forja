extends SceneTree


func _init():
	call_deferred("run")


func run():
	if (
		OS.get_environment("FORJA_TEST") != "1"
		or OS.get_environment("XDG_DATA_HOME").is_empty()
		or OS.get_name() != "Linux"
	):
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for j in 6:
		await process_frame
	root.size = Vector2i(1120, 700)
	for j in 4:
		await process_frame
	print("minimum ", ui.ui_root.get_combined_minimum_size())
	ui.end_lesson()
	await process_frame
	var m = ui.m
	assert(m.images.size() == 14 and m.n() == 8 and m.p.fps == 10)
	FileAccess.open("user://Chispa.json", FileAccess.WRITE).store_string(JSON.stringify(m.p, "  "))
	ui.select_bone(1)
	var head = m.p.names.find("Cabeza")
	var original = m.world(m.p.frames[m.f], head)
	ui.toggle_bone_button(ui.tree_items[1], 0, 1, 1)
	ui.movement(0, 0, 35)
	ui.movement(4, 2, 0)
	assert(original.is_equal_approx(m.world(m.p.frames[m.f], head)))
	ui.toggle_bone_button(ui.tree_items[1], 0, 0, 1)
	assert(m.render(0, true).get_data() != m.render(0).get_data())
	ui.toggle_bone_button(ui.tree_items[1], 0, 0, 1)
	ui.select_bone(-1)
	var x = m.p.origin[0]
	var key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_RIGHT
	ui._input(key)
	assert(m.p.origin[0] == x + 1)
	key.ctrl_pressed = true
	key.keycode = KEY_Z
	ui._input(key)
	assert(m.p.origin[0] == x)
	key.keycode = KEY_Y
	ui._input(key)
	assert(m.p.origin[0] == x + 1)
	ui.select_bone(head)
	ui.change(125, "scale")
	assert(m.scale_of(head) == 1.25)
	var click = InputEventMouseButton.new()
	click.button_index = 1
	click.pressed = true
	click.position = ui.offset + ui.current().origin * ui.zoom
	var pos = ui.current().origin
	ui.canvas_input(click)
	var motion = InputEventMouseMotion.new()
	motion.button_mask = 1
	motion.position = click.position + Vector2.RIGHT * ui.zoom * 3
	ui.canvas_input(motion)
	assert(ui.current().origin.is_equal_approx(pos + Vector2.RIGHT * 3))
	click.pressed = false
	ui.canvas_input(click)
	click.position = Vector2(181, 5)
	click.pressed = true
	ui.track_input(click)
	motion.position = Vector2(181 + 5 * ui.col_width(), 5)
	ui.track_input(motion)
	assert(m.f == 5)
	var plan = m.parse_poses("F6: Cabeza | X:0.5 | Y:-1 | Giro:-3\nTorso | Z:20")
	assert(plan.has("keys"))
	m.apply_keys(plan["keys"])
	assert(m.p.frames[5][head][0] == 0.5)
	assert(m.layers(m.p.frames[5])[-1] == 1)
	m.paint(1, 1, Color.RED)
	assert(m.render(5).get_pixel(1, 1) == Color.RED)
	m.p.seams = true
	m.resize()
	assert(m.n() == 40 and m.p.fps == 40)
	var path = ProjectSettings.globalize_path("user://test.json")
	ui.file_action(path, "save")
	m.p.name = "unsaved"
	ui.reload_project()
	assert(ui.m.p.name != "unsaved" and ui.m.p.paint.has("25"))
	ui.blank()
	assert(ui.m.images.size() == 1)
	ui.reset_demo()
	assert(ui.m.images.size() == 14)
	ui.toggle_all()
	assert(ui.m.hidden.size() == 14)
	assert(ui.m.render(0, true).get_used_rect().size == Vector2i.ZERO)
	ui.toggle_all()
	assert(ui.m.hidden.is_empty())
	ui.select_bone(0)
	ui.switch_parts()
	for j in 4:
		await process_frame
	assert(ui.ui_root.get_combined_minimum_size().x <= 1120)
	var art = ui.parts_canvas
	var tap = InputEventMouseButton.new()
	tap.pressed = true
	tap.button_index = 1
	tap.position = art.origin + Vector2(.5, .5) * art.factor
	art.ink = Color.RED
	art._gui_input(tap)
	assert(ui.m.images[0].get_pixel(0, 0) == Color.RED)
	ui.undo(true)
	assert(ui.m.images[0].get_pixel(0, 0) != Color.RED)
	ui.undo(false)
	assert(ui.m.images[0].get_pixel(0, 0) == Color.RED)
	var base = ui.m.p.rig[0][1]
	ui.movement(2, 0, 0)
	assert(is_equal_approx(ui.m.p.rig[0][1], base + 2.))
	ui.switch_parts()
	ui.begin_review("export")
	for j in 4:
		await process_frame
	assert(ui.tiles.size() == 8)
	ui.pick_frame(2)
	var zoomed = ui.review_canvas
	tap.position = zoomed.origin + Vector2(1.5, 1.5) * zoomed.factor
	zoomed.ink = Color.BLUE
	zoomed._gui_input(tap)
	assert(ui.review_model.render(2).get_pixel(1, 1) == Color.BLUE)
	ui.review_undo(true)
	assert(ui.review_model.render(2).get_pixel(1, 1) != Color.BLUE)
	ui.review_undo(false)
	assert(ui.review_model.render(2).get_pixel(1, 1) == Color.BLUE)
	ui.cancel_review()
	assert(ui.m.p.paint.is_empty())
	ui.m.resize()
	ui.begin_review("store")
	for j in 4:
		await process_frame
	assert(ui.tiles.size() == 40)
	assert(ui.review_panel.get_combined_minimum_size().x <= 1120)
	ui.pick_frame(39)
	zoomed.ink = Color.GREEN
	tap.position = zoomed.origin + Vector2(1.5, 1.5) * zoomed.factor
	zoomed._gui_input(tap)
	ui.accept_review()
	assert(ui.m.render(39).get_pixel(1, 1) == Color.GREEN)
	assert(ui.m.render(38).get_pixel(1, 1) != Color.GREEN)
	assert(ui.m.p.clips[0].paint.has("39"))
	var out = ProjectSettings.globalize_path("user://sheet")
	assert(ui.m.pack(out))
	var img = Image.load_from_file(out + "/" + ui.m.export_prefix() + "_hoja_nativa.png")
	assert(img.get_pixel(39 * 80 + 1, 1) == Color.GREEN)
	ui.reset_demo()
	ui.length_field.value = 120
	ui.request_length()
	assert(ui.m.n() == 120 and ui.m.p.fps == 10)
	ui.change(40, "fps")
	ui.change(false, "loop")
	var long_model = ui.m
	assert(long_model.apply_keys([{"frame": 1, "bone": 0, "x": 0}, {"frame": 5, "bone": 0, "x": 12}]))
	for index in 5:
		assert(long_model.p.frames[index][0][0] == index * 3)
		assert(bool(long_model.p.keys[index][0]) == (index == 0 or index == 4))
	assert(long_model.p.frames[119][0][0] == 12)
	ui.time_zoom.value = 48
	ui.m.f = 0
	ui.toggle()
	ui.advance_clock(ui.frame_tick + 2500000)
	assert(ui.m.f == 100 and ui.time_scroll.value > 0)
	ui.advance_clock(ui.frame_tick + 3000000)
	assert(ui.m.f == 119 and not ui.playing)
	ui.fit_time()
	assert(ui.time_scroll.value == 0)
	ui.time_zoom.value = 20
	ui.time_scroll.value = 180
	tap.position = Vector2(180 + 19 * 20 + 5, 5)
	tap.double_click = true
	ui.track_input(tap)
	assert(ui.m.n() == 200 and ui.m.f == 199 and ui.m.p.fps == 40)
	var more = ui.m.parse_poses("F600: Cabeza | X:20")
	assert(ui.m.apply_keys(more["keys"]))
	assert(ui.m.n() == 600)
	ui.file_action(path, "save")
	ui.file_action(path, "open")
	assert(ui.m.n() == 600 and ui.m.p.fps == 40)
	assert(ui.m.p.keys[4][0] and ui.m.p.keys[599][0])
	ui.begin_review("store")
	assert(ui.tiles.size() == 600)
	await process_frame
	ui.cancel_review()
	ui.reset_demo()
	ui.select_bone(0)
	ui.m.pose()[0] = 8
	ui.m.mark(0)
	ui.show_library(true)
	ui.use_template(3)
	ui.clip_name.text = "Correr con carga"
	ui.clip_id.value = 71
	ui.clip_count.value = 36
	ui.clip_rate.value = 24
	ui.submit_clip()
	assert(ui.m.n() == 36 and ui.m.p.fps == 24 and ui.m.p.number == 71)
	assert(ui.m.p.clips.size() == 3 and ui.m.p.frames[0][0][0] == 8)
	assert(not ui.m.p.loop and ui.m.p.paint.is_empty())
	ui.m.f = 4
	ui.m.paint(1, 1, Color.BLUE)
	ui.m.pose()[0] = 15
	ui.m.mark(0)
	ui.show_library()
	ui.start_clip("copy")
	ui.clip_name.text = "Reposo"
	ui.submit_clip()
	assert(ui.library_panel.visible and not ui.clip_status.text.is_empty())
	ui.clip_name.text = "Variante"
	ui.clip_id.value = 1
	ui.submit_clip()
	assert(ui.library_panel.visible and ui.m.p.clips.size() == 3)
	ui.clip_id.value = 80
	ui.submit_clip()
	assert(ui.m.p.number == 80 and ui.m.p.paint.has("4"))
	ui.m.f = 4
	ui.m.paint(1, 1, Color.RED)
	ui.show_library()
	ui.clip_id.value = 7
	ui.clip_name.text = "Correr al río"
	ui.submit_clip()
	assert(ui.m.p.number == 7 and ui.m.index_of_number(80) == -1)
	assert(ui.m.active_index() == 2 and ui.m.p.clips.size() == 4)
	ui.m.switch_cycle(ui.m.index_of_number(71))
	assert(ui.m.render(4).get_pixel(1, 1) == Color.BLUE)
	ui.file_action(path, "save")
	ui.file_action(path, "open")
	assert(ui.m.p.number == 71 and ui.m.p.clips.size() == 4)
	assert(ui.m.pack(out))
	var meta = JSON.parse_string(FileAccess.get_file_as_string(out + "/71_Correr_con_carga_godot.json"))
	assert(meta.animacion == "Correr con carga" and meta.numero_ciclo == 71 and meta.fps == 24)
	ui.m.switch_cycle(ui.m.index_of_number(7))
	assert(ui.m.render(4).get_pixel(1, 1) == Color.RED)
	ui.show_library()
	ui.delete_selected()
	ui.close_library()
	assert(ui.m.p.clips.size() == 3)
	ui.undo(true)
	assert(ui.m.p.number == 7 and ui.m.p.clips.size() == 4)
	ui.m.switch_cycle(0)
	assert(ui.m.p.frames[0][0][0] == 8)
	ui.rebuild_ui()
	ui.all_branches(false)
	ui.time_zoom.value = 24
	ui.time_scroll.value = 0
	ui.track_scroll.scroll_vertical = 0
	for j in 5:
		await process_frame
	var snapshot = ui.m.p.keys.duplicate(true)
	var frame_before = ui.m.f
	var prev_history = ui.m.history.size()
	var grab = InputEventMouseButton.new()
	grab.position = ui.track_scroll.global_position + Vector2(420, 12)
	grab.button_index = MOUSE_BUTTON_MIDDLE
	grab.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	grab.pressed = true
	root.push_input(grab, true)
	assert(ui.panning_time)
	var pan = InputEventMouseMotion.new()
	pan.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	pan.position = grab.position - Vector2(240, 40)
	root.push_input(pan, true)
	assert(ui.time_scroll.value == 10 and ui.track_scroll.scroll_vertical == 40)
	grab.pressed = false
	grab.position = pan.position
	grab.button_mask = 0
	root.push_input(grab, true)
	assert(not ui.panning_time and ui.m.f == frame_before and ui.m.p.keys == snapshot)
	assert(ui.m.history.size() == prev_history)
	grab.position = ui.time_scroll.get_global_rect().get_center()
	grab.pressed = true
	grab.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	root.push_input(grab, true)
	pan.position = grab.position + Vector2(120, 0)
	root.push_input(pan, true)
	assert(ui.time_scroll.value == 5)
	grab.pressed = false
	grab.button_mask = 0
	root.push_input(grab, true)
	assert(not ui.panning_time)
	ui.reset_demo()
	ui.time_scroll.value = 0
	ui.track_scroll.scroll_vertical = 0
	ui.m.paint(1, 1, Color.RED)
	ui.m.hidden[0] = true
	ui.all_branches(true)
	for j in 4:
		await process_frame
	var original_keys = ui.m.p.keys.duplicate(true)
	var original_frames = ui.m.p.frames.duplicate(true)
	var number = InputEventMouseButton.new()
	number.button_index = MOUSE_BUTTON_LEFT
	number.position = ui.track_scroll.global_position + Vector2(185, 9)
	number.pressed = true
	root.push_input(number, true)
	number.pressed = false
	root.push_input(number, true)
	assert(ui.selected_column == 0)
	var shortcut = InputEventKey.new()
	shortcut.keycode = KEY_DELETE
	shortcut.pressed = true
	root.push_input(shortcut, true)
	assert(not ui.m.p.keys[0].has(true))
	assert(ui.m.p.keys[4] == original_keys[4] and ui.m.n() == 8)
	assert(ui.m.p.paint.has("0"))
	ui.undo(true)
	assert(ui.m.p.keys == original_keys and ui.m.p.frames == original_frames)
	shortcut.keycode = KEY_1
	root.push_input(shortcut, true)
	assert(ui.selected_column == 0)
	shortcut.keycode = KEY_DELETE
	root.push_input(shortcut, true)
	assert(not ui.m.p.keys[0].has(true))
	ui.undo(true)
	ui.select_column(0)
	ui.select_bone(1)
	root.push_input(shortcut, true)
	assert(not ui.m.p.keys[0][1] and ui.m.p.keys[0][0])
	ui.undo(true)
	ui.select_column(0)
	ui.set_key(false)
	ui.file_action(path, "save")
	ui.file_action(path, "open")
	assert(not ui.m.p.keys[0].has(true))
	# Verify the actual bundled project, including legacy sizes and embedded PNGs.
	ui.file_action(ProjectSettings.globalize_path("res://../examples/Chispa.json"), "open")
	assert(ui.m.images.size() == 14 and ui.current_path.get_file() == "Chispa.json")
	assert(ui.scale_png.selected == 0)
	var nose = Image.create(3, 3, false, Image.FORMAT_RGBA8)
	nose.fill(Color("d94000"))
	nose.set_pixel(0, 0, Color("09090b"))
	nose.set_pixel(2, 2, Color.WHITE)
	nose.save_png("user://nose.png")
	ui.file_action(ProjectSettings.globalize_path("user://nose.png"), "add")
	var model = ui.m
	var k = model.k
	assert(k == 14 and model.p.sizes[k] == 1)
	assert(model.render(0).get_region(Rect2i(38, 38, 3, 3)).get_data() == nose.get_data())
	assert(model.hit(Vector2(38.5, 38.5)) == k)
	for id in k:
		model.hidden[id] = true
	var pic = Image.create(15, 21, false, Image.FORMAT_RGBA8)
	for y in 21:
		for xx in 15:
			if (xx + y) % 3 != 0:
				pic.set_pixel(xx, y, Color8(xx + 1, y + 1, 66))
	pic.set_pixel(0, 0, Color("09090b"))
	pic.set_pixel(14, 20, Color.WHITE)
	model.add_png(pic, "Pattern", 1, true)
	model.p.rig[k][3] = 7.5
	model.p.rig[k][4] = 10.5
	var row0 = model.p.frames[0]
	var exact = pic.get_data()
	for flip in [0, 1]:
		row0[k][4] = flip
		for y in range(-20, 21):
			row0[k][1] = y
			var translated = model.render(0, true)
			var area = translated.get_used_rect()
			var patch = translated.get_region(area)
			if flip:
				patch.flip_x()
			assert(patch.get_data() == exact)
	row0[k][1] = 0
	var colors = {}
	for y in 21:
		for xx in 15:
			var c = pic.get_pixel(xx, y)
			if c.a > 0:
				colors[c.to_rgba32()] = true
	for angle in [0, 1, 5, 15, -15, 30, 45, 70, 90, 135, 180, 270]:
		row0[k][2] = angle
		var rotated = model.render(0, true)
		var seen = {}
		for y in 80:
			for xx in 80:
				var c = rotated.get_pixel(xx, y)
				if c.a == 0:
					continue
				seen[c.to_rgba32()] = true
				var v = model.source_at(model.raster(row0, k), Vector2i(xx, y))
				assert(v.x >= 0 and pic.get_pixelv(v) == c)
		assert(seen == colors)
		row0[k][1] += 1
		var shifted = model.render(0, true)
		assert(
			(
				shifted.get_region(shifted.get_used_rect()).get_data()
				== rotated.get_region(rotated.get_used_rect()).get_data()
			)
		)
		row0[k][1] -= 1
	row0[k][4] = 0
	row0[k][2] = 0
	assert(model.reparent_bone(1))
	row0[1][2] = 17
	var before_parent = model.render(0, true)
	var before_shape = before_parent.get_region(before_parent.get_used_rect()).get_data()
	for dy in [1, -1, 1, -1]:
		var prev = before_parent.get_used_rect().position
		model.translate_group(row0.duplicate(true), [k], Vector2(0, dy))
		before_parent = model.render(0, true)
		assert(before_parent.get_used_rect().position == prev + Vector2i(0, dy))
		assert(before_parent.get_region(before_parent.get_used_rect()).get_data() == before_shape)
	ui.rig_action(1)
	assert(model.images.size() == 16)
	ui.rig_action(3)
	assert(model.images.size() == 15)
	ui.select_bone(k)
	model.p.sizes[k] = 3
	ui.rig_action(4)
	assert(model.p.sizes[k] == 1)
	ui.undo(true)
	assert(model.p.sizes[k] == 3)
	ui.reset_demo()
	ui.select_bone(0)
	ui.switch_parts()
	for j in 4:
		await process_frame
	var pen = ui.parts_canvas
	var press8 = InputEventMouseButton.new()
	press8.button_index = 1
	press8.pressed = true
	press8.position = pen.origin + Vector2(.5, .5) * pen.factor
	press8.ctrl_pressed = true
	pen._gui_input(press8)
	assert(pen.diameter == 2 and not pen.drawing)
	press8.ctrl_pressed = false
	press8.button_index = 4
	pen._gui_input(press8)
	assert(pen.factor == round(pen.factor))
	press8.button_index = 1
	var prior = ui.m.p.png[0]
	pen.ink = Color.MAGENTA
	pen._gui_input(press8)
	var move8 = InputEventMouseMotion.new()
	move8.button_mask = 1
	move8.position = pen.origin + Vector2(25.5, .5) * pen.factor
	pen._gui_input(move8)
	assert(pen.drawing and ui.m.p.png[0] == prior)
	for xx in 20:
		assert(pen.source.get_pixel(xx, 0) == Color.MAGENTA)
	press8.pressed = false
	pen._gui_input(press8)
	assert(not pen.drawing and ui.m.p.png[0] != prior)
	ui.switch_parts()
	var expanded = nose.duplicate()
	expanded.resize(9, 9, Image.INTERPOLATE_NEAREST)
	ui.m.add_png(expanded, "Detalle", 3, false)
	ui.changed(true)
	ui.select_bone(ui.m.k)
	ui.switch_parts()
	await process_frame
	assert(pen.source.get_size() == Vector2i(3, 3))
	pen.set_width(1)
	press8.position = pen.origin + Vector2(1.5, 1.5) * pen.factor
	press8.pressed = true
	pen._gui_input(press8)
	press8.pressed = false
	pen._gui_input(press8)
	for y in 9:
		for col73 in 9:
			if col73 >= 3 and col73 < 6 and y >= 3 and y < 6:
				assert(expanded.get_pixel(col73, y) == Color.MAGENTA)
			else:
				assert(expanded.get_pixel(col73, y) == nose.get_pixel(col73 / 3, y / 3))
	ui.switch_parts()
	var ix = ui.m.k
	ui.m.p.sizes[ix] = 1
	ui.m.pose()[2] = 30
	ui.m.invalidate_art()
	assert(ui.m.rotation_kind(ix, ui.m.raster(ui.m.p.frames[ui.m.f], ix)) == 3)
	for test_mode in [3, 4, 5, 6]:
		ui.rotation_choice.item_selected.emit(test_mode)
		var copy80 = load("res://model.gd").new()
		assert(copy80.install(JSON.parse_string(JSON.stringify(ui.m.p))))
		assert(copy80.p.rotation_modes[ix] == test_mode)
		for part in ix:
			copy80.hidden[part] = true
		for angle in [0, 1, 15, 30, 45, 60, 89, 90, -45]:
			copy80.p.frames[0][ix][2] = angle
			copy80.p.origin = [0, 0]
			var before80 = copy80.render(0, true, false)
			copy80.p.origin = [0, -1]
			var after80 = copy80.render(0, true, false)
			assert(
				(
					before80.get_region(Rect2i(0, 1, 80, 79)).get_data()
					== after80.get_region(Rect2i(0, 0, 80, 79)).get_data()
				)
			)
			assert(after80.get_used_rect().has_area())
	print("PASS rotation modes, reload and translation")
	ui.begin_review("store")
	var old_clean = ui.m.p.clean
	ui.review_palette.button_pressed = not old_clean
	assert(ui.review_model.p.clean != old_clean)
	ui.cancel_review()
	assert(ui.m.p.clean == old_clean)
	var atlas82=Image.create(9,7,false,Image.FORMAT_RGBA8)
	atlas82.set_pixel(0,0,Color.RED)
	atlas82.set_pixel(1,1,Color.RED)
	atlas82.set_pixel(8,6,Color.WHITE)
	var pieces82=ui.islands(atlas82,64)
	assert(pieces82.size()==2 and pieces82[0].get_size()==Vector2i(2,2) and pieces82[1].get_width()==1)
	var check82=ui.m.save_json()
	var report82=ui.palette_report(ui.m)
	assert(report82.count>0 and ui.m.save_json()==check82)
	var tiny82=load("res://model.gd").new()
	tiny82.demo()
	tiny82.p.palette=[[255,0,255],[0,0,0]]
	var mask82=Image.create(80,80,false,Image.FORMAT_RGBA8)
	mask82.set_pixel(0,0,Color("fe00ff"))
	mask82.set_pixel(1,0,Color("ff00ff"))
	tiny82.clean(mask82)
	assert(mask82.get_pixel(0,0)==Color.BLACK and mask82.get_pixel(1,0)==Color.MAGENTA)
	assert(tiny82.corner_image(atlas82,3,6).get_width()==54)
	assert(ui.tool_call("set_rotation_mode",{"bone":0,"rotation_mode":6}).rotation_mode==6)
	assert(ui.tool_call("get_rig_info",{}).rotation_modes[0]==6)
	assert(ui.tool_call("set_rotation_mode",{"bone":999,"rotation_mode":6}).has("error"))
	print("PASS atlas, validation, team, native corners, MCP")
	print("PASS blocks 3x, review filters")
	print("PASS pixels: Chispa, 3x3 PNG, 82 moves, 12 angles, parent, brush, rig")
	print("PASS")
	quit()
