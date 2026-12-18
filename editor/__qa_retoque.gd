extends SceneTree
const Model = preload("res://model.gd")
const SOURCE := Vector2i(2,2)
const SOLID := Vector2i(3,2)
const EMPTY := Vector2i(2,3)
const RGBA := Color8(98,28,31,201)
const OTHER_RGBA := Color8(27,190,72,255)

var ui
var failures: Array[String] = []
var passed: Array[String] = []
var pending: Array[String] = []
var group := "setup"

func _init():
	call_deferred("run")

func fail(label: String) -> bool:
	failures.append(group + ": " + label)
	printerr("FAIL ", failures[-1])
	return false

func check(result: bool, label: String) -> bool:
	if not result:
		return fail(label)
	passed.append(group + ": " + label)
	return true

func equal(a: Image, b: Image) -> bool:
	return a != null and b != null and a.get_size() == b.get_size() and a.get_data() == b.get_data()

func pixel_pair(m, index: int, j: int) -> Array[Vector2i]:
	var plan = m.raster(m.p.frames[j],index)
	return [plan.base + m._raster_texel(plan,SOURCE), plan.base + m._raster_texel(plan,EMPTY), plan.base + m._raster_texel(plan,SOLID)]

func fixture() -> Image:
	var im := Image.create(7,7,false,Image.FORMAT_RGBA8)
	im.set_pixelv(SOURCE,RGBA)
	im.set_pixelv(SOLID,OTHER_RGBA)
	return im

func setup():
	ui.blank()
	if not check(not ui.m.p.is_empty() and ui.m.images.size()==1 and not ui.m.p.has("frame_retouch"),"new project is valid and carries over no corrections"):
		return null
	ui.change_workspace(1)
	var src := fixture()
	var m = ui.m
	m.add_png(src, "Retoque QA", 1, false)
	m.p.rotation_modes[m.k] = 1
	m.p.clean = false
	m.p.seams = false
	m.p.frames[3][m.k][2] = 37.
	m.p.frames[3][m.k][4] = 1
	m.p.keys[3][m.k] = true
	m.f = 3
	ui.select_bone(m.k)
	ui.baked.button_pressed = true
	ui.checks.effects.button_pressed = true
	ui.changed(true)
	return m

func click_at(cell: Vector2i):
	for press in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = ui.offset + (Vector2(cell) + Vector2(.5,.5))*ui.zoom
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = press
		ui.canvas_input(e)

func guarded_reject(m, index: int, from: Vector2i, target: Vector2i, label: String, expected := ""):
	var history_count: int = m.history.size()
	var before_text: String = m.save_json()
	var reason: String = m.retouch_frame_pixel(index,from,target)
	check(not reason.is_empty() and (expected.is_empty() or reason==expected),label + " rejected (" + reason + ")")
	check(m.history.size() == history_count and m.save_json() == before_text,label + " atomic")

