extends RefCounted

const CONFIG := "user://shortcuts.cfg"
const CTRL := KEY_MASK_CTRL
const ALT := KEY_MASK_ALT
const SHIFT := KEY_MASK_SHIFT
const META := KEY_MASK_META
const DEV := CTRL | ALT | SHIFT | KEY_F12
# ID, ES, EN, category (ES / EN), canonical chord, primary, optional aliases.
const DEFINITIONS := [
	["move","Mover","Move",0,KEY_M,KEY_M,[]],
	["rotate","Girar","Rotate",0,KEY_R,KEY_R,[KEY_G]],
	["pivot","Eje / pivote","Axis / pivot",0,KEY_P,KEY_E,[]],
	["depth","Profundidad","Depth",0,KEY_D,KEY_P,[]],
	["ik","Cinemática inversa","Inverse kinematics",0,KEY_I,KEY_I,[]],
	["pan","Mover vista","Pan view",0,KEY_V,KEY_V,[]],
	["pencil","Pincel","Brush",0,KEY_N,KEY_N,[]],
	["eraser","Goma","Eraser",0,KEY_U,KEY_U,[]],
	["tip_square","Punta cuadrada","Square tip",0,CTRL|ALT|KEY_1,CTRL|ALT|KEY_1,[]],
	["tip_round","Punta redonda","Round tip",0,CTRL|ALT|KEY_2,CTRL|ALT|KEY_2,[]],
	["tip_dither","Punta tramada","Dithered tip",0,CTRL|ALT|KEY_3,CTRL|ALT|KEY_3,[]],
	["flip","Reflejar pieza","Flip part",0,KEY_F,KEY_F,[]],
	["flip_all","Vista oeste","Mirror preview",0,SHIFT|KEY_F,SHIFT|KEY_F,[]],
	["rotate_left","Girar −1°","Rotate −1°",0,KEY_Q,KEY_Q,[]],
	["rotate_right","Girar +1°","Rotate +1°",0,KEY_E,KEY_W,[]],
	["pin_ik","Fijar IK","Pin IK",0,SHIFT|KEY_I,SHIFT|KEY_I,[]],
	["duplicate_pixels","Duplicar píxeles","Duplicate pixels",0,CTRL|KEY_D,CTRL|KEY_D,[]],
	["cut_pixels","Cortar píxeles","Cut pixels",0,CTRL|KEY_X,CTRL|KEY_X,[]],
	["undo","Deshacer","Undo",1,CTRL|KEY_Z,CTRL|KEY_Z,[]],
	["redo","Rehacer","Redo",1,CTRL|KEY_Y,CTRL|KEY_Y,[CTRL|SHIFT|KEY_Z]],
	["new","Nuevo proyecto","New project",1,CTRL|KEY_N,CTRL|KEY_N,[]],
	["open","Abrir proyecto","Open project",1,CTRL|KEY_O,CTRL|KEY_O,[]],
	["save","Guardar proyecto","Save project",1,CTRL|KEY_S,CTRL|KEY_S,[]],
	["save_as","Guardar como","Save as",1,CTRL|SHIFT|KEY_S,CTRL|SHIFT|KEY_S,[]],
	["reload","Recargar proyecto","Reload project",1,KEY_F5,KEY_F5,[]],
	["example","Cargar ejemplo","Load example",1,CTRL|ALT|KEY_L,CTRL|ALT|KEY_L,[]],
	["mcp","Carpeta MCP","MCP folder",1,CTRL|KEY_M,CTRL|KEY_M,[]],
	["export","Exportar ciclo","Export cycle",1,CTRL|KEY_E,CTRL|KEY_E,[]],
	["png","Exportar cuadro PNG","Export frame PNG",1,CTRL|SHIFT|KEY_E,CTRL|SHIFT|KEY_E,[]],
	["add_png","Añadir PNG","Add PNG",1,CTRL|KEY_I,CTRL|KEY_I,[]],
	["replace","Reemplazar PNG","Replace PNG",1,CTRL|SHIFT|KEY_I,CTRL|SHIFT|KEY_I,[]],
	["remove_part","Quitar pieza","Remove part",1,CTRL|KEY_DELETE,CTRL|KEY_DELETE,[]],
	["copy","Copiar pose, pieza o píxeles","Copy pose, part or pixels",1,CTRL|KEY_C,CTRL|KEY_C,[]],
	["paste","Pegar pose, pieza o píxeles","Paste pose, part or pixels",1,CTRL|KEY_V,CTRL|KEY_V,[]],
	["copy_channel","Copiar canal","Copy channel",1,CTRL|SHIFT|KEY_C,CTRL|SHIFT|KEY_C,[]],
	["paste_channel","Pegar canal","Paste channel",1,CTRL|SHIFT|KEY_V,CTRL|SHIFT|KEY_V,[]],
	["resize_canvas","Aplicar tamaño de lienzo","Apply canvas size",1,CTRL|ALT|KEY_T,CTRL|ALT|KEY_T,[]],
	["load_palette","Cargar paleta GPL","Import GPL palette",1,CTRL|ALT|KEY_G,CTRL|ALT|KEY_G,[]],
	["clean_palette","Paleta y limpieza","Palette and cleanup",1,SHIFT|KEY_P,SHIFT|KEY_P,[]],
	["play","Reproducir / Pausar","Play / Pause",2,KEY_SPACE,KEY_SPACE,[]],
	["previous","Cuadro anterior","Previous frame",2,KEY_J,KEY_J,[KEY_COMMA]],
	["next","Cuadro siguiente","Next frame",2,KEY_L,KEY_L,[KEY_PERIOD]],
	["loop","Bucle","Loop",2,KEY_B,KEY_B,[]],
	["ghost","Cuadro anterior superpuesto","Onion skin",2,KEY_A,KEY_A,[]],
	["add_key","Añadir clave","Add key",2,KEY_K,KEY_K,[]],
	["delete","Quitar clave o píxeles seleccionados","Delete key or selected pixels",2,KEY_DELETE,KEY_DELETE,[]],
	["cycles","Organizar ciclos","Manage cycles",2,KEY_F4,KEY_F4,[]],
	["resize_cycle","Convertir 8 ↔ 40 cuadros","Convert 8 ↔ 40 frames",2,SHIFT|KEY_D,SHIFT|KEY_D,[]],
	["save_cycle","Guardar ciclo","Save cycle",2,CTRL|ALT|KEY_S,CTRL|ALT|KEY_S,[]],
	["load_cycle","Cargar ciclo","Load cycle",2,CTRL|ALT|KEY_O,CTRL|ALT|KEY_O,[]],
	["poses","Aplicar poses por texto","Apply poses from text",2,CTRL|KEY_B,CTRL|KEY_B,[]],
	["rename","Renombrar pieza","Rename part",3,KEY_F2,KEY_F2,[]],
	["retouch","Abrir / cerrar Retoque","Open / close Retouch",3,KEY_F3,KEY_F3,[]],
	["search","Buscar pieza","Find part",3,CTRL|KEY_F,CTRL|KEY_F,[]],
	["rig","Mostrar / ocultar RIG","Show / hide Rig",3,KEY_F6,KEY_F6,[]],
	["properties","Mostrar / ocultar Propiedades","Show / hide Properties",3,KEY_F7,KEY_F7,[]],
	["timeline","Mostrar / ocultar Claves","Show / hide Keys",3,KEY_F8,KEY_F8,[]],
	["theme","Cambiar tema","Change theme",3,KEY_T,KEY_T,[]],
	["panels","Alternar paneles","Toggle panels",3,KEY_TAB,KEY_TAB,[]],
	["sides","Alternar laterales","Toggle side panels",3,SHIFT|KEY_TAB,SHIFT|KEY_TAB,[]],
	["grid","Cuadrícula de píxeles","Pixel grid",3,KEY_H,KEY_H,[]],
	["center","Guía del centro","Center guide",3,KEY_C,KEY_C,[]],
	["fit","Encuadrar","Fit view",3,KEY_HOME,KEY_HOME,[]],
	["zoom_in","Acercar","Zoom in",3,KEY_PLUS,KEY_PLUS,[KEY_EQUAL,KEY_KP_ADD,SHIFT|KEY_EQUAL,SHIFT|KEY_PLUS]],
	["zoom_out","Alejar","Zoom out",3,KEY_MINUS,KEY_MINUS,[KEY_KP_SUBTRACT]],
	["shortcuts","Ajustes de atajos","Shortcut settings",3,KEY_F1,KEY_F1,[]],
	["accept","Confirmar / plegar rama","Confirm / fold branch",4,KEY_ENTER,KEY_ENTER,[KEY_KP_ENTER]],
	["left","Mover a la izquierda / navegar RIG","Move left / navigate Rig",4,KEY_LEFT,KEY_LEFT,[]],
	["right","Mover a la derecha / navegar RIG","Move right / navigate Rig",4,KEY_RIGHT,KEY_RIGHT,[]],
	["up","Mover arriba / navegar RIG","Move up / navigate Rig",4,KEY_UP,KEY_UP,[]],
	["down","Mover abajo / navegar RIG","Move down / navigate Rig",4,KEY_DOWN,KEY_DOWN,[]],
	["outdent","Subir rama de nivel","Outdent branch",4,ALT|KEY_LEFT,ALT|KEY_LEFT,[]],
	["indent","Anidar rama","Indent branch",4,ALT|KEY_RIGHT,ALT|KEY_RIGHT,[]],
	["order_up","Subir rama en el orden","Move branch up",4,ALT|KEY_UP,ALT|KEY_UP,[]],
	["order_down","Bajar rama en el orden","Move branch down",4,ALT|KEY_DOWN,ALT|KEY_DOWN,[]]
]

