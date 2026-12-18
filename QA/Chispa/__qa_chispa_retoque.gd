extends SceneTree
const Model=preload("res://model.gd")
func _init(): call_deferred("run")
func d(a:Image,b:Image)->int:
	var aa:=a.get_data()
	var bb:=b.get_data()
	var n:=0
	for i in range(0,aa.size(),4):
		n+=int(aa[i]!=bb[i] or aa[i+1]!=bb[i+1] or aa[i+2]!=bb[i+2] or aa[i+3]!=bb[i+3])
	return n
func linked(m,j:int)->bool:
	var row=m.p.frames[j]
	var a=m.raster(row,3)
	var b=m.raster(row,14)
	return a.base+m._raster_texel(a,Vector2i(3,8))==b.base+m._raster_texel(b,Vector2i(2,2))
func inside(im: Image, c: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO,im.get_size()).has_point(c)
func neighbors_ok(im:Image,c:Vector2i,to:Vector2i)->bool:
	var connected:=0
	for dy in range(-1,2):
		for dx in range(-1,2):
			var nb:=c+Vector2i(dx,dy)
			if nb==c or not inside(im,nb) or im.get_pixelv(nb).a<=0.:
				continue
			connected+=1
			if maxi(absi(nb.x-to.x),absi(nb.y-to.y))>1:
				return false
	return connected>0
func gain(a:Image, at:Vector2i, to:Vector2i, col:Color)->int:
	var empty:=Color(0,0,0,0)
	return int(a.get_pixelv(at)!=col)+int(a.get_pixelv(to)!=empty)-int(a.get_pixelv(at)!=empty)-int(a.get_pixelv(to)!=col)
# The exported sheet must preserve the correction in exactly one cell.
func sheet_matches_frames(m, folder: String, original: Array, edited: int, final: Image) -> bool:
	if not m.pack(folder):
		return false
	var prefix: String=m.export_prefix()
	var meta=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(prefix+"_godot.json")))
	if not meta is Dictionary or meta.get("cuadros_exportados")!=original.size():
		return false
	var sheet=Image.load_from_file(folder.path_join(meta.archivo_hoja))
	if sheet==null or sheet.get_format()!=Image.FORMAT_RGBA8:
		return false
	var cols: int=meta.grilla.columnas
	if cols<1:
		return false
	for j in original.size():
		var pos:=Vector2i(j%cols*m.w(),floori(float(j)/cols)*m.h())
		var cell:=sheet.get_region(Rect2i(pos,Vector2i(m.w(),m.h())))
		var expected: Image=final if j==edited else original[j]
		if cell.get_data()!=expected.get_data():
			return false
	return true