func frame_and_io(m, index: int, cells: Array[Vector2i]):
	group = "exact 37 degrees reflected"
	var from := cells[0]
	var target := cells[1]
	var solid := cells[2]
	var before_image: Image = m.render(3)
	var neighbors: Array[PackedByteArray] = []
	for j in m.n():
		neighbors.append(m.render(j).get_data())
	var png_source: String = m.p.png[index]
	var orig_source: PackedByteArray = m.images[index].get_data()
	check(m.p.frames[3][index][2] == 37. and bool(m.p.frames[3][index][4]),"fixture really rotated and mirrored")
	check(before_image.get_pixelv(from).to_rgba32() == RGBA.to_rgba32(),"source RGBA verified before move")
	check(before_image.get_pixelv(target).a == 0.,"target transparent before move")
	check(before_image.get_pixelv(solid).to_rgba32() == OTHER_RGBA.to_rgba32(),"second occupied cell verified before move")
	guarded_reject(m,index,from,solid,"occupied destination","occupied")
	guarded_reject(m,index,from,Vector2i(-1,-1),"outside canvas destination","bounds")
	guarded_reject(m,index,from,from+Vector2i(2,0),"movement longer than one cell","distance")
	guarded_reject(m,index,target,from,"transparent origin","empty")
	guarded_reject(m,-1,from,target,"invalid piece","mode")
	var before_history: int = m.history.size()
	var exact_result: String = m.retouch_frame_pixel(index,from,target)
	if not check(exact_result.is_empty(),"valid relocation succeeded (returned %s)" % exact_result):
		return false
	check(m.history.size()==before_history+1,"one undo checkpoint")
	ui.changed()
	var expected := before_image.duplicate()
	expected.set_pixelv(from,Color(0,0,0,0))
	expected.set_pixelv(target,RGBA)
	var result: Image = m.render(3)
	check(equal(result,expected),"exact RGBA, only two touched canvas cells")
	check(m.images[index].get_data()==orig_source and m.p.png[index]==png_source,"source texture and encoded source unchanged")
	var all_ok := true
	for j in m.n():
		if j != 3 and m.render(j).get_data()!=neighbors[j]:
			all_ok = false
	check(all_ok,"all seven other poses byte-identical")
	check(m.hit(Vector2(from)+Vector2(.5,.5))==-1,"empty origin no longer selects piece")
	check(m.hit(Vector2(target)+Vector2(.5,.5))==index,"moved semitransparent pixel selects piece")
	check(equal(ui.texture_for(3).get_image(),result),"Godot view texture is exact")
	var png_path := "user://qa-retoque.png"
	ui.file_action(png_path,"png")
	var png := Image.load_from_file(png_path)
	if png != null:
		png.convert(Image.FORMAT_RGBA8)
	check(equal(png,result),"PNG export decoded bytes equal visible 1x view")
	var save_path := "user://qa-retoque.json"
	ui.file_action(save_path,"save")
	var clone = Model.new()
	if check(clone.install(JSON.parse_string(FileAccess.get_file_as_string(save_path))),"saved document reloads"):
		check(equal(clone.render(3),result) and clone.images[index].get_data()==orig_source,"reload preserves correction and keeps source")
		clone.f = 3
		check(clone.hit(Vector2(target)+Vector2(.5,.5))==index,"hit persists after save/reload")
		clone.p.frames[3][index][0] += 7
		var baseline_clone = Model.new()
		var old_doc = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		old_doc.erase("frame_retouch")
		for clip in old_doc.clips:
			clip.erase("frame_retouch")
		baseline_clone.install(old_doc)
		baseline_clone.p.frames[3][index][0] += 7
		check(equal(clone.render(3),baseline_clone.render(3)),"stale correction does not erase or draw after pose changes")
		var bad_doc = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		bad_doc.frame_retouch["3"].moves[0][3]=-1
		check(not clone.install(bad_doc),"malformed negative destination fails on import")
	ui.undo(true)
	check(equal(m.render(3),before_image),"undo restores bytes")
	ui.undo(false)
	check(equal(m.render(3),result),"redo restores moved bytes")
	m.f=2
	var untouched_history: int=m.history.size()
	check(not m.clear_frame_retouch() and m.history.size()==untouched_history,"empty frame clear does not add history")
	m.f=3
	check(m.clear_frame_retouch(),"clear current correction")
	check(equal(m.render(3),before_image),"clear restores the original render")
	ui.undo(true)
	check(equal(m.render(3),result),"undo clear restores correction")
	return true

