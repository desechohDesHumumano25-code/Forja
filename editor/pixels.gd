extends Control
## One source pixel per brush sample. The host owns persistence and undo.
signal area_changed(area, color)
signal stroke_started
signal painted
signal stroke_ended
signal width_changed(value)
var diameter = 1
var hover = Vector2i(-1, -1)
var report_pixels = true
signal sampled(color)
var source: Image
var tex: ImageTexture
var factor = 1.
var origin = Vector2.ZERO
var ink = Color("09090b")
var erase = false
var fill_mode = false
var drawing = false
var last = Vector2i.ZERO
var line_anchor := Vector2i(-1, -1)
var edits = {}
var grid = true


func _ready():
	texture_filter = TEXTURE_FILTER_NEAREST
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_CROSS
	resized.connect(fit)
	mouse_exited.connect(
		func():
			hover = Vector2i(-1, -1)
			queue_redraw()
	)
	tooltip_text = "Pintar con clic · derecho toma color · rueda acerca · central desplaza"


func display(im):
	if source == im:
		return
	finish_stroke()
	source = im
	line_anchor = Vector2i(-1, -1)
	drawing = false
	tex = ImageTexture.create_from_image(im) if im else null
	fit()


func fit():
	if source:
		factor = clampf(
			minf((size.x - 30) / source.get_width(), (size.y - 30) / source.get_height()), 0.01, 48
		)
		if factor > 1:
			factor = floor(factor)
		origin = ((size - Vector2(source.get_size()) * factor) / 2).floor()
	queue_redraw()


func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color("191a1f"))
	if not source:
		return
	var area = Rect2(origin, Vector2(source.get_size()) * factor)
	var cut = area.intersection(Rect2(Vector2.ZERO, size))
	if not cut.has_area():
		return
	draw_rect(area, Color("35383e"))
	for y in range(int(cut.position.y / 12), ceili(cut.end.y / 12)):
		for x in range(int(cut.position.x / 12), ceili(cut.end.x / 12)):
			if (x + y) % 2 == 0:
				draw_rect(Rect2(x * 12, y * 12, 12, 12).intersection(cut), Color("41444b"))
	draw_texture_rect(tex, area, false)
	if grid and factor >= 9:
		for i in 2:
			var a = cut.position
			var b = cut.end
			for j in range(
				ceili((cut.position[i] - origin[i]) / factor), floori((cut.end[i] - origin[i]) / factor) + 1
			):
				a[i] = origin[i] + j * factor
				b[i] = a[i]
				draw_line(a, b, Color(1, 1, 1, 0.13))
	draw_rect(area, Color("777983"), false, 1)

	if hover.x >= 0:
		var edge = origin + Vector2(hover - Vector2i.ONE * int(diameter / 2)) * factor
		draw_rect(Rect2(edge, Vector2.ONE * diameter * factor), Color("ffc36b"), false, 1)


func finish_stroke():
	if drawing:
		drawing = false
		stroke_ended.emit()


func set_width(value):
	diameter = clampi(int(value), 1, 32)
	width_changed.emit(diameter)
	queue_redraw()


func _gui_input(e):
	if not (e is InputEventMouseButton or e is InputEventMouseMotion) or not source:
		return
	var point = Vector2i(((e.position - origin) / factor).floor())
	var inside = Rect2i(Vector2i.ZERO, source.get_size()).has_point(point)
	hover = point if inside else Vector2i(-1, -1)
	if e is InputEventMouseButton:
		if e.ctrl_pressed and e.pressed and e.button_index in [1, 4, 5]:
			set_width(diameter + (-1 if e.button_index == 5 or e.shift_pressed else 1))
			accept_event()
			return
		if e.pressed and e.button_index == 1 and fill_mode and not e.shift_pressed and inside:
			bucket_fill(point)
			line_anchor = Vector2i(-1, -1)
			accept_event()
			return
		if e.button_index == 1:
			if not e.pressed:
				finish_stroke()
			elif inside and not fill_mode:
				drawing = true
				var has_anchor := Rect2i(Vector2i.ZERO, source.get_size()).has_point(line_anchor)
				last = line_anchor if e.shift_pressed and has_anchor else point
				stroke_started.emit()
				line_to(point)
		elif e.pressed and e.button_index == 2 and inside:
			sampled.emit(source.get_pixelv(point))
		elif e.pressed and e.button_index in [4, 5]:
			var step = 1 if e.button_index == 4 else -1
			var z = clampf(factor * (1.25 if step == 1 else .8), .01, 128)
			if z >= 1:
				z = clampf(round(z) if factor < 1 else factor + step * maxf(1, round(factor * .2)), 1, 128)
			origin = (e.position - (e.position - origin) * z / factor).round()
			factor = z
			queue_redraw()
	elif e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			origin = (origin + e.relative).round()
		elif drawing:
			if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
				point = point.clamp(Vector2i.ZERO, source.get_size() - Vector2i.ONE)
				if point != last:
					line_to(point)
			else:
				finish_stroke()
		queue_redraw()


func line_to(point):
	edits.clear()
	var dist = maxi(abs(point.x - last.x), abs(point.y - last.y))
	var c = Color.TRANSPARENT if erase else ink
	var hex = c.to_html(true)
	for i in dist + 1:
		var q = Vector2i(Vector2(last).lerp(Vector2(point), float(i) / maxi(1, dist)).round())
		var area = Rect2i(q - Vector2i.ONE * int(diameter / 2), Vector2i.ONE * diameter).intersection(
			Rect2i(Vector2i.ZERO, source.get_size())
		)
		source.fill_rect(area, c)
		area_changed.emit(area, c)
		if report_pixels:
			for y in range(area.position.y, area.end.y):
				for x in range(area.position.x, area.end.x):
					edits["%d,%d" % [x, y]] = hex
	last = point
	line_anchor = point
	tex.update(source)
	queue_redraw()
	if report_pixels:
		painted.emit()


signal detached_key(event)


func _input(e):
	if is_visible_in_tree() and get_window() != get_tree().root and e is InputEventKey and e.pressed:
		if e.keycode == KEY_ESCAPE or (e.ctrl_pressed and e.keycode in [KEY_Z, KEY_Y]):
			detached_key.emit(e)
			get_viewport().set_input_as_handled()


func bucket_fill(point: Vector2i) -> void:
	var target = source.get_pixelv(point).to_rgba32()
	var color = Color.TRANSPARENT if erase and not fill_mode else ink
	if target == color.to_rgba32():
		return
	var stack: Array[Vector2i] = [point]
	var bounds = Rect2i(Vector2i.ZERO, source.get_size())
	edits.clear()
	stroke_started.emit()
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if not bounds.has_point(p) or source.get_pixelv(p).to_rgba32() != target:
			continue
		source.set_pixelv(p, color)
		area_changed.emit(Rect2i(p, Vector2i.ONE), color)
		if report_pixels:
			edits["%d,%d" % [p.x, p.y]] = color.to_html(true)
		stack.append(p + Vector2i.LEFT)
		stack.append(p + Vector2i.RIGHT)
		stack.append(p + Vector2i.UP)
		stack.append(p + Vector2i.DOWN)
	tex.update(source)
	queue_redraw()
	if report_pixels:
		painted.emit()
	stroke_ended.emit()
