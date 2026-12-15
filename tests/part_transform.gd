extends SceneTree
func _init(): call_deferred("run")

func drag(c,a,b,shift=false):
 var click=InputEventMouseButton.new()
 click.position=a
 click.button_index=1
 click.pressed=true
 c._gui_input(click)
 var motion=InputEventMouseMotion.new()
 motion.position=b
 motion.button_mask=1
 motion.shift_pressed=shift
 c._gui_input(motion)
 click.pressed=false
 click.position=b
 c._gui_input(click)

func run():
 var ui=load("res://main.tscn").instantiate()
 root.add_child(ui)
 await create_timer(.3).timeout
 ui.end_lesson()
 ui.reset_demo()
 var m=ui.m
 var strap=Image.create_empty(1,6,false,Image.FORMAT_RGBA8)
 strap.fill(Color.BROWN)
 m.add_png(strap,"Correa",1,false)
 var k=m.k
 ui.rebuild_ui()
 ui.change_workspace(0)
 ui.select_bone(k)
 await create_timer(.15).timeout
 var c=ui.parts_canvas
 var old=m.p.rig[k].duplicate()
 var before=m.p.png[k]
 c.choose(2)
 var h=c.handle_position(Vector2i.RIGHT)
 drag(c,h,h+Vector2.RIGHT*c.factor)
 assert(c.draft.get_size()==Vector2i(2,6) and m.images[k].get_width()==1 and ui.part_preview)
 c.accept_transform()
 assert(m.images[k].get_width()==2 and m.p.rig[k]==old)
 c.choose(1)
 drag(c,c.origin+Vector2(.5,.5)*c.factor,c.origin+Vector2(.5,5.5)*c.factor)
 assert(c.selection.size==Vector2i(1,6))
 h=c.handle_position(Vector2i.RIGHT)
 drag(c,h,h+Vector2.RIGHT*c.factor)
 assert(c.draft.get_pixel(1,2)==strap.get_pixel(0,2) and m.images[k].get_pixel(1,2).a==0)
 var key=InputEventKey.new()
 key.keycode=KEY_ESCAPE
 key.pressed=true
 root.push_input(key)
 assert(not c.draft and not ui.part_preview)
 var frames=[]
 for frame in m.n():
  frames.append(m.render(frame,true,false).get_data())
 c.choose(2)
 h=c.handle_position(Vector2i(-1,-1))
 drag(c,h,h-Vector2(2,1)*c.factor)
 c.accept_transform()
 assert(m.p.rig[k][3]==old[3]+2 and m.p.rig[k][4]==old[4]+1)
 assert(m.images[k].get_size()==Vector2i(4,7))
 for frame in m.n():
  assert(frames[frame]==m.render(frame,true,false).get_data())
 ui.undo(true)
 assert(m.p.rig[k]==old and m.images[k].get_width()==2)
 ui.undo(false)
 assert(m.images[k].get_width()==4)
 h=c.handle_position(Vector2i.LEFT)
 drag(c,h,h+Vector2.RIGHT*3*c.factor)
 assert(c.target.position.x==2)
 drag(c,c.handle_position(Vector2i.LEFT),h+Vector2.RIGHT*3*c.factor,true)
 assert(c.target.position.x==3)
 c.choose(1)
 ui.undo(true)
 ui.undo(true)
 assert(m.p.png[k]==before)
 ui.select_bone(-1)
 key.keycode=KEY_F2
 root.push_input(key)
 await process_frame
 var dialog=root.get_last_exclusive_window()
 assert(dialog!=root)
 dialog.find_children("*","LineEdit",true,false)[0].text="Origen"
 dialog.confirmed.emit()
 dialog.hide()
 assert(ui.root_label()=="Origen")
 print("PASS canvas, selection, preview, Esc, pivot, protected crop, undo/redo")
 quit()
