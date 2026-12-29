extends SceneTree
var w
var out=OS.get_environment("CAPTURE")
func _initialize():call_deferred("run")
func shot(k):
 await process_frame
 await process_frame
 await RenderingServer.frame_post_draw
 var image=root.get_texture().get_image()
 assert(image.save_png(out+"/godot_"+str(image.get_width())+"_"+k+".png")==OK)
 print("CAPTURE ",k," ",image.get_size())
func run():
 assert(OS.get_environment("XDG_DATA_HOME").contains("test-user"))
 w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var more=root.size.x==1366
 await shot("menu")
 if more:
  for k in ["help","slots"]:
   w.popup_screen(k)
   await shot(k)
   w.close_popup()
  w.research()
  await shot("consent")
  w.panel.box.get_child(2).button_pressed=true
  w.panel.box.get_child(3).button_pressed=true
  w.panel.box.get_child(-1).pressed.emit()
  await shot("pss")
  w.discard_study()
 w.new_game()
 await shot("intro")
 w.awaken()
 await shot("room")
 if more:
  w.toggle_history()
  await shot("history")
  w.toggle_history()
 w.flip(true,1)
 if more:await shot("reply")
 w.choices[0].pressed.emit()
 await shot("free")
 if more:
  for k in ["pause","targets","journal","slots"]:
   w.popup_screen(k)
   await shot(k+"play")
   w.close_popup()
  w.inventory()
  await shot("i")
  w.pack_ui.close()
  w.profile(w.model.who)
  await shot("b")
  w.pack_ui.close()
  w.heal_click()
  await w.go_to("bed_charles")
  await shot("healed")
  load_html("inn")
  await shot("inn")
  w.show_stones()
  await shot("stones")
  w.stone_ui.hide()
  load_html("patrol")
  await shot("patrol")
  load_html("fork")
  await shot("fork")
  w.start_chapter()
  await shot("E1")
  w.pick_episode(w.study_order[0])
  await shot("result")
  load_html("battle")
  await shot("battle")
 w.music.stop()
 w.music.stream=null
 await create_timer(.15).timeout
 w.queue_free()
 await process_frame
 quit()

func load_html(key):
 var s=w.Exchange.parse(FileAccess.get_file_as_string(out+"/"+key+".json"))
 assert(s,key)
 w.apply_save(s)
 assert(w.model.area==s.mapId)
