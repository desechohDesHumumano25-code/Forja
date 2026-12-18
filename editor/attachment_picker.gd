extends Control
signal pixel_picked(pixel: Vector2i)
var source: Image
var tex: ImageTexture
var selected = Vector2i(-1,-1)
var zoom = 1.0
var shift = Vector2.ZERO

func setup(im: Image, p: Vector2i):
	source = im
	selected = p
	tex = ImageTexture.create_from_image(im)
	custom_minimum_size = Vector2(250,205)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	set_focus_mode(Control.FOCUS_ALL)
	resized.connect(queue_redraw)
	tooltip_text = tr("Clic: marcar píxel · rueda: acercar · botón central: mover · flechas: elegir")

func image_rect() -> Rect2:
	var dim = Vector2(source.get_size())
	var base = minf((size.x-16.0)/dim.x,(size.y-16.0)/dim.y)
	if base > 1.0:
		base = floorf(base)
	var scale = maxf(0.01,base) * zoom
	return Rect2(((size-dim*scale)*0.5+shift).floor(),dim*scale)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("171f2c"))
	if source == null:
		return
	var area = image_rect()
	draw_rect(area,Color("253246"))
	draw_texture_rect(tex,area,false)
	if selected.x >= 0:
		var s = area.size.x/source.get_width()
		var box = Rect2(area.position + Vector2(selected)*s,Vector2.ONE*s)
		draw_rect(box.grow(2),Color.BLACK,false,2)
		draw_rect(box.grow(1),Color("ffdc82"),false,2)

func choose(pos: Vector2i):
	if not Rect2i(Vector2i.ZERO,source.get_size()).has_point(pos):
		return
	selected = pos
	pixel_picked.emit(pos)
	queue_redraw()

func _gui_input(event):
	var area = image_rect()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and area.has_point(event.position):
			grab_focus()
			choose(Vector2i(((event.position-area.position)/area.size*Vector2(source.get_size())).floor()))
			accept_event()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var uv = (event.position-area.position)/area.size
			zoom = clampf(zoom*(1.3 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.3),1.0,32.0)
			var next = image_rect()
			shift += event.position - (next.position+uv*next.size)
			queue_redraw()
			accept_event()
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE):
		shift += event.relative
		queue_redraw()
		accept_event()
	elif event is InputEventKey and event.pressed:
		var dirs = {KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_UP:Vector2i.UP,KEY_DOWN:Vector2i.DOWN}
		if dirs.has(event.keycode):
			var start = selected if selected.x >= 0 else source.get_size()/2
			choose((start+dirs[event.keycode]).clamp(Vector2i.ZERO,source.get_size()-Vector2i.ONE))
			accept_event()
