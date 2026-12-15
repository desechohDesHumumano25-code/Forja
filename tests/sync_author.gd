extends SceneTree

# Run before packaging to keep the two public credits in sync with the editor.
func _init():
	var author = preload("res://main.gd").AUTHOR
	var path = ProjectSettings.globalize_path("res://").path_join("../README.md").simplify_path()
	var rows = FileAccess.get_file_as_string(path).split("\n")
	var count = 0
	for i in rows.size():
		if rows[i].begins_with("Creado por **"):
			rows[i] = "Creado por **%s** · Código abierto bajo licencia **GPL-3.0**." % author
			count += 1
		elif rows[i].begins_with("Copyright (C) 2026 "):
			rows[i] = "Copyright (C) 2026 " + author
			count += 1
	if count != 2:
		quit(1)
		return
	var out = FileAccess.open(path, FileAccess.WRITE)
	if not out:
		quit(1)
		return
	out.store_string("\n".join(rows))
	out.close()
	quit()
