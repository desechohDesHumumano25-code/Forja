extends ConfirmationDialog
const Core=preload("res://decontam.gd")
var source:Image
var result:Image
var mask:Image
var protect:Image
var pal:Array=[]
var partial:HSlider
var opaque:HSlider
var bg:ColorPickerButton
var overlay:CheckBox
var brush:OptionButton
var radius:SpinBox
var left:TextureRect
var right:TextureRect
var status:Label
var history=[]
var timer:Timer
var stroking=false
var last=Vector2i(-1,-1)
var dirty_selection=false
var cache:Dictionary={}
var worker:Thread
var worker_mutex=Mutex.new()
var worker_cancel=false
var pending=false
var revision=0
var active_revision=-1
var overlay_material:ShaderMaterial
var selection_texture:ImageTexture
var protect_texture:ImageTexture
var displayed_image:Image
var want_estimate=false
var worker_kind="preview"

var bg_note="RGB supuesto"
signal apply_result(image:Image)
func setup(im:Image):
	bg_note=tr("RGB supuesto")
	source=im.duplicate()
	source.convert(Image.FORMAT_RGBA8)
	mask=Core.selection(source)
	title=tr("Descontaminación cromática · Experimental")
	ok_button_text=tr("Aplicar a pieza")
	cancel_button_text=tr("Cancelar")
	var box=VBoxContainer.new()
	add_child(box)
	var intro=Label.new()
	intro.text=tr("Fondo supuesto, no identificado. Corrección RGB; no modifica alfa ni pivote.")
	box.add_child(intro)
	var tools=HBoxContainer.new(); box.add_child(tools)
	button(tools,tr("Paleta PNG"),func():choose_file("palette"))
	button(tools,tr("Máscara equipo"),func():choose_file("team"))
	button(tools,tr("Selección"),func():choose_file("mask"))
	bg=ColorPickerButton.new(); bg.color=Color.GREEN; bg.edit_alpha=false; bg.custom_minimum_size.x=55
	tools.add_child(bg); bg.tooltip_text=tr("Color del fondo supuesto"); bg.color_changed.connect(func(_c):bg_note=tr("RGB indicado");schedule())
	button(tools,tr("Estimar fondo (alfa parcial)"),estimate)
	var row=HBoxContainer.new();box.add_child(row)
	partial=slider(row,tr("Alfa parcial"))
	opaque=slider(row,tr("Opacos"))
	var controls=HBoxContainer.new();box.add_child(controls)
	brush=OptionButton.new();brush.add_item(tr("Proteger"));brush.add_item(tr("Corregir"));controls.add_child(brush)
	radius=SpinBox.new();radius.min_value=1;radius.max_value=16;radius.value=2;controls.add_child(radius)
	overlay=CheckBox.new();overlay.text=tr("Ver máscara");controls.add_child(overlay);overlay.toggled.connect(func(_v):preview())
	button(controls,tr("Deshacer máscara"),func():if not history.is_empty():
		mask=history.pop_back();schedule())
	button(controls,tr("Restablecer selección"),func():history.append(mask.duplicate());mask=Core.selection(source);schedule())
	var panes=HBoxContainer.new();box.add_child(panes)
	left=pane(panes,tr("Original"))
	right=pane(panes,tr("Propuesta"))
	right.mouse_filter=Control.MOUSE_FILTER_STOP;right.gui_input.connect(paint)
	status=Label.new();box.add_child(status)
	timer=Timer.new();timer.one_shot=true;timer.wait_time=.15;add_child(timer);timer.timeout.connect(start_preview)
	confirmed.connect(func():if not pending and result!=null:apply_result.emit(result);queue_free())
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	refresh()
func button(parent:Control,label:String,action:Callable):
	var b=Button.new();b.text=label;parent.add_child(b);b.pressed.connect(action)
func slider(parent:Control,label:String)->HSlider:
	var l=Label.new();l.text=label;parent.add_child(l)
	var s=HSlider.new();s.min_value=0;s.max_value=100;s.step=1;s.custom_minimum_size.x=95;parent.add_child(s)
	var n=Label.new();n.text="0%";parent.add_child(n);s.value_changed.connect(func(v):n.text=str(int(v))+"%";schedule())
	return s
