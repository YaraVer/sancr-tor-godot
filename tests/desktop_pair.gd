extends "res://tests/desktop_input.gd"

func shot(k):
 if DisplayServer.get_name()=="headless" or OS.get_environment("CAPTURE")=="":return
 await process_frame
 await RenderingServer.frame_post_draw
 var f=OS.get_environment("CAPTURE")+"/godot_"+str(root.size.x)+"_"+k+".png"
 assert(root.get_texture().get_image().save_png(f)==OK)

func drag_panel(pane,delta):
 var center=pane.grip.get_global_rect().get_center()
 for i in range(-1,7):
  var event
  if i==0 or i==6:
   event=InputEventMouseButton.new()
   event.button_index=MOUSE_BUTTON_LEFT
   event.pressed=i==0
  else:
   event=InputEventMouseMotion.new()
   if i>0:
    event.relative=delta*.2
    event.button_mask=MOUSE_BUTTON_MASK_LEFT
  event.position=center+delta*clampf(i*.2,0,1)
  root.push_input(event,true)
  await process_frame
 await process_frame

func run():
 if not OS.get_environment("XDG_DATA_HOME").contains("test-user"):
  quit(3)
  return
 w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 await process_frame
 await tap(label(w.front,"Новая игра"))
 await tap(label(w.front,"Открыть глаза"))
 await tap(w.choices[0])
 await tap(w.choices[0])
 assert(w.model.flags.tutorialStarted)
 var d=w.desk
 var bag=d.panels.bag
 var profile=d.panels.profile
 await key(KEY_B)
 assert(profile.visible and not bag.visible)
 await key(KEY_I)
 await process_frame
 assert(d.both() and not d.joined())
 for pane in [profile,bag]:
  var r=pane.get_global_rect()
  assert(Rect2(Vector2.ZERO,root.size).grow(1).encloses(r),str(r))
  assert(pane.grip.get_global_rect().size.x>30)
 await shot("loose")
 await tap(label(profile,"Соединить"))
 await process_frame
 assert(d.joined())
 await shot("joined")
 var before=profile.position
 var diff=bag.position-profile.position
 await drag_panel(profile,Vector2(23,16))
 assert(profile.position.distance_to(before)>4,"pair did not move")
 assert((bag.position-profile.position).distance_to(diff)<1)
 var pos=w.model.paths.state.positions.pair.duplicate()
 assert(pos[0]>.5)
 await tap(label(bag,"Разделить"))
 assert(not d.joined())
 await drag_panel(profile,Vector2(bag.position.x-profile.get_global_rect().end.x-5,0))
 assert(d.joined(),"edge docking")
 await key(KEY_B)
 assert(not profile.visible and bag.visible and w.pack_ui==bag)
 await key(KEY_I)
 assert(not d.top and not d.dim.visible)
 var state=w.data().duplicate(true)
 w.apply_save(state)
 await key(KEY_I)
 await key(KEY_B)
 assert(d.joined() and w.model.paths.state.positions.pair==pos)
 assert(w.model.paths.state.positions.has("profile"))
 var invalid=w.model.paths.state.duplicate(true)
 invalid.positions.pair=[-1,4]
 assert(not w.model.paths.restore(invalid))
 await key(KEY_I)
 assert(w.pack_ui==profile and profile.visible)
 await key(KEY_ESCAPE)
 assert(not d.top and not profile.visible)
 print("PAIR_OK ",root.size," B+I I+B grip dock separate snap restore ",pos)
 w.music.stop()
 w.music.stream=null
 w.queue_free()
 await process_frame
 quit()

