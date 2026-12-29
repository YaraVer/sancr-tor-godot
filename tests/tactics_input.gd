extends "res://tests/desktop_input.gd"
var out=OS.get_environment("CAPTURE")
func shot(k):
 await process_frame
 await process_frame
 await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 assert(img.save_png(out+"/godot_"+str(root.size.x)+"_"+k+".png")==OK)
 print("CAPTURE ",root.size," ",k," ",w.fight.battle.seq," reach ",w.tactics.reachable.size()," foot ",w.toolbelt.get_rect())
func run():
 assert(OS.get_environment("XDG_DATA_HOME").contains("test-user"))
 w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var s=w.Exchange.parse(FileAccess.get_file_as_string(out+"/battle.json"))
 assert(s)
 w.apply_save(s)
 await shot("battle")
 assert(w.tactics.reachable.size()==18)
 assert(w.fight.selected().id=="charles")
 await tap(label(w.actionbar,"Стойка"))
 await shot("guard")
 assert(w.fight.selected().guarding and w.fight.selected().ap==1)
 await key(KEY_E)
 assert(w.popup_key=="combat")
 if root.size.x==1366:await shot("journal")
 await key(KEY_ESCAPE)
 await process_frame
 var point=w.get_canvas_transform()*w.Model.iso(3,4)
 Input.warp_mouse(point)
 await create_timer(.16).timeout
 for down in [true,false]:
  var e=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT
  e.position=point
  e.pressed=down
  root.push_input(e,true)
  await process_frame
 await create_timer(.45).timeout
 assert(w.fight.selected().id=="tan" and w.fight.battle.units[0].x==3)
 if root.size.x==1366:await shot("step")
 assert(w.tactics.reachable.size()==13)
 await tap(label(w.bar,"+"))
 assert(w.stage_zoom>1)
 await tap(label(w.bar,"◎"))
 assert(w.stage_zoom==1)
 await tap(label(w.actionbar,"Конец раунда"))
 assert(w.fight.battle.turn==2)
 await key(KEY_B)
 assert(w.desk.panels.profile.visible)
 await key(KEY_I)
 assert(w.desk.both())
 w.desk.hide_all()
 w.render()
 print("TACTICS_GUI_OK ",root.size)
 w.queue_free()
 await process_frame
 quit()