func clips_and_timeline(m, index: int, cells: Array[Vector2i]):
	group = "clips and timeline"
	var base_id: int = m.p.number
	var expected: Image = m.render(3)
	var target := cells[1]
	m.f=3
	var fresh: int = m.next_number()
	if check(m.edit_clip("new",m.active_index(),"Retoque QA ciclo nuevo",fresh,8,10,true),"create clean clip from active pose"):
		check(m.render(0).get_pixelv(target).a == 0.,"new clip must not inherit correction")
		m.switch_cycle(m.index_of_number(base_id))
		check(equal(m.render(3),expected),"switching back restores the corrected member")
	var copy: int = m.next_number()
	if check(m.edit_clip("copy",m.index_of_number(base_id),"Retoque QA ciclo copia",copy,8,10,true),"duplicate corrected cycle"):
		check(equal(m.render(3),expected),"copy includes corrected pose")
		m.f=3
		check(m.clear_frame_retouch(),"clear duplicate only")
		m.switch_cycle(m.index_of_number(base_id))
		check(equal(m.render(3),expected),"clearing duplicate leaves original clip untouched")
	var clone = Model.new()
	if check(clone.install(JSON.parse_string(m.save_json())),"timeline fixture roundtrip"):
		clone.f=3
		clone.record()
		clone.set_length(2)
		clone.set_length(8)
		check(clone.render(3).get_pixelv(target).a==0.,"removed tail correction does not return on regrowth")
		clone.undo()
		check(equal(clone.render(3),expected),"undo trim recovers the preserved correction")
		clone.f=3
		clone.resize()
		check(clone.n()==40 and clone.f==15 and clone.render(15).get_pixelv(target).to_rgba32()==RGBA.to_rgba32(),"8-to-40 conversion moves frame override to equivalent time")
		check(clone.render(16).get_pixelv(target).a==0.,"8-to-40 does not duplicate frame override to neighboring frames")
		clone.resize()
		check(clone.n()==8 and clone.f==3 and clone.render(3).get_pixelv(target).to_rgba32()==RGBA.to_rgba32(),"40-to-8 conversion preserves mapped frame override")

func layers_guard(m, index: int, cells: Array[Vector2i]):
	group = "multilayer guards"
	var snapshot := Model.new()
	if not check(snapshot.install(JSON.parse_string(m.save_json())),"install layered fixture from model"):
		return
	snapshot.f=3
	snapshot.clear_frame_retouch()
	var top := Image.create(1,1,false,Image.FORMAT_RGBA8)
	top.set_pixel(0,0,Color(1.,1.,1.,1.))
	snapshot.add_png(top,"Otra pieza",1,false)
	var upper: int = snapshot.k
	snapshot.p.rotation_modes[upper]=1
	snapshot.p.rig[upper] = [-1,cells[1].x,cells[1].y,0,0]
	snapshot.p.frames[3][upper][3] = 42
	snapshot.invalidate_art()
	check(snapshot.hit(Vector2(cells[1])+Vector2(.5,.5))==upper,"fixture proves other piece occupies target")
	guarded_reject(snapshot,index,cells[0],cells[1],"destination occupied by different layer","occupied")
	snapshot.p.rig[upper][1]=cells[0].x
	snapshot.p.rig[upper][2]=cells[0].y
	snapshot.invalidate_art()
	check(snapshot.hit(Vector2(cells[0])+Vector2(.5,.5))==upper,"fixture proves source is covered")
	guarded_reject(snapshot,index,cells[0],cells[1],"source covered by different layer","occupied")
	snapshot.p.rig[upper][1]=0
	snapshot.p.rig[upper][2]=0
	snapshot.invalidate_art()
	snapshot.paint(cells[1].x,cells[1].y,OTHER_RGBA)
	guarded_reject(snapshot,index,cells[0],cells[1],"destination occupied by a frame brush stroke","occupied")

func attachment():
	group = "Chispa attachment"
	var fpath := "res://../examples/Chispa_Banderin_Con_Anclaje.json"
	var m := Model.new()
	if not check(m.install(JSON.parse_string(FileAccess.get_file_as_string(fpath))),"open original anchored project"):
		return
	var child: int = m.images.size()-1
	var link: Dictionary = m.get_exact_attachment(child)
	if not check(not link.is_empty(),"fixture has a saved grip"):
		return
	var n := 0
	var on_canvas := 0
	var matched := 0
	var protected_results: Array[String] = []
	for j in m.n():
		var parent_plan = m.raster(m.p.frames[j],link.parent)
		var child_plan = m.raster(m.p.frames[j],child)
		var hand: Vector2i = parent_plan.base + m._raster_texel(parent_plan,link.socket)
		var grip: Vector2i = child_plan.base + m._raster_texel(child_plan,link.grip)
		if hand != grip:
			continue
		matched += 1
		m.f=j
		if n > 0:
			continue
		var rendered: Image = m.render(j)
		for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,-1)]:
			var target: Vector2i = grip+d
			if Rect2i(Vector2i.ZERO,rendered.get_size()).has_point(target) and rendered.get_pixelv(target).a==0.:
				on_canvas += 1
				var before_text: String = m.save_json()
				var before_history: int = m.history.size()
				var reason: String = m.retouch_frame_pixel(child,grip,target)
				protected_results.append(reason)
				if check(reason=="grip","visible grip cannot be retouched (" + reason + ")"):
					check(m.save_json()==before_text and m.history.size()==before_history,"rejected grip preserves project and history")
				n += 1
				break
	check(matched==m.n(),"all Chispa grips geometrically aligned in original fixture")
	if n==0:
		# If other Chispa texels surround the grip, the guard still must reject
		# that precise coordinate before checking whether the target is occupied.
		m.f=0
		var q = m.raster(m.p.frames[0],child)
		var xy: Vector2i = q.base + m._raster_texel(q,link.grip)
		guarded_reject(m,child,xy,xy+Vector2i.RIGHT,"Chispa grip from original source","grip")
		n+=1
	if n==0:
		pending.append("Chispa visible grip was not exposed in composed frame; cannot isolate protected guard.")
	print("CHISPA matched=",matched," explicit_neighbor=",on_canvas," errors=",protected_results)

