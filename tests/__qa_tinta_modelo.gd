extends SceneTree

func _init():
	call_deferred("run")

func run():
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var model = ui.m
	for west in [false, true]:
		model.p.west = west
		model.p.origin = [3.4,-2.25]
		var old := str(model.save_json())
		var n: int = model.images.size()
		var h: int = model.history.size()
		var ink := Image.create(6,4,false,Image.FORMAT_RGBA8)
		ink.set_pixel(4,2,Color8(55,88,177,202))
		var result: Dictionary = model.add_drawn_piece(ink,Vector2i(7,9))
		var actual: Color = model.render(model.f,false,true,n).get_pixel(11,11) if result.ok else Color()
		if not result.ok or result.piece != n or model.history.size()!=h+1 or actual.to_html()!=Color8(55,88,177,202).to_html():
			printerr("FAIL add east/west: ",west," ",result," ",actual)
			quit(1)
			return
		if not model.undo() or str(model.save_json()) != old:
			printerr("FAIL undo")
			quit(1)
			return
	var zero := Image.create(1,1,false,Image.FORMAT_RGBA8)
	var count: int = model.history.size()
	if model.add_drawn_piece(zero,Vector2i.ZERO).error!="empty" or model.history.size()!=count:
		quit(1)
		return
	zero.fill(Color.WHITE)
	model.p.frame_retouch = {"0":{"guard":"test","moves":[]}}
	if model.add_drawn_piece(zero,Vector2i.ZERO).error!="retouch_conflict" or model.history.size()!=count:
		quit(1)
		return
	print("PASS E/O fractional origin, one exact RGBA pixel, single undo, blank and retouch guard")
	quit(0)
