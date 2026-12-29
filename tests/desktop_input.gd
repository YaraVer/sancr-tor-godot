extends SceneTree
var w
func _initialize():call_deferred("run")
func tap(node):
 assert(is_instance_valid(node) and node.is_visible_in_tree())
 await process_frame
 await process_frame
 var pos=node.get_global_rect().get_center()
 assert(Rect2(Vector2.ZERO,root.size).has_point(pos),node.text)
 var motion=InputEventMouseMotion.new()
 motion.position=pos
 root.push_input(motion,true)
 for down in [true,false]:
  var e=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT
  e.position=pos
  e.pressed=down
  root.push_input(e,true)
  await process_frame
func label(where,t):
 for n in where.find_children("*","Button",true,false):
  if n.is_visible_in_tree() and n.text.begins_with(t):return n
 assert(false,"No button "+t)
func key(code):
 for down in [true,false]:
  var e=InputEventKey.new()
  e.keycode=code
  e.pressed=down
  root.push_input(e,true)
  await process_frame
func run():
 assert(OS.get_environment("XDG_DATA_HOME").contains("test-user"))
 w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 await process_frame
 await tap(label(w.front,"Новая игра"))
 assert(w.page=="intro")
 await tap(label(w.front,"Открыть глаза"))
 assert(w.current_dialog=="awake")
 await tap(label(w.readout,"История"))
 assert(w.historic)
 await tap(label(w.readout,"К реплике"))
 await tap(w.choices[0])
 assert(w.text_page==1)
 await tap(w.choices[0])
 assert(w.model.flags.tutorialStarted)
 for k in [KEY_I,KEY_B,KEY_J,KEY_E,KEY_ESCAPE]:
  await key(k)
  assert(w.pack_ui.visible if k in [KEY_I,KEY_B] else not w.popup_key.is_empty(),str(k))
  if k==KEY_I:
   await tap(label(w.pack_ui,"›"))
   assert(w.pack_ui.direction==1)
  await key(KEY_ESCAPE)
  assert(not w.pack_ui.visible and w.popup_key=="")
 await tap(label(w.bar,"✧"))
 assert(w.armed=="heal")
 await key(KEY_E)
 await tap(label(w.popup_layer,"Шарль"))
 await create_timer(1.0).timeout
 assert(w.current_dialog=="healed",w.current_dialog)
 await key(KEY_ESCAPE)
 await tap(label(w.popup_layer,"Записи"))
 await tap(label(w.popup_layer,"Записать"))
 assert(w.Store.load_slot(1).talk=="healed")
 print("POINTER_OK ",root.size," Menu, Intro, history, answers, I B J E Esc, doll, heal, slot")
 w.music.stop()
 w.music.stream=null
 await create_timer(.15).timeout
 w.queue_free()
 await process_frame
 quit()
