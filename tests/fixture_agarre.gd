extends SceneTree
const Model = preload("res://model.gd")
func _initialize():
	var m = Model.new()
	var app = ProjectSettings.globalize_path("res://")
	var source = app.path_join("../examples/Chispa.json").simplify_path()
	if not m.install(JSON.parse_string(FileAccess.get_file_as_string(source))):
		quit(2)
		return
	var sheet = Image.create(21,14,false,Image.FORMAT_RGBA8)
	sheet.fill_rect(Rect2i(0,2,20,1),Color("c8b08c"))
	sheet.fill_rect(Rect2i(0,3,20,1),Color("6d524b"))
	sheet.fill_rect(Rect2i(5,2,11,9),Color("943b27"))
	sheet.fill_rect(Rect2i(6,3,9,7),Color("d98b4f"))
	sheet.fill_rect(Rect2i(9,4,2,5),Color("ffe189"))
	sheet.fill_rect(Rect2i(16,2,1,7),Color("943b27"))
	sheet.fill_rect(Rect2i(17,2,1,5),Color("943b27"))
	m.add_png(sheet,"Banderín",1,false,false)
	var k: int = m.k
	m.p.rig[k] = [3,-0.5,6.5,2.5,2.5]
	m.p.pivot_status[k] = "authored"
	m.p.rotation_modes[k] = 1
	m.p.rotation_modes[3] = 1
	for j in m.n():
		m.p.frames[j][3][2] = [-77.0,-62.0,-47.0,-32.0,-17.0,-2.0,13.0,28.0][j]
		m.p.frames[j][k] = [0,0,-18,32,0]
		m.p.keys[j][3] = true
		m.p.keys[j][k] = true
	m.stash()
	var angles = []
	for j in m.n():
		var row = m.p.frames[j]
		var parent = m.raster(row,3)
		var child = m.raster(row,k)
		var a: Vector2i = parent.base+m._raster_texel(parent,Vector2i(3,8))
		var b: Vector2i = child.base+m._raster_texel(child,Vector2i(2,2))
		if a!=b: angles.append(j+1)
	print("CUADROS PARA COMPARAR ",angles)
	var folder = source.get_base_dir()
	for linked in [false,true]:
		if linked and not m.set_exact_attachment(k,Vector2i(3,8),Vector2i(2,2)):
			quit(3)
			return
		var f = FileAccess.open(folder.path_join("Chispa_Banderin_"+("Con_Anclaje" if linked else "Sin_Anclaje")+".json"),FileAccess.WRITE)
		f.store_string(m.save_json())
		f.close()
	quit()