func pane(parent:Control,label:String)->TextureRect:
	var col=VBoxContainer.new();col.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(col)
	var l=Label.new();l.text=label;col.add_child(l)
	var panel=PanelContainer.new();var style=StyleBoxFlat.new();style.bg_color=Color("29303a");panel.add_theme_stylebox_override("panel",style);col.add_child(panel)
	var t=TextureRect.new();t.custom_minimum_size=Vector2(360,285);t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;panel.add_child(t)
	return t
func request_cancel():
	if worker!=null:
		worker_mutex.lock();worker_cancel=true;worker_mutex.unlock()
func stop_worker():
	if worker==null:return
	request_cancel()
	worker.wait_to_finish();worker=null
func _exit_tree():
	stop_worker()
func schedule():
	if timer==null:return
	revision+=1;want_estimate=false;request_cancel();pending=true
	get_ok_button().disabled=true
	status.text=tr("Calculando propuesta…")
	timer.start()
func start_preview():
	# Never wait for an old worker on the UI thread during normal edits.
	if worker!=null:return
	if want_estimate:
		start_estimate();return
	worker_kind="preview"
	var job=Core.begin_apply(source,mask,protect,pal,bg.color,partial.value/100.0,opaque.value/100.0,cache)
	if job.done:
		finish_preview(job.result);return
	worker_mutex.lock();worker_cancel=false;worker_mutex.unlock()
	active_revision=revision
	worker=Thread.new()
	var err=worker.start(run_job.bind(job),Thread.PRIORITY_LOW)
	if err!=OK:
		worker=null;pending=false;result=null;show_result()
func run_job(job:Dictionary):
	while not job.done:
		worker_mutex.lock();var canceled_now=worker_cancel;worker_mutex.unlock()
		if canceled_now:return null
		Core.step_apply(job,2000)
	return job.result
func _process(_dt:float):
	if worker!=null and not worker.is_alive():
		var image=worker.wait_to_finish();worker=null
		if active_revision==revision:
			if worker_kind=="estimate":finish_estimate(image)
			else:finish_preview(image)
		elif pending and timer.is_stopped() and not stroking:start_preview()
func finish_preview(image):
	result=image;pending=false;show_result()
# Synchronous path for initial zero preview and explicit laboratory checks.
func refresh():
	if timer!=null:timer.stop()
	stop_worker();pending=false
	result=Core.apply(source,mask,protect,pal,bg.color,partial.value/100.0,opaque.value/100.0,cache)
	show_result()
func show_result():
	get_ok_button().disabled=result==null
	status.text=bg_note+tr(" · Propuesta: requiere revisión") if result!=null else tr("Cargá una paleta PNG válida")
	preview()
func preview():
	if left.texture==null:left.texture=ImageTexture.create_from_image(source)
	var im=result if result!=null else source
	if displayed_image!=im:
		if right.texture!=null:right.texture.update(im)
		else:right.texture=ImageTexture.create_from_image(im)
		displayed_image=im
	if not overlay.button_pressed:
		right.material=null
		return
	if overlay_material==null:
		overlay_material=ShaderMaterial.new()
		var shader=Shader.new()
		shader.code="""shader_type canvas_item;
uniform sampler2D selection_tex : filter_nearest, repeat_disable;
uniform sampler2D protect_tex : filter_nearest, repeat_disable;
void fragment(){
 vec4 base=texture(TEXTURE,UV);
 vec3 c=floor(base.rgb*255.0+0.5);
 bool team=all(equal(c,vec3(176,0,176)))||all(equal(c,vec3(255,0,255)))||all(equal(c,vec3(255,144,255)));
 if(base.a>0.0){
  if(team||texture(protect_tex,UV).r>0.0)base.rgb=mix(base.rgb,vec3(1.0,0.55,0.0),0.55);
  else if(texture(selection_tex,UV).r>0.0)base.rgb=mix(base.rgb,vec3(0,1,1),0.45);
 }
 COLOR=base;
}"""
		overlay_material.shader=shader
	if selection_texture==null:selection_texture=ImageTexture.create_from_image(mask)
	else:selection_texture.update(mask)
	var prot=protect
	if prot==null:prot=Image.create(source.get_width(),source.get_height(),false,Image.FORMAT_L8)
	if protect_texture==null:protect_texture=ImageTexture.create_from_image(prot)
	else:protect_texture.update(prot)
	overlay_material.set_shader_parameter("selection_tex",selection_texture)
	overlay_material.set_shader_parameter("protect_tex",protect_texture)
	right.material=overlay_material

