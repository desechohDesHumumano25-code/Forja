extends SceneTree
func _init():call_deferred("run")
func run():
 if OS.get_environment("FORJA_TEST")!="1": quit(2);return
 var ui=load("res://main.tscn").instantiate()
 root.add_child(ui)
 await create_timer(.3).timeout
 ui.end_lesson()
 ui.reset_demo()
 var m=ui.m
 ui.change_workspace(1)
 assert(not ui.continuous())
 ui.baked.button_pressed=false
 ui.playing=true
 assert(ui.continuous())
 ui.playing=false
 ui.baked.button_pressed=true
 assert(not ui.continuous())
 ui.baked.button_pressed=false
 m.p.names[1]="TorsoTest"
 m.set_length(40)
 for j in 40: m.p.keys[j][1]=false
 var poses=[]
 for j in 40: poses.append(m.world(m.p.frames[j],0))
 var start=m.p.frames[0][1][1]
 var plan=m.parse_poses("F5: TorsoTest | dY:1 | dGiro:-1.5 | solo:1")
 assert(m.apply_keys(plan["keys"]))
 assert(m.p.frames[0][1][1]==start and m.p.frames[4][1][1]==start+1)
 for j in 40: assert(m.world(m.p.frames[j],0).origin.distance_to(poses[j].origin)<.0001)
 assert(not m.apply_keys([{"bone":1,"frame":5,"solo":2}]))
 assert(m.apply_keys([{"bone":0,"frame":1,"y":13.264},{"bone":0,"frame":5,"y":13.875}]))
 assert(abs(m.p.frames[1][0][1]-13.41675)<.0001)
 ui.workspace_tabs[0].pressed.emit()
 assert(ui.workspace==0)
 ui.workspace_tabs[0].pressed.emit()
 assert(not ui.continuous())
 ui.rename_cycle()
 await process_frame
 var dialog=root.get_last_exclusive_window()
 dialog.find_children("*","LineEdit",true,false)[0].text="Respirar"
 dialog.confirmed.emit()
 await process_frame
 assert(m.p.name=="Respirar")
 ui.save_reminder()
 assert(ui.reminder.visible)
 ui.reminder.hide()
 await process_frame
 ui.trigger("Abrir")
 await process_frame
 assert(ui.find_children("*","FileDialog",true,false).any(func(d):return d.visible))
 print("PASS continuous")
 quit()
