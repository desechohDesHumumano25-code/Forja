extends SceneTree
func _init():call_deferred("run")
func run():
 if OS.get_environment("FORJA_TEST")!="1": quit(2);return
 var ui=load("res://main.tscn").instantiate()
 root.add_child(ui)
 await create_timer(.3).timeout
 ui.end_lesson()
 ui.blank()
 var m=ui.m
 var marker=Image.create_empty(5,5,false,Image.FORMAT_RGBA8)
 marker.fill(Color.GREEN)
 m.add_png(marker,"Sonda",1,false)
 m.set_length(40)
 m.p.fps=40
 var k=m.k
 m.apply_keys([{"bone":k,"frame":1,"x":0},{"bone":k,"frame":40,"x":5.85}])
 ui.rebuild_ui()
 ui.change_workspace(1)
 ui.select_bone(k)
 ui.toggle_gizmos()
 ui.center_toggle.button_pressed=false
 ui.grid_toggle.button_pressed=false
 await create_timer(.3).timeout
 ui.zoom=6.
 ui.offset=Vector2(30,20)
 await create_timer(.25).timeout
 print("continuous ",ui.continuous()," ",m.pose()," ",m.art(m.p.frames[0],k))
 for bake in [false,true]:
  ui.baked.button_pressed=bake
  var xs=[]
  for i in 40:
   m.f=i
   ui.update_view(false)
   await RenderingServer.frame_post_draw
   var im=root.get_texture().get_image()
   var p=Vector2i(ui.board.global_position+ui.offset+(m.art(m.p.frames[0],k)*Vector2(0,2))*ui.zoom)
   var x=p.x-10
   while x<p.x+76 and im.get_pixel(x,p.y).g<.95:x+=1
   xs.append(x)
  print("BAKE ",bake," ",xs)
  if xs[-1]-xs[0]<30: quit(1);return
  if not bake:
   for i in 39:
    if abs(xs[i]-xs[i+1])>1: quit(1);return
 print("PASS motion")
 quit()
