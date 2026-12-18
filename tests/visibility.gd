extends SceneTree

func _init():
	call_deferred("run")


func run():
	if OS.get_environment("FORJA_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await create_timer(.2).timeout
	ui.end_lesson()
	ui.reset_demo()
	var m = ui.m
	var export_pixels = m.render(0).get_data()
	var click = func(i,button): ui.toggle_bone_button(ui.tree_items[i],0,button,1)
	var eye = ui.EYE_BUTTON
	var link = ui.LINK_BUTTON
	click.call(7,eye)
	assert(m.hidden_in_preview(8) and not ui.tree_items[8].is_button_disabled(0,0))
	var links: Dictionary = m.unlocked.duplicate()
	var document: String = m.save_json()
	click.call(8,eye)
	assert(not m.hidden_in_preview(8) and m.hidden_in_preview(7))
	assert(m.unlocked == links and m.save_json() == document and m.render(0).get_data() == export_pixels)
	click.call(8,eye)
	assert(m.hidden_in_preview(8) and m.hidden_in_preview(7))
	var hidden_leg = m.render(0,true).get_data()
	click.call(7,link)
	assert(m.hidden_in_preview(7) and not m.hidden_in_preview(8))
	assert(not ui.tree_items[8].is_button_disabled(0,0))
	assert(m.render(0,true).get_data() != hidden_leg)
	click.call(8,eye)
	click.call(7,eye)
	assert(m.hidden_in_preview(8))
	click.call(8,eye)
	click.call(6,eye)
	assert(not m.hidden_in_preview(7) and not m.hidden_in_preview(8))
	click.call(7,link)
	assert(m.hidden_in_preview(7) and m.hidden_in_preview(8))
	click.call(8,link)
	assert(not m.hidden_in_preview(8) and m.hidden_in_preview(7))
	ui.all_links.pressed.emit()
	assert(m.hidden_in_preview(8))
	click.call(6,ui.BRANCH_BUTTON)
	assert(not m.hidden_in_preview(7) and not m.hidden_in_preview(8))
	click.call(6,eye)
	ui.toggle_all()
	assert(m.render(0,true).get_used_rect().size == Vector2i.ZERO)
	assert(m.render(0).get_data() == export_pixels)
	ui.toggle_all()
	assert(m.hidden.is_empty())
	print("PASS independent eye, inheritance, reattach, branch, master, export")
	quit()
