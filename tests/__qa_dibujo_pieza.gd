extends SceneTree
const INK_A := Color8(222,39,115,193)
const INK_B := Color8(27,183,232,255)
var passes := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if ok:
		passes += 1
		print("PASS ",description)
	else:
		failures += 1
		printerr("FAIL ",description)

func click(ui, point: Vector2i, ink: Color) -> void:
	ui.brush.color = ink
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = ui.offset + (Vector2(point)+Vector2(0.5,0.5))*ui.zoom
	e.pressed = true
	ui.board.gui_input.emit(e)
	e.pressed = false
	e.button_mask = 0
	ui.board.gui_input.emit(e)

func start_drawing(ui) -> void:
	ui.change_workspace(2)
	ui.zoom = 1.0
	ui.offset = Vector2(10,10)
	ui.set_center_tool("pen")

func old_parts_preserved(m, old_rig: Array, old_png: Array, old_sizes: Array) -> bool:
	var count := old_rig.size()
	return m.p.rig.slice(0,count)==old_rig and m.p.png.slice(0,count)==old_png and m.p.sizes.slice(0,count)==old_sizes

func scenario(ui, prior_rig: bool, target: int) -> void:
	if prior_rig:
		ui.reset_demo()
	else:
		ui.blank()
	ui.change_workspace(1)
	var m = ui.m
	m.f = 0
	var count: int = m.images.size()
	var rig: Array = m.p.rig.duplicate(true)
	var png: Array = m.p.png.duplicate(true)
	var sizes: Array = m.p.sizes.duplicate(true)
	var initial: String = m.save_json()
	var original: Image = m.render(0)
	var points: Array[Vector2i] = [Vector2i(5,6)]
	if prior_rig:
		points.append(Vector2i(8,6))
		points.append(Vector2i(6,8))
	var colors: Array[Color] = [INK_A, INK_B, INK_A]
	for point in points:
		check(original.get_pixelv(point).a==0.0, "fixture point empty "+str(point))
	start_drawing(ui)
	var before: int = m.history.size()
	click(ui,points[0],colors[0])
	check(m.images.size()==count and m.save_json()==initial and m.history.size()==before,"first actual 1 px stroke leaves model/rig/history unchanged before leaving Drawing")
	if prior_rig:
		click(ui,points[1],colors[1])
		ui.undo(true)
		check(m.save_json()==initial and m.images.size()==count and m.history.size()==before,"draft Undo leaves imported/model state untouched")
		ui.undo(false)
		check(m.save_json()==initial and m.images.size()==count and m.history.size()==before,"draft Redo leaves imported/model state untouched")
		click(ui,points[2],colors[2])
	ui.change_workspace(target)
	check(ui.workspace==target and m.images.size()==count+1 and m.history.size()==before+1,"workspace exit creates exactly one undoable piece")
	if m.images.size()!=count+1:
		return
	check(old_parts_preserved(m,rig,png,sizes),"old rig rows, sizes and PNG strings unchanged")
	check(int(m.p.rig[count][0]) == -1,"new piece is independently rooted")
	var new_image: Image = m.images[count]
	check(new_image.get_width()==(4 if prior_rig else 1) and new_image.get_height()==(3 if prior_rig else 1),"new PNG is tightly cropped (including single-pixel PNG)")
	var final_img: Image = m.render(0)
	var expected := original.duplicate() as Image
	for i in points.size():
		expected.set_pixelv(points[i],colors[i])
	check(final_img.get_data()==expected.get_data(),"whole 1× image matches exact positions/RGBA; no duplicates or bleed")
	var final: String = m.save_json()
	ui.change_workspace(2)
	ui.change_workspace(target)
	check(m.save_json()==final and m.images.size()==count+1 and m.history.size()==before+1,"empty subsequent Drawing exit adds no piece or history")
	ui.undo(true)
	check(m.images.size()==count and m.save_json()==initial and m.render(0).get_data()==original.get_data(),"global Undo restores exact original; no ghost draft")
	ui.undo(false)
	check(m.images.size()==count+1 and m.save_json()==final and m.render(0).get_data()==final_img.get_data(),"global Redo restores same piece and position")
	var path := ProjectSettings.globalize_path("user://qa-dibujo-"+str(target)+".json")
	ui.file_action(path,"save")
	check(FileAccess.file_exists(path),"UI save writes real project")
	ui.file_action(path,"open")
	var reopened = ui.m
	check(reopened != m and reopened.images.size()==count+1 and JSON.parse_string(reopened.save_json())==JSON.parse_string(final) and reopened.render(0).get_data()==final_img.get_data(),"UI reopen retains piece, exact position and RGBA")
	check(old_parts_preserved(reopened,JSON.parse_string(JSON.stringify(rig)),png,JSON.parse_string(JSON.stringify(sizes))),"original rig and PNG preserved after reopen")
	DirAccess.remove_absolute(path)

func run() -> void:
	root.size = Vector2i(1320,850)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	ui.end_lesson()
	scenario(ui,false,1)
	scenario(ui,true,0)
	print("SUMMARY pass=",passes," fail=",failures)
	quit(int(failures>0))
