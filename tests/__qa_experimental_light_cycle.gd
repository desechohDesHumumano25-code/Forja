extends SceneTree
func _init():
	call_deferred("run")
func run():
	var m = preload("res://model.gd").new()
	m.demo()
	var src: Array = m.p.png.duplicate()
	var before := []
	for j in m.n():
		before.append(m.render(j).get_data())
	var opts := {"assignments":{0:"metal",1:"glass",3:"wood"},"strength":1.1,"range":5,"whole_cycle":true}
	var history_before: int = m.history.size()
	var result: String = m.experimental_light_bake(Vector2(45,22),opts)
	assert(result.is_empty())
	assert(m.history.size()==history_before+1 and m.p.png==src)
	var touched := 0
	for j in m.n():
		var im: Image = m.render(j)
		assert(im.get_width()==m.w() and im.get_height()==m.h())
		if im.get_data()!=before[j]:
			touched+=1
		assert(im.get_data()==m.render(j).get_data())
	assert(touched>=2)
	var entry: Dictionary = m.experimental_light_entry(0)
	assert(not entry.is_empty())
	var id := int(entry.pixels.keys()[0])
	var p := Vector2i(id%m.w(),id/m.w())
	var raw: Image = m.render(0,false,true,-1,false)
	assert(m.experimental_light_erase(0,p))
	assert(m.render(0).get_pixelv(p)==raw.get_pixelv(p))
	assert(m.undo() and m.p.png==src and not m.experimental_light_entry(0).is_empty())
	assert(m.undo() and not m.a_has_experimental_light())
	for j in m.n():
		assert(m.render(j).get_data()==before[j])
	print("PASS: baked fixed light into ",touched," frames, one Undo for cycle, editable light pixel and immutable source.")
	quit()