var rows: Array[Dictionary] = []
var records: Dictionary = {}
var stored: Dictionary = {}
var by_chord: Dictionary = {}
var canonical_ids: Dictionary = {}
var config_path := CONFIG

func _init(path: String = CONFIG) -> void:
	config_path = path
	var list := DEFINITIONS.duplicate()
	for j in 6:
		list.append(["section_" + str(j+1),"Alternar sección %d" % (j+1),"Toggle section %d" % (j+1),3,ALT|(KEY_1+j),ALT|(KEY_1+j),[]])
	for j in 9:
		list.append(["frame_" + str(j+1),"Seleccionar cuadro %d" % (j+1),"Select frame %d" % (j+1),2,KEY_1+j,KEY_1+j,[KEY_KP_1+j]])
	for entry in list:
		var row := {"id":entry[0],"es":entry[1],"en":entry[2],"group":entry[3],"canonical":entry[4],"default":entry[5],"legacy":entry[6]}
		rows.append(row)
		records[row.id] = row
		canonical_ids[row.canonical] = row.id
	reload()

static func chord(event: InputEventKey) -> int:
	return int(event.keycode if event.keycode else event.physical_keycode) | int(event.get_modifiers_mask())

func binding(id: String) -> int:
	if not records.has(id):
		return 0
	return int(stored.get(id,records[id].default))