func editor_ui():
	group = "editor two-click tool"
	if not ui.has_method("toggle_frame_retouch"):
		pending.append("editor tool not wired; model-only tests ran")
		return
	var m = setup()
	if m==null:
		return
	var index: int = m.k
	var cells := pixel_pair(m,index,3)
	var before: Image = m.render(3)
	ui.change_workspace(2)
	ui.select_bone(index)
	check(ui.retouch_button.is_visible_in_tree(),"retouch button is visible in Drawing")
	check(ui.retouch_button.disabled,"retouch disabled without canvas selection")
	ui.set_center_tool("pixel")
	click_at(cells[0])
	check(not ui.retouch_button.disabled,"retouch enabled only after selecting a piece pixel")
	ui.retouch_button.pressed.emit()
	check(ui.retouch_active and ui.retouch_status=="source","retouch tool requests source")
	click_at(cells[0])
	ui.step_frame(1)
	check(not ui.retouch_active and equal(m.render(3),before),"frame change cancels provisional source without applying")
	ui.step_frame(-1)
	ui.set_center_tool("pixel")
	click_at(cells[0])
	ui.retouch_button.pressed.emit()
	click_at(cells[0])
	check(ui.retouch_source==cells[0] and ui.retouch_status=="target","first click selects the intended 1x canvas cell")
	click_at(cells[2])
	check(ui.retouch_status=="occupied" and equal(m.render(3),before),"occupied rejection preserves frame through UI")
	click_at(cells[1])
	var edited: Image = m.render(3)
	check(ui.retouch_status=="done" and edited.get_pixelv(cells[1]).to_rgba32()==RGBA.to_rgba32(),"second click moves exact color through UI")
	check(equal(ui.board_texture.get_image(),edited),"UI redraw updates the visible texture")
	check(not ui.clear_retouch_button.disabled,"clear button enabled")
	click_at(cells[1])
	var escape := InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	ui._input(escape)
	check(not ui.retouch_active and equal(m.render(3),edited),"Escape cancels without changing anything")
	var paint_at := Vector2i(0,0)
	m.paint(paint_at.x,paint_at.y,OTHER_RGBA)
	ui.changed()
	ui.clear_retouch_button.pressed.emit()
	var cleared := before.duplicate()
	cleared.set_pixelv(paint_at,OTHER_RGBA)
	check(equal(m.render(3),cleared),"clear button preserves ordinary brush strokes")
	check(ui.clear_retouch_button.disabled,"clear button disabled when no corrections remain")

func run():
	if OS.get_environment("FORJA_TEST")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for j in 6:
		await process_frame
	ui.end_lesson()
	var m=setup()
	if m==null:
		quit(1)
		return
	if not m.has_method("retouch_frame_pixel") or not m.has_method("clear_frame_retouch"):
		print("PENDING model methods not yet wired")
		quit(3)
		return
	var index: int=m.k
	var cells := pixel_pair(m,index,3)
	if frame_and_io(m,index,cells):
		clips_and_timeline(m,index,cells)
		layers_guard(m,index,cells)
	attachment()
	editor_ui()
	print("RETOQUE_QA ",JSON.stringify({"passed":passed,"failures":failures,"pending":pending}))
	quit(int(not failures.is_empty()))
