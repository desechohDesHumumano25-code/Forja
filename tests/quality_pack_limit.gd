extends SceneTree
func _init():
	call_deferred("run")
func run():
	var folder = OS.get_cmdline_user_args()[0]
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for j in 6:
		await process_frame
	ui.end_lesson()
	var m = ui.m
	m.p.W = 16
	m.p.H = 16
	var before = JSON.stringify(m.p)
	var success = m.pack(folder,"IDLE")
	for name in ["IDLE.tres","IDLE.tscn","IDLE_godot.json","IDLE_hoja_nativa.png","IDLE_mascara_equipo.png"]:
		var f = FileAccess.open(folder.path_join(name),FileAccess.READ)
		print("FILE ",name," ",f.get_length() if f else -1)
		if f:
			f.close()
	print("PACK SUCCESS=",success," ORIGINAL_UNCHANGED=",before==JSON.stringify(m.p))
	quit()