func run():
	var out:=OS.get_environment("FORJA_CHISPA_QA")
	var path:=out.path_join("examples/Chispa_Banderin_Con_Anclaje.json")
	var bytes:=FileAccess.get_file_as_string(path)
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	for frame in 6:
		await process_frame
	ui.end_lesson()
	var reports:=[]
	for clip_index in [0,1]:
		var m:=Model.new()
		if not m.install(JSON.parse_string(bytes)):
			quit(2);return
		m.activate(clip_index)
		var imgs:=[]
		for j in m.n():
			imgs.append(m.render(j))
		var cand:=[]
		for j in m.n():
			m.f=j
			var im:Image=imgs[j]
			var bef:Image=imgs[posmod(j-1,m.n())]
			var aft:Image=imgs[(j+1)%m.n()]
			var pk:=Vector2i(d(bef,im),d(im,aft))
			var row=m.p.frames[j]
			for piece in [3,14]:
				var plan=m.raster(row,piece)
				var src:Image=m.images[piece]
				for y in src.get_height():
					for x in src.get_width():
						var texel:=Vector2i(x,y)
						var col:=src.get_pixelv(texel)
						if col.a<=0. or m._retouch_is_grip(piece,texel):
							continue
						var cell:Vector2i=plan.base+m._raster_texel(plan,texel)
						if not inside(im,cell) or im.get_pixelv(cell)!=col or m.hit(Vector2(cell)+Vector2(.5,.5))!=piece:
							continue
						for dy in range(-1,2):
							for dx in range(-1,2):
								var dst:=cell+Vector2i(dx,dy)
								if not inside(im,dst) or im.get_pixelv(dst).a>0. or not neighbors_ok(im,cell,dst):
									continue
								var revised:=pk-Vector2i(gain(bef,cell,dst,col),gain(aft,cell,dst,col))
								cand.append({"j":j,"piece":piece,"from":cell,"to":dst,"before":pk,"after":revised,"score":maxi(pk.x,pk.y)-maxi(revised.x,revised.y),"sum_gain":pk.x+pk.y-revised.x-revised.y})
		cand.sort_custom(func(a,b): return a.score>b.score if a.score!=b.score else a.sum_gain>b.sum_gain)
		var result:={}
		for o in cand:
			m.f=o.j
			var prior:=m.history.size()
			if m.retouch_frame_pixel(o.piece,o.from,o.to)!="":
				continue
			var final: Image=m.render(o.j)
			var unchanged:=0
			var anchored:=0
			for q in m.n():
				unchanged+=int(q!=o.j and m.render(q).get_data()==imgs[q].get_data())
				anchored+=int(linked(m,q))
			ui.m=m
			ui.rebuild_ui()
			ui.change_workspace(2)
			ui.scale_png.select(0)
			ui.m.f=o.j
			ui.update_view()
			var view:Image=ui.texture_for(o.j).get_image()
			var png_path:=out.path_join("Chispa_QA_%d.png"%clip_index)
			ui.file_action(png_path,"png")
			var png=Image.load_from_file(png_path)
			var project_path:=out.path_join("Chispa_Proyecto_%d.json"%clip_index)
			if FileAccess.file_exists(project_path):
				DirAccess.remove_absolute(project_path)
			ui.file_action(project_path,"save")
			var reopened:=Model.new()
			var saved_data=JSON.parse_string(FileAccess.get_file_as_string(project_path)) if FileAccess.file_exists(project_path) else null
			var reopened_ok=saved_data is Dictionary and reopened.install(saved_data) and reopened.render(o.j).get_data()==final.get_data()
			var sheet_ok: bool=reopened_ok and sheet_matches_frames(reopened,out.path_join("Chispa_Plancha_%d"%clip_index),imgs,o.j,final)
			var prior_color: Color=imgs[o.j].get_pixelv(o.from)
			var undo_history:=m.history.size()==prior+1
			m.undo(true)
			var undo_ok=m.render(o.j).get_data()==imgs[o.j].get_data()
			m.undo(false)
			var redo_ok=m.render(o.j).get_data()==final.get_data()
			var exact=d(final,imgs[o.j])==2 and prior_color==final.get_pixelv(o.to) and final.get_pixelv(o.from).a==0.
			var parity=png!=null and png.get_data()==view.get_data() and view.get_data()==final.get_data()
			result={"cycle":m.p.name,"frame":o.j+1,"pza":m.p.names[o.piece],"color":prior_color.to_html(true), "from_cell":str(o.from),"to_cell":str(o.to),"untouched":unchanged,"anchored":anchored,"exact":exact,"png":parity,"sheet":sheet_ok,"reopen":reopened_ok,"undo":undo_ok and undo_history,"redo":redo_ok,"delta_before":str(o.before),"delta_after":str(o.after),"accepted":exact and parity and sheet_ok and reopened_ok and undo_ok and redo_ok and undo_history and unchanged==m.n()-1 and anchored==m.n()}
			break
		if result.is_empty():
			result={"cycle":m.p.name,"accepted":false,"candidates":cand.size()}
		reports.append(result)
		print("CHISPA_REAL ",JSON.stringify(result))
	quit(0 if reports.all(func(x):return x.accepted) else 1)