func ids_for(value: int) -> String:
	return str(by_chord.get(value,""))

func label(id: String) -> String:
	return chord_label(binding(id))

static func chord_label(value: int) -> String:
	return OS.get_keycode_string(value) if value != 0 else "—"

func allowed(value: int) -> bool:
	var key := value & KEY_CODE_MASK
	return key != 0 and key not in [KEY_ESCAPE,KEY_UNKNOWN,KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META,KEY_CAPSLOCK,KEY_NUMLOCK,KEY_SCROLLLOCK] and value != DEV and value != (ALT|KEY_F4)

func conflict(id: String, value: int) -> String:
	if not allowed(value):
		return "@reserved"
	var taken := ids_for(value)
	if taken == id:
		return ""
	return taken

func rebuild() -> void:
	by_chord.clear()
	for row in rows:
		by_chord[binding(row.id)] = row.id
	for row in rows:
		if stored.has(row.id):
			continue
		for alias in row.legacy:
			if not by_chord.has(alias):
				by_chord[alias] = row.id

func reload() -> void:
	stored.clear()
	rebuild()
	var cfg := ConfigFile.new()
	if cfg.load(config_path) != OK or not cfg.has_section("actions"):
		return
	# Establish all explicit assignments together so a departed default is not
	# falsely treated as a conflict while reading a previously validated file.
	var next: Dictionary = {}
	var used: Dictionary = {}
	for row in rows:
		var value: int = int(cfg.get_value("actions",row.id,row.default))
		if not allowed(value) or used.has(value):
			rebuild()
			return
		used[value] = true
		if value != row.default:
			next[row.id] = value
	stored = next
	rebuild()

func set_binding(id: String, value: int) -> bool:
	if not records.has(id) or not conflict(id,value).is_empty():
		return false
	var old := stored.duplicate()
	if value == records[id].default:
		stored.erase(id)
	else:
		stored[id] = value
	rebuild()
	if not write():
		stored = old
		rebuild()
		return false
	return true

func reset_all() -> bool:
	var old := stored.duplicate()
	stored.clear()
	rebuild()
	if not write():
		stored = old
		rebuild()
		return false
	return true

func write() -> bool:
	var cfg := ConfigFile.new()
	for id in stored:
		cfg.set_value("actions",id,stored[id])
	var tmp := config_path + ".tmp"
	if cfg.save(tmp) != OK:
		return false
	var err := DirAccess.rename_absolute(tmp,config_path)
	if err != OK:
		DirAccess.remove_absolute(tmp)
	return err == OK

func remap(event: InputEventKey, editing_text: bool = false) -> InputEventKey:
	var raw := chord(event)
	var id := ids_for(raw)
	if editing_text and (id not in ["save","save_as"] or raw & (CTRL | META) == 0):
		return event
	if raw & KEY_CODE_MASK in [KEY_ESCAPE,KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META]:
		return event
	if id.is_empty():
		return null
	var canonical: int = records[id].canonical
	# The historical redo handler treats Ctrl+Shift+Z and Ctrl+Y as redo.
	if raw == canonical:
		return event
	var translated := event.duplicate() as InputEventKey
	translated.keycode = canonical & KEY_CODE_MASK
	translated.physical_keycode = translated.keycode
	translated.ctrl_pressed = canonical & CTRL != 0
	translated.alt_pressed = canonical & ALT != 0
	translated.shift_pressed = canonical & SHIFT != 0
	translated.meta_pressed = canonical & META != 0
	return translated
