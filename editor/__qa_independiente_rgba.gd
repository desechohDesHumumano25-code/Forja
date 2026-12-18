extends SceneTree
const ANGLES := [0., 7.75, 44.99, 45., 45.01, 90., 180., 270., 360.]
const MODES := [[false,false], [true,false], [false,true], [true,true]]
const PIVOT := Vector2i(-3,16)
const SIZE := Vector2i(11,13)
const CENTER := Vector2i(39,42)
var failures: Array = []
var checks: Dictionary = {}

func _init():
	call_deferred("run")

func expect(ok: bool, key: String, context = null):
	checks[key] = int(checks.get(key, 0)) + 1
	if not ok and failures.size() < 120:
		failures.append({"test":key,"context":context})

func same(a: Image, b: Image) -> bool:
	return a != null and b != null and a.get_size() == b.get_size() and a.get_format()==b.get_format() and a.get_data()==b.get_data()

func fixture() -> Image:
	var im := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	var alpha := [1,51,127,201,254,255]
	for y in SIZE.y:
		for x in SIZE.x:
			if ((x+2*y)%5==0 and x+y>0) or (x in [4,5,6] and y in [6,7,8]):
				continue
			im.set_pixel(x,y,Color8(7+13*x,11+17*y,3+3*x+7*y,alpha[(2*x+y)%alpha.size()]))
	# Identity tests must discriminate distinct source cells even with identical RGBA.
	im.set_pixel(10,12,im.get_pixel(0,0))
	return im

func rgba_diff(want: Image, got: Image) -> Dictionary:
	var w:=want.get_data()
	var g:=got.get_data()
	var changed:=0
	var max_rgb:=0
	var alpha_changes:=0
	var by_alpha:={}
	var first:={}
	for i in range(0,w.size(),4):
		var dr:=absi(int(w[i])-int(g[i]))
		var dg:=absi(int(w[i+1])-int(g[i+1]))
		var db:=absi(int(w[i+2])-int(g[i+2]))
		var da:=absi(int(w[i+3])-int(g[i+3]))
		alpha_changes+=int(da>0)
		if maxi(maxi(dr,dg),maxi(db,da))==0:
			continue
		changed+=1
		max_rgb=maxi(max_rgb,maxi(dr,maxi(dg,db)))
		var a=str(w[i+3])
		by_alpha[a]=1+int(by_alpha.get(a,0))
		if first.is_empty():
			first={"dst":[int(i/4)%want.get_width(),int(i/4/want.get_width())],
				"source":[w[i],w[i+1],w[i+2],w[i+3]],
				"rendered":[g[i],g[i+1],g[i+2],g[i+3]]}
	return {"changed_rgba_cells":changed,"alpha_changes":alpha_changes,"max_rgb_abs_byte_error":max_rgb,"by_source_alpha":by_alpha,"first_mismatch":first}

func fire_click(ui, p: Vector2i):
	var event := InputEventMouseButton.new()
	event.pressed=true
	event.shift_pressed=true
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=ui.offset+(Vector2(p)+Vector2(.5,.5))*ui.zoom
	ui.canvas_input(event)