func paint(e:InputEvent):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		stroking=e.pressed
		last=Vector2i(-1,-1)
		if not stroking:
			schedule()
			dirty_selection=false
			return
		history.append(mask.duplicate())
		revision+=1;want_estimate=false;request_cancel();pending=true;get_ok_button().disabled=true;timer.stop()
		if history.size()>20:history.pop_front()
	if not stroking or not (e is InputEventMouseButton or e is InputEventMouseMotion):return
	var factor=minf(right.size.x/source.get_width(),right.size.y/source.get_height())
	var offset=(right.size-Vector2(source.get_size())*factor)/2
	var p=Vector2i(((e.position-offset)/factor).floor())
	if not Rect2i(Vector2i.ZERO,source.get_size()).has_point(p):
		last=Vector2i(-1,-1)
		return
	if last.x<0:last=p
	var steps=maxi(1,maxi(absi(p.x-last.x),absi(p.y-last.y)))
	for i in steps+1:
		var q=Vector2i(Vector2(last).lerp(Vector2(p),float(i)/steps).round())
		for dy in range(-int(radius.value),int(radius.value)+1):
			for dx in range(-int(radius.value),int(radius.value)+1):
				var at=q+Vector2i(dx,dy)
				if Rect2i(Vector2i.ZERO,source.get_size()).has_point(at) and dx*dx+dy*dy<=radius.value*radius.value and source.get_pixelv(at).a8>0:mask.set_pixelv(at,Color.BLACK if brush.selected==0 else Color.WHITE)
	last=p;dirty_selection=true
	if not pending:
		revision+=1;request_cancel();pending=true;get_ok_button().disabled=true
		timer.stop()
	if overlay.button_pressed:preview()
func choose_file(kind:String):
	var fd=FileDialog.new();fd.access=FileDialog.ACCESS_FILESYSTEM;fd.file_mode=FileDialog.FILE_MODE_OPEN_FILE;fd.add_filter("*.png","PNG");add_child(fd)
	fd.file_selected.connect(func(path):load_aux(path,kind);fd.queue_free());fd.canceled.connect(fd.queue_free);fd.popup_centered_ratio(.7)
func load_aux(path:String,kind:String)->bool:
	var im=Image.load_from_file(path)
	if im==null or im.is_empty():return false
	if kind=="palette":
		var p=Core.palette(im)
		if p.is_empty():status.text=tr("Paleta inválida");return false
		pal=p
	else:
		var m=Core.read_mask(im,source.get_size())
		if m==null:status.text=tr("Máscara inválida");return false
		if kind=="team":protect=m
		else:history.append(mask.duplicate());mask=m
	schedule();return true

func estimate():
	if source.get_width()*source.get_height()<=4096:
		finish_estimate(Core.estimate_bg(source,mask,protect))
		return
	revision+=1;want_estimate=true;request_cancel();pending=true
	get_ok_button().disabled=true;status.text=tr("Estimando fondo…")
	timer.stop()
	if worker==null:start_estimate()
func start_estimate():
	want_estimate=false;worker_kind="estimate";active_revision=revision
	worker_mutex.lock();worker_cancel=false;worker_mutex.unlock()
	worker=Thread.new()
	# Private image copies: edits cannot mutate an active estimate.
	var err=worker.start(run_estimate.bind(source.duplicate(),mask.duplicate(),protect.duplicate() if protect!=null else null),Thread.PRIORITY_LOW)
	if err!=OK:
		worker=null;pending=false;get_ok_button().disabled=true;status.text=tr("No se pudo estimar")
func run_estimate(src:Image,sel:Image,prot:Image):
	return Core.estimate_bg(src,sel,prot,func():
		worker_mutex.lock();var v=worker_cancel;worker_mutex.unlock();return v)
func finish_estimate(e):
	if e==null or not e.ok:
		# Do not enable Apply for a potentially stale correction. Refresh current settings first.
		status.text=tr("Sin muestras suficientes (%d)") % (e.count if e!=null else 0)
		if pending:
			bg_note=tr("Sin muestras suficientes (%d)") % (e.count if e!=null else 0)
			schedule()
		return
	bg.color=e.color
	bg_note=tr("RGB estimado, no verificado (%d)") % e.count
	opaque.value=0
	schedule()
