extends "res://pixels.gd"

signal preview(image, shift)
signal applied(image, shift)
const DIRECTIONS = [Vector2i(-1,-1), Vector2i(0,-1), Vector2i(1,-1), Vector2i(1,0),
	Vector2i(1,1), Vector2i(0,1), Vector2i(-1,1), Vector2i(-1,0)]
var tool = 0 # 0 paint, 1 selection, 2 bounds
var palette
var raw: Image
var unit = 1
var selection := Rect2i()
var target := Rect2i()
var gesture = ""
var corner := Vector2i.ZERO
var anchor := Vector2i.ZERO
var initial := Rect2i()
var content := Rect2i()
var draft: Image
var preview_tex: ImageTexture
var display_draft: Image
var clip_image: Image
var insert: Image
var duplicate_pixels = false
var removing = false
var pointer := Vector2.ZERO
var limit = Vector2i.ONE

func bounds():
	return Rect2i(Vector2i.ZERO,source.get_size())

func reset_transform():
	gesture = ""
	draft = null
	preview_tex = null
	display_draft = null
	insert = null
	duplicate_pixels = false
	removing = false
	selection = Rect2i()
	target = Rect2i()
	preview.emit(null,Vector2i.ZERO)
	queue_redraw()

func choose(value):
	fill_mode = false
	finish_stroke()
	reset_transform()
	tool = value
	if source and tool == 2:
		target = bounds()
	queue_redraw()

func display(im):
	if im != source:
		reset_transform()
		super.display(im)
		if im and tool == 2:
			target = bounds()

func shift_pixels():
	return -target.position * unit if tool == 2 else Vector2i.ZERO

func accept_transform():
	var result = draft
	var shift = shift_pixels()
	choose(tool)
	if result:
		var old_factor = factor
		var old_origin = origin
		applied.emit(result,shift)
		factor = old_factor
		origin = old_origin-Vector2(shift)*factor/unit
		queue_redraw()

func rebuild():
	var result: Image
	if tool == 2:
		if target == bounds():
			draft = null
			preview_tex = null
			preview.emit(null,Vector2i.ZERO)
			queue_redraw()
			return
		result = Image.create_empty(target.size.x*unit,target.size.y*unit,false,raw.get_format())
		result.fill(Color.TRANSPARENT)
		var overlap = target.intersection(bounds())
		if overlap.has_area():
			result.blit_rect(raw,Rect2i(overlap.position*unit,overlap.size*unit),(overlap.position-target.position)*unit)
	else:
		result = raw.duplicate()
		var region = Rect2i(selection.position*unit,selection.size*unit)
		if not duplicate_pixels and not insert:
			result.fill_rect(region,Color.TRANSPARENT)
		if not removing:
			var patch = insert.duplicate() if insert else raw.get_region(region)
			patch.resize(target.size.x*unit,target.size.y*unit,Image.INTERPOLATE_NEAREST)
			result.blit_rect_mask(patch,patch,Rect2i(Vector2i.ZERO,patch.get_size()),target.position*unit)
	draft = result
	display_draft = result
	if unit > 1:
		display_draft = result.duplicate()
		display_draft.resize(result.get_width()/unit,result.get_height()/unit,Image.INTERPOLATE_NEAREST)
	preview_tex = ImageTexture.create_from_image(display_draft)
	preview.emit(draft,shift_pixels())
	queue_redraw()

func handle_position(d):
	return origin + (Vector2(target.position) + Vector2(target.size)*(Vector2(d)+Vector2.ONE)*.5)*factor

func _draw():
	var saved_tex = tex
	var saved_source = source
	var saved_origin = origin
	if preview_tex:
		tex = preview_tex
		source = display_draft
		if tool == 2:
			origin += Vector2(target.position)*factor
	super._draw()
	tex = saved_tex
	source = saved_source
	origin = saved_origin
	if not source or not tool or not target.has_area():
		return
	var box = Rect2(origin+Vector2(target.position)*factor,Vector2(target.size)*factor)
	var color = palette.colors.mint if tool == 2 else palette.colors.accent
	draw_rect(box,color,false,1)
	for d in DIRECTIONS:
		var pos = handle_position(d)
		draw_rect(Rect2(pos-Vector2.ONE*4,Vector2.ONE*8),palette.colors.field)
		draw_rect(Rect2(pos-Vector2.ONE*3,Vector2.ONE*6),color,false,2)
	if gesture != "":
		var label = "%d × %d → %d × %d px" % [initial.size.x,initial.size.y,target.size.x,target.size.y]
		var loc = (pointer+Vector2(14,16)).clamp(Vector2.ZERO,(size-Vector2(190,26)).max(Vector2.ZERO))
		draw_rect(Rect2(loc,Vector2(190,26)),palette.colors.panel)
		draw_string(get_theme_default_font(),loc+Vector2(6,18),label,HORIZONTAL_ALIGNMENT_LEFT,180,13,color)

