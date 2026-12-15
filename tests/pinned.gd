extends SceneTree
func _init(): call_deferred("run")
func run():
 if OS.get_environment("FORJA_TEST")!="1": quit(2);return
 var ui=load("res://main.tscn").instantiate()
 root.add_child(ui)
 await create_timer(.3).timeout
 ui.end_lesson()
 ui.reset_demo()
 ui.change_workspace(1)
 var m=ui.m
 m.set_length(40)
 ui.select_bone(12)
 ui.freeze_piece()
 var start=m.world(m.p.frames[0],12)
 assert(m.install(JSON.parse_string(m.save_json())))
 assert(m.unlocked.has(12))
 for j in [4,9,14,19,24,29,34]:
  m.f=j
  var before=m.p.frames[j].duplicate(true)
  m.p.curves[j][1]="smooth" if j==4 else "linear"
  for d in [.15,.5,1.0]: m.move_linked(before,[1],Vector2(0,d))
  before=m.p.frames[j].duplicate(true)
  m.p.frames[j][1][2]+=3.
  m.mark(1,before)
  for row in m.p.frames:
   assert(m.world(row,12).origin.distance_to(start.origin)<.0001)
   assert(m.world(row,12).x.distance_to(start.x)<.0001)
 print("PASS independent descendant, drag, rotation, curves, reload")
 quit()
