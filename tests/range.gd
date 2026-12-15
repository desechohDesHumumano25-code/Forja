extends SceneTree
var ui
func _init():call_deferred("run")
func click(frame,extend=false):
 for down in [true,false]:
  var e=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT
  e.pressed=down
  e.shift_pressed=extend
  e.position=Vector2(180+(frame-.5)*ui.col_width(),ui.track_scroll.scroll_vertical+10)
  ui.track_input(e)
func key(code):
 var e=InputEventKey.new()
 e.keycode=code
 e.pressed=true
 root.push_input(e,true)
func run():
 if OS.get_environment("FORJA_TEST")!="1":quit(2);return
 ui=load("res://main.tscn").instantiate()
 root.add_child(ui)
 await create_timer(.3).timeout
 ui.end_lesson()
 ui.reset_demo()
 ui.change_workspace(1)
 var m=ui.m
 for j in 8:m.p.keys[j].fill(true)
 var initial=m.p.frames.duplicate(true)
 var curves=m.p.curves.duplicate(true)
 click(2)
 click(5,true)
 assert(ui.range_label()=="F2–F5" and ui.selected_column==4)
 await process_frame
 key(KEY_DELETE)
 for j in 8:
  assert(not m.p.keys[j].has(j>=1 and j<=4))
 assert(m.n()==8)
 ui.undo(true)
 assert(m.p.frames==initial and m.p.curves==curves)
 for j in 8:assert(not m.p.keys[j].has(false))
 click(5)
 click(1,true)
 click(2,true)
 assert(ui.range_label()=="F2–F5")
 key(KEY_ESCAPE)
 assert(ui.selected_column==-1)
 click(5)
 click(2,true)
 ui.hotkeys["Quitar"].pressed.emit()
 for j in 8:assert(not m.p.keys[j].has(j>=1 and j<=4))
 var size=m.history.size()
 click(2)
 click(5,true)
 key(KEY_DELETE)
 assert(size==m.history.size())
 ui.undo(true)
 ui.select_bone(12)
 ui.freeze_piece()
 var fixed=m.world(m.p.frames[0],12)
 click(2)
 click(5,true)
 ui.set_key(false)
 for j in range(1,5):assert(not m.p.keys[j].has(true))
 assert(m.install(JSON.parse_string(m.save_json())))
 for row in m.p.frames: assert(m.world(row,12).origin.distance_to(fixed.origin)<.0001)
 print("PASS Shift F2-F5, reverse, Esc, Delete, Quitar, undo, empty")
 quit()
