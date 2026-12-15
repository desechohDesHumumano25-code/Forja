extends RefCounted

# The source strings are the Spanish fallback. Read files only at startup or reload.
var folder: String
var selected := "es"
var names := {"es":"Español"}
var packs := {}
var warnings := PackedStringArray()
var active: Translation
var spec := RegEx.new()
var code := RegEx.new()


func _init():
	spec.compile("%(?:%|[0-9]{0,2}(?:[.][0-9]{1,2})?[dfs])")
	code.compile("^[a-z]{2,3}(?:_[A-Za-z]{2,4})?$")
	folder = OS.get_executable_path().get_base_dir().path_join("Idiomas")
	if OS.has_feature("editor") and not DirAccess.dir_exists_absolute(folder):
		folder = ProjectSettings.globalize_path("res://").path_join("../Idiomas").simplify_path()
	if OS.get_environment("FORJA_TEST") == "1" and OS.get_environment("FORJA_LANG_DIR").is_absolute_path():
		folder = OS.get_environment("FORJA_LANG_DIR")


func formats(value: String):
	var tokens = []
	for hit in spec.search_all(value):
		tokens.append(hit.get_string())
	return tokens


func scan():
	names = {"es":"Español"}
	packs.clear()
	warnings.clear()
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() != "json":
			continue
		var path = folder.path_join(file)
		var stream = FileAccess.open(path,FileAccess.READ)
		if not stream or stream.get_length() > 2097152:
			warnings.append(file)
			continue
		var json = JSON.new()
		if json.parse(stream.get_as_text()) != OK:
			warnings.append(file + " L" + str(json.get_error_line()))
			continue
		var data = json.data
		if not data is Dictionary or not data.get("messages") is Dictionary or not data.get("name") is String or not data.get("locale") is String:
			warnings.append(file)
			continue
		var locale = data.locale
		if not code.search(locale) or data.name.strip_edges().is_empty() or packs.has(locale):
			warnings.append(file)
			continue
		var messages = {}
		for src in data.messages:
			var value = data.messages[src]
			if not value is String or value.strip_edges().is_empty():
				continue
			if src.is_empty() or formats(src) != formats(value) or value.count("%") != src.count("%"):
				warnings.append(file + " · " + src.left(32))
				continue
			if value != src:
				messages[src] = value
		packs[locale] = messages
		names[locale] = data.name.strip_edges().left(40)


func activate(locale):
	if not names.has(locale):
		locale = "es"
	clear()
	selected = locale
	var messages = packs.get(locale,{})
	if not messages.is_empty():
		active = Translation.new()
		active.locale = locale
		for src in messages:
			active.add_message(src, messages[src])
		TranslationServer.add_translation(active)
	TranslationServer.set_locale(locale)


func clear():
	if active:
		TranslationServer.remove_translation(active)
		active = null
