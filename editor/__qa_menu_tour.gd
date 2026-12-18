extends SceneTree
## Forja Menu Tour integration: FORJA_DRAW_TEST=1 and isolated XDG dirs.
var failures: Array[String] = []
var checks := 0
func _init() -> void:
	run.call_deferred()

func gate(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
	print(("TOUR_PASS " if ok else "TOUR_FAIL "),description)

func popup_index(popup: PopupMenu, text: String) -> int:
	for i in popup.item_count:
		if popup.get_item_text(i) == text:
			return i
	return -1

func tutorials(popup: PopupMenu, label: String) -> PopupMenu:
	var at := popup_index(popup,label)
	if at < 0:
		return null
	var submenu := popup.get_item_submenu(at)
	return popup.get_node_or_null(submenu) as PopupMenu

func key(window: Window, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	window.push_input(e)

func run() -> void:
	if OS.get_environment("FORJA_DRAW_TEST") != "1":
		quit(2)
		return
	root.size = Vector2i(1120,700)
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	for i in 6:
		await process_frame
	if ui.tutorial_step >= 0:
		ui.end_lesson()
	ui.board.grab_focus()
	var before: String = ui.m.save_json()
	var history: Array = ui.m.history.duplicate(true)
	var active_workspace: int = ui.workspace
	var help: PopupMenu = ui.menu_buttons["Ayuda"].get_popup()
	help.about_to_popup.emit()
	var menu := tutorials(help,"Tutoriales")
	gate(menu != null and menu.item_count == 2 and menu.get_item_text(0) == "Navegación" and menu.get_item_text(1) == "Capacidades", "Ayuda → Tutoriales contains only Navegación and Capacidades")
	if menu == null:
		quit(1)
		return
	menu.index_pressed.emit(0)
	await process_frame
	var tour: Window = ui.menu_tour
	gate(is_instance_valid(tour) and tour.visible and ui.tutorial_step == -1, "Navegación starts only the interactive menu tour")
	gate(tour.step == 0 and "Archivo" in tour.heading.text and "Abrir JSON" in tour.readout.text and tour.prior.disabled, "tour starts on real Archivo commands, Previous disabled")
	tour.onward.pressed.emit()
	gate(tour.step == 1 and "Editar" in tour.heading.text and "Deshacer" in tour.readout.text, "Next visits real Edit items without executing commands")
	tour.prior.pressed.emit()
	gate(tour.step == 0,"Previous is responsive")
	key(tour, KEY_RIGHT)
	gate(tour.step == 1,"Right arrow advances inside exclusive tour")	
	var names: Array = []
	var settings_index := -1
	for i in tour.pages.size():
		var name: String = tour.page_name(tour.pages[i].ord)
		names.append(name)
		if name == "Ajustes":
			settings_index = i
		tour.jump(i)
		gate(tour.nav.get_child(i).button_pressed and "solo vista previa" in tour.readout.text, name + " is highlighted with read-only menu preview")
	gate(["Archivo","Editar","Ver","Ventana","Ayuda","Idioma"].all(func(v): return v in names),"all top-bar menus are found in live Forja")
	if ui.menu_buttons.has("Ajustes"):
		gate(settings_index >= 0,"Ajustes menu is part of tour")
		tour.jump(settings_index)
		gate("tecla actual" in tour.readout.text and "Para cambiar" in tour.readout.text and "restaurar" in tour.readout.text and tour.shortcut_button.visible,"Ajustes explains finding, changing, and resetting bindings")
		tour.shortcut_button.pressed.emit()
		await process_frame
		gate(not tour.visible and ui.get_window().get_last_exclusive_window() != ui.get_window(),"Open shortcuts routes to settings without rebinding")
		var popup: Window = ui.get_window().get_last_exclusive_window()
		popup.hide()
		ui.open_menu_tour()
	key(tour, KEY_ESCAPE)
	await process_frame
	gate(not tour.visible and ui.workspace == active_workspace and ui.tutorial_step == -1 and ui.m.save_json() == before and ui.m.history == history,"Esc leaves canvas, workspace, and Undo unchanged")
	ui.set_language("en")
	help.about_to_popup.emit()
	var en := tutorials(help,"Tutorials")
	gate(en != null and en.get_item_text(0) == "Navigation" and en.get_item_text(1) == "Capabilities","English Help submenu labels follow locale")
	if en != null:
		en.index_pressed.emit(0)
		await process_frame
		gate(tour.visible and "Menu tour" in tour.title and "File" in tour.heading.text,"English independently opens the translated Navigation tour")
		tour.jump(tour.pages.size()-1)
		gate(tour.onward.text == "Done","final page offers a localized Done")
		tour.onward.pressed.emit()
		en.index_pressed.emit(1)
		await process_frame
		gate(not tour.visible and ui.tutorial_step == 0,"Capabilities still opens original five-step exercise")
		ui.end_lesson()
	gate(ui.m.save_json() == before and ui.m.history == history,"walking both tutorial paths does not edit original project")
	print("MENU_TOUR ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