func _gui_input(e):
	if not source or not tool:
		super._gui_input(e)
		return
	if not (e is InputEventMouseMotion or e is InputEventMouseButton):
		return
	pointer = e.position
	hover = Vector2i(-1,-1)
	var pt = Vector2i(((pointer-origin)/factor).floor())
	if e is InputEventMouseButton and e.button_index == 1:
		accept_event()
		if not e.pressed:
			gesture = ""
			queue_redraw()
			return
		grab_focus()
		anchor = pt
		initial = target
		if target.has_area():
			for d in DIRECTIONS:
				if handle_position(d).distance_to(pointer) <= minf(7.,minf(target.size.x,target.size.y)*factor*.4):
					corner = d
					gesture = "resize"
					limit = Vector2i.ONE*int(4096/unit)
					if tool == 2:
						var used = raw.get_used_rect()
						content = Rect2i(Vector2i(Vector2(used.position)/unit),Vector2i.ZERO)
						content.end = Vector2i((Vector2(used.end)/unit).ceil()) if used.has_area() else content.position
					return
			if tool == 1 and target.has_point(pt):
				gesture = "move"
				return
		if tool == 1 and bounds().has_point(pt) and not draft:
			gesture = "select"
			selection = Rect2i(pt,Vector2i.ONE)
			target = selection
			initial = target
			queue_redraw()
	elif e is InputEventMouseMotion and gesture != "":
		var delta = pt-anchor
		var next = initial
		if gesture == "select":
			pt = pt.clamp(Vector2i.ZERO,source.get_size()-Vector2i.ONE)
			selection = Rect2i(pt.min(anchor),(pt-anchor).abs()+Vector2i.ONE)
			target = selection
			queue_redraw()
			return
		if gesture == "move":
			next.position = (initial.position+delta).clamp(Vector2i.ZERO,source.get_size()-next.size)
		else:
			var lo = initial.position
			var hi = initial.end
			for axis in 2:
				var protect = tool == 2 and content.has_area() and not e.shift_pressed
				if corner[axis] < 0:
					lo[axis] = clampi(lo[axis]+delta[axis],0 if tool == 1 else hi[axis]-limit[axis],hi[axis]-1)
					if protect: lo[axis] = mini(lo[axis],content.position[axis])
				elif corner[axis] > 0:
					hi[axis] = clampi(hi[axis]+delta[axis],lo[axis]+1,source.get_size()[axis] if tool == 1 else lo[axis]+limit[axis])
					if protect: hi[axis] = maxi(hi[axis],content.end[axis])
			next = Rect2i(lo,hi-lo)
		if next != target:
			target = next
			rebuild()
	elif e is InputEventMouseMotion or e.button_index in [4,5]:
		super._gui_input(e)
		hover = Vector2i(-1,-1)

func transform_key(e):
	if not tool or not source or not e.pressed or e.echo:
		return false
	if e.keycode == KEY_ESCAPE or (draft and e.ctrl_pressed and e.keycode == KEY_Z):
		choose(tool)
	elif e.ctrl_pressed and not e.alt_pressed and not e.shift_pressed and e.keycode == KEY_S and draft:
		accept_transform()
	elif tool == 1 and e.ctrl_pressed and e.keycode == KEY_V and clip_image:
		choose(1)
		insert = clip_image
		target = Rect2i(Vector2i.ZERO,Vector2i((Vector2(insert.get_size())/unit).ceil()).min(source.get_size()))
		rebuild()
	elif tool != 1 or not selection.has_area():
		return false
	elif e.ctrl_pressed and e.keycode in [KEY_C,KEY_X,KEY_D]:
		clip_image = raw.get_region(Rect2i(selection.position*unit,selection.size*unit))
		if e.keycode == KEY_X:
			removing = true
			rebuild()
		elif e.keycode == KEY_D:
			duplicate_pixels = true
			rebuild()
	elif e.keycode == KEY_DELETE:
		removing = true
		rebuild()
	else:
		return false
	return true

var key_remapper: Callable

func _input(e):
	if is_visible_in_tree() and get_window() != get_tree().root and has_focus() and e is InputEventKey:
		var key = key_remapper.call(e) if key_remapper.is_valid() else e
		if key != null and transform_key(key):
			get_viewport().set_input_as_handled()
			return
	super._input(e)