func run():
	if OS.get_environment("FORJA_NATIVE_GATE") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	var scene = load("res://main.tscn")
	var ui = scene.instantiate()
	root.add_child(ui)
	for z in 6:
		await process_frame
	ui.end_lesson()
	ui.blank()
	ui.change_workspace(1)
	ui.baked.button_pressed = true
	ui.checks.effects.button_pressed = true
	ui.scale_png.select(0)
	var src := fixture()
	var dir := ProjectSettings.globalize_path("user://gate-png")
	DirAccess.make_dir_recursive_absolute(dir)
	var source_path := dir.path_join("fixture-source.png")
	expect(src.save_png(source_path)==OK,"write_fixture")
	ui.file_action(source_path,"add")
	var m = ui.m
	var k: int = m.k
	expect(m.images.size()==1 and m.p.sizes[k]==1 and same(m.images[k],src),"editor_import_source")
	m.p.rig[k] = [-1,CENTER.x,CENTER.y,PIVOT.x,PIVOT.y]
	m.p.origin = [0,0]
	m.p.clean = false
	m.p.seams = false
	m.p.rotation_modes[k] = 1
	m.p.paint = {}
	var n_visible:=0
	var n_partial:=0
	for y in SIZE.y:
		for x in SIZE.x:
			var a:=src.get_pixel(x,y).a
			n_visible+=int(a>0.)
			n_partial+=int(a>0. and a<1.)
	var results: Array = []
	for mode in MODES:
		var local_flip:bool=mode[0]
		var world_flip:bool=mode[1]
		m.p.west=world_flip
		var row = m.p.frames[m.f]
		row[k][4] = local_flip
		var zero_data: PackedByteArray = []
		for angle in ANGLES:
			var before:=failures.size()
			row[k][2] = angle
			ui.update_view()
			var ctx:=str([angle,local_flip,world_flip])
			var p = m.raster(row,k)
			expect(p.pivot==PIVOT and p.extent==SIZE and p.flip==(local_flip!=world_flip),"plan",ctx)
			expect(m.rotation_kind(k,p)==1,"exact_kind",ctx)
			var mapping = m.pixel_map(p)
			var expected:=Image.create(m.w(),m.h(),false,Image.FORMAT_RGBA8)
			var world_bound:=Rect2i(Vector2i.ZERO,expected.get_size())
			var occupied := {}
			var full_mapping := {}
			var partial_dest := Vector2i(-1,-1)
			var transparent_dest:=Vector2i(-1,-1)
			for y in SIZE.y:
				for x in SIZE.x:
					var source := Vector2i(x,y)
					var index := y*SIZE.x+x
					var dest:Vector2i=p.base+m._raster_texel(p,source)
					var c:=src.get_pixelv(source)
					var detail:=ctx+" src="+str(source)+" dst="+str(dest)
					expect(world_bound.has_point(dest) and not full_mapping.has(dest),"all_texels_unique_and_in_bounds",detail)
					expect(Vector2i(mapping[1][index])==source and Vector2i(mapping[0][index])+p.base==dest,"forward_plan_matches_pixel_map",detail)
					expect(m.source_at(p,dest)==source,"inverse_id",detail)
					full_mapping[dest]=true
					if fposmod(float(angle),90.)==0.:
						var exact_center:Vector2=m.art(row,k)*(Vector2(source)+Vector2(.5,.5))
						expect(Vector2i(exact_center.floor())==dest,"independent_cardinal_coordinates",detail)
					if c.a>0.:
						occupied[dest]=true
						expected.set_pixelv(dest,c)
						expect(m.hit(Vector2(dest)+Vector2(.5,.5))==k,"model_hits_visible_including_partial",detail)
						if c.a<.01:
							partial_dest=dest
					else:
						transparent_dest=dest
						expect(m.hit(Vector2(dest)+Vector2(.5,.5))==-1,"model_rejects_transparent_texels",detail)
			expect(occupied.size()==n_visible,"visible_pixel_count",ctx)
			var final:Image=m.render(m.f)
			var preview:Image=m.render(m.f,true,ui.checks.effects.button_pressed)
			var provenance:=rgba_diff(expected,final)
			if not provenance.first_mismatch.is_empty():
				var pxy:Array=provenance.first_mismatch.dst
				var sxy:Vector2i=m.source_at(p,Vector2i(pxy[0],pxy[1]))
				provenance.first_mismatch["src_xy"]=[sxy.x,sxy.y]
				provenance.first_mismatch["src_row_major_id"]=sxy.y*SIZE.x+sxy.x
			expect(provenance.changed_rgba_cells==0,"render_preserves_exact_source_rgba8",ctx)
			expect(provenance.alpha_changes==0,"render_preserves_source_alpha_and_silhouette",ctx)
			var direct_blend:=Image.create(m.w(),m.h(),false,Image.FORMAT_RGBA8)
			direct_blend.blend_rect(expected,world_bound,Vector2i.ZERO)
			expect(not same(direct_blend,expected),"legacy_blend_control_reproduces_rgb_loss",ctx)
			var direct_copy:=Image.create(m.w(),m.h(),false,Image.FORMAT_RGBA8)
			direct_copy.blit_rect(expected,world_bound,Vector2i.ZERO)
			expect(same(direct_copy,expected),"direct_copy_control_preserves_rgba",ctx)
			expect(same(preview,final),"model_preview_matches_final",ctx)
			if angle==0.:
				zero_data=final.get_data()
			if angle==360.:
				expect(final.get_data()==zero_data,"zero_matches_360",ctx)
			var visual:Image=ui.texture_for(m.f).get_image()
			var readback := visual!=null and not visual.is_empty()
			if readback:
				expect(same(visual,final),"editor_texture_readback_matches_final",ctx)
			ui.choose_piece(-1)
			fire_click(ui,transparent_dest)
			expect(ui.root_mode,"editor_click_transparent_keeps_root",ctx)
			fire_click(ui,partial_dest)
			expect(not ui.root_mode and ui.m.k==k and not ui.continuous(),"editor_click_alpha1_selects_exact_piece",ctx)
			var path:=dir.path_join("g%s-local%s-oeste%s.png"%[str(angle),int(local_flip),int(world_flip)])
			ui.file_action(path,"png")
			var decoded:=Image.load_from_file(path)
			if decoded!=null:
				decoded.convert(Image.FORMAT_RGBA8)
			expect(same(final,decoded),"editor_export_png_rgba_file_roundtrip",ctx)
			# Use the editor's real add/import path, with a fresh project. Swap back
			# to the original fixture model rather than altering any editable project.
			ui.blank()
			ui.scale_png.select(0)
			ui.file_action(path,"add")
			expect(same(final,ui.m.images[ui.m.k]),"editor_import_png_keeps_rgba",ctx)
			ui.m=m
			ui.rebuild_ui()
			results.append({"angle":angle,"local_flip":local_flip,"west":world_flip,"case_passed":before==failures.size(),"texture_readback":readback,"source_rgba_difference":provenance})
	var versions := Engine.get_version_info()
	var report:Dictionary={"godot":versions.string,"platform":OS.get_name(),
		"scope":"Production model.gd and main.tscn copied, Linux headless. Exacta 1x of isolated one-piece fixture. No experimental assignment kernel, GPU screenshot/monitor, composition with overlaps, Windows, or changed anchoring.",
		"pivot":[PIVOT.x,PIVOT.y],"source_size":[SIZE.x,SIZE.y],"source_visible":n_visible,"source_partial_alpha":n_partial,
		"poses":results.size(),"checks":checks,"failures":failures,"results":results}
	var out:=FileAccess.open("../resultado.json",FileAccess.WRITE)
	if out == null:
		push_error("No se pudo escribir el informe: %s" % FileAccess.get_open_error())
		quit(5)
		return
	out.store_string(JSON.stringify(report,"  "))
	out.close()
	print(JSON.stringify({"godot":versions.string,"poses":results.size(),"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

