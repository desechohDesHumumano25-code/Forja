extends SceneTree
const Model = preload("res://model.gd")
func _init():
	call_deferred("run")
func distance(a: Image,b: Image)->int:
	var x:=a.get_data()
	var y:=b.get_data()
	var n:=0
	for i in range(0,x.size(),4):
		n += int(x[i]!=y[i] or x[i+1]!=y[i+1] or x[i+2]!=y[i+2] or x[i+3]!=y[i+3])
	return n
func expect(ok:bool,msg:String)->bool:
	if not ok:
		printerr("FAIL ",msg)
	return ok
func run():
	var source:=ProjectSettings.globalize_path("res://../examples/Retoque_Calibre_45.json")
	var m:=Model.new()
	if not expect(m.install(JSON.parse_string(FileAccess.get_file_as_string(source))),"instalar ejemplo"):
		quit(1);return
	m.f=1
	m.p.frames[1][0][0]=0.12345678912345678
	var a=m.render(0)
	var b=m.render(1)
	var c=m.render(2)
	var at:=Vector2i(11,30)
	var to:=Vector2i(10,30)
	var v=b.get_pixelv(at)
	if not expect(v.a>0 and b.get_pixelv(to).a==0.,"celdas"):
		quit(1);return
	var result: String=m.retouch_frame_pixel(0,at,to)
	if not expect(result=="","API: "+result):
		quit(1);return
	var b1=m.render(1)
	var same_edge=b1.get_pixelv(to)==v and b1.get_pixelv(at).a==0. and distance(b,b1)==2
	var unchanged=distance(a,m.render(0))==0 and distance(c,m.render(2))==0
	var prior=[distance(a,b),distance(b,c)]
	var after=[distance(a,b1),distance(b1,c)]
	var improve=after.max()<prior.max() and after[0]+after[1]<prior[0]+prior[1]
	if not (expect(same_edge,"solo dos celdas, mismo color") and expect(unchanged,"cuadros adyacentes intactos") and expect(improve,"salto "+str(prior)+" -> "+str(after))):
		quit(1);return
	var reopened:=Model.new()
	if not expect(reopened.install(JSON.parse_string(m.save_json())) and distance(reopened.render(1),b1)==0,"recarga con pose decimal"):
		quit(1);return
	m.p.clean = true
	if not expect(m.retouch_frame_pixel(0,to,at)=="filters","rechaza filtro activo"):
		quit(1);return
	m.p.clean = false
	m.p.seams = true
	if not expect(m.retouch_frame_pixel(0,to,at)=="filters","rechaza costuras activas"):
		quit(1);return
	m.p.seams = false
	m.paint(0,0,Color.RED)
	if not expect(m.render(1).get_pixelv(to)==v and m.render(1).get_pixelv(at).a==0.,"pincelada lejana conserva movimiento"):
		quit(1);return
	m.p.paint = {}
	var out:=OS.get_environment("FORJA_RETOQUE_QA_OUT")
	if not out.is_empty():
		b.save_png(out.path_join("antes_cuadro2.png"))
		b1.save_png(out.path_join("despues_cuadro2.png"))
		var f:=FileAccess.open(out.path_join("Retoque_Calibre_45_Demostrado.json"),FileAccess.WRITE)
		f.store_string(m.save_json())
		f.close()
	print("PASS Calibre: ",prior," -> ",after,"; cuadros vecinos byte a byte, recarga decimal, filtros y pincelada lejana verificados")
	quit(0)
