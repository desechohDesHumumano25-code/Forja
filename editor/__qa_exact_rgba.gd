extends SceneTree

const Model = preload("res://model.gd")

func _initialize():
	var failed = false
	for side in [16, 192]:
		var m = Model.new()
		var path = ProjectSettings.globalize_path("res://../examples/Chispa.json")
		if not m.install(JSON.parse_string(FileAccess.get_file_as_string(path))):
			quit(2)
			return
		m.p.W = 320
		m.p.H = 320
		m.p.origin = [0, 0]
		m.p.west = false
		m.p.clean = false
		var src = Image.create(side, side, false, Image.FORMAT_RGBA8)
		var v = Vector2i(side / 2 + 3, side / 2 - 1)
		src.set_pixelv(v, Color8(98, 28, 31, 201))
		m.add_png(src, "RGBA", 1, false)
		var i = m.k
		m.p.rotation_modes[i] = 1
		for angle in [0, 37]:
			m.p.frames[0][i][2] = angle
			m.p.frames[0][i][4] = int(angle != 0)
			var plan = m.raster(m.p.frames[0], i)
			var pos = plan.base + m._raster_texel(plan, v)
			for seams in [false, true]:
				m.p.seams = seams
				var view = m.render(0, true, true, i)
				var png = Image.new()
				var err = png.load_png_from_buffer(m.render(0, false, true, i).save_png_to_buffer())
				var same = err == OK and png.get_data() == view.get_data()
				var got = view.get_pixelv(pos)
				print(side, " angle=", angle, " flip=", plan.flip, " seams=", seams, " RGBA=", [got.r8, got.g8, got.b8, got.a8], " PNG=", same)
				if not same or got != src.get_pixelv(v) or plan.flip != (angle != 0):
					failed = true
	if not check_overlap():
		push_error("Changed blending over nonzero alpha")
		failed = true
	quit(int(failed))


func check_overlap():
	var m = Model.new()
	var src = Image.create(5, 1, false, Image.FORMAT_RGBA8)
	src.fill(Color8(98, 28, 31, 201))
	var canvas = Rect2i(0, 0, 4, 1)
	var dst = Vector2i(-1, 0)
	for per_pixel in [false, true]:
		var target = Image.create(4, 1, false, Image.FORMAT_RGBA8)
		for x in 4:
			target.set_pixel(x, 0, Color8(57, 93, 44, [0, 1, 128, 255][x]))
		var expected = target.duplicate()
		if per_pixel:
			for x in 4:
				var pos = Vector2i(x, 0)
				expected.set_pixelv(pos, expected.get_pixelv(pos).blend(src.get_pixelv(pos - dst)))
				m.place_pixel(target, src, pos - dst, pos, false, true)
		else:
			expected.blend_rect(src, Rect2i(1, 0, 4, 1), Vector2i.ZERO)
			m.blit(target, src, dst, canvas, true)
		expected.set_pixel(0, 0, src.get_pixel(1, 0))
		if target.get_data() != expected.get_data():
			return false
	return true
