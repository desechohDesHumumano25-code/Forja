extends SceneTree

func _init(): call_deferred("run")

func run():
 if OS.get_environment("FORJA_TEST") != "1":
  quit(2)
  return
 var scene=load("res://main.tscn")
 var ui=scene.instantiate()
 root.add_child(ui)
 await create_timer(.25).timeout
 ui.end_lesson()
 ui.reset_demo()
 ui.m.p.names[2]="Guardar"
 ui.rebuild_ui()
 ui.set_language("en")
 await process_frame
 assert(ui.tr("Guardar")=="Save" and ui.language_button.text=="EN")
 assert(ui.tree_items[2].get_tooltip_text(0).begins_with("Guardar\n"))
 assert(ui.tree_items[2].get_tooltip_text(0).contains("direct child"))
 var m=ui.ui_root.get_combined_minimum_size()
 assert(m.x<=1120 and m.y<=700)
 ui.queue_free()
 await process_frame
 ui=scene.instantiate()
 root.add_child(ui)
 await create_timer(.25).timeout
 assert(ui.tr("Guardar")=="Save")
 var folder=ProjectSettings.globalize_path("user://test_languages")
 DirAccess.make_dir_recursive_absolute(folder)
 ui.languages.folder=folder
 var path=folder.path_join("fr.json")
 ui.write_text(path,JSON.stringify({"name":"Français","locale":"fr","messages":{"Guardar":"Enregistrer","%d piezas":"%s cassé"}}))
 ui.write_text(folder.path_join("bad.json"),"{broken")
 ui.reload_languages()
 assert(ui.languages.selected=="es")
 ui.set_language("fr")
 assert(ui.tr("Guardar")=="Enregistrer" and ui.tr("Archivo")=="Archivo" and ui.tr("%d piezas")=="%d piezas")
 assert(ui.languages.warnings.size()>=2)
 ui.write_text(path,JSON.stringify({"name":"Français","locale":"fr","messages":{"Guardar":"Sauver"}}))
 ui.reload_languages()
 assert(ui.tr("Guardar")=="Sauver")
 ui.set_language("es")
 print("PASS languages, persistence, reload, fallback and custom names")
 quit()
