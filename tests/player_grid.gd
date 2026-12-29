extends SceneTree
func _initialize():call_deferred("check")
func mouse(p,press):
 var e=InputEventMouseButton.new()
 e.position=p
 e.global_position=p
 e.button_index=MOUSE_BUTTON_LEFT
 e.pressed=press
 e.button_mask=MOUSE_BUTTON_MASK_LEFT if press else 0
 root.push_input(e,true)
func motion(p,d,down):
 var e=InputEventMouseMotion.new()
 e.position=p
 e.global_position=p
 e.relative=d
 e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
 root.push_input(e,true)
func drag(ui,from,to):
 var a=ui.grid.get_child(from).get_global_rect().get_center()
 var b=ui.grid.get_child(to).get_global_rect().get_center()
 motion(a,Vector2.ZERO,false)
 mouse(a,true)
 await process_frame
 for i in range(1,7):
  motion(a.lerp(b,i/6.0),(b-a)/6,true)
  await process_frame
 mouse(b,false)
 await process_frame
 await process_frame
func check():
 assert(OS.get_environment("XDG_DATA_HOME").contains("test-user"))
 var w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 w.new_game()
 w.awaken()
 w.flip(true,1)
 await process_frame
 w.choices[0].pressed.emit()
 var m=w.model
 m.grant("honey",4)
 var ids=m.carried.filter(func(i):return i.id=="honey").map(func(i):return i.uid)
 w.inventory()
 await process_frame
 await process_frame
 var ui=w.pack_ui
 var n=m.Grid.layout(m.carried,m.item_defs,"shared").index[ids[0]]
 await drag(ui,n,19)
 var b=m.Grid.layout(m.carried,m.item_defs,"shared")
 assert(b.cells.has(19) and b.cells[19].size()==4,"mouse drag to 19")
 assert(m.Grid.move(m,"shared",ids[2],25,true,19))
 b=m.Grid.layout(m.carried,m.item_defs,"shared")
 assert(b.cells[19].size()==3 and b.index[ids[2]]==25)
 assert(not m.Grid.move(m,"shared",ids[0],0,true,19))
 assert(not m.Grid.move(m,"shared",ids[1],4096))
 w.save_slot=9071
 w.save_game()
 assert(m.Grid.arrange(m,"shared",ids[2],false))
 w.save_game()
 w.restart()
 w.load_game()
 assert(w.model.Grid.layout(w.model.carried,m.item_defs,"shared").cells[19].size()==4)
 w.load_game(true)
 b=w.model.Grid.layout(w.model.carried,m.item_defs,"shared")
 assert(b.cells[19].size()==3 and b.index[ids[2]]==25)
 var s=w.Exchange.parse(w.Exchange.encode(w.data()))
 assert(s and m.Grid.layout(s.pack.items,m.item_defs,"shared").cells[25].size()==1)
 assert(s.inventory.honey==4 and s.pack.items.size()==m.carried.size())
 print("ST_GRID_INPUT_OK drag mouse 4 items to 19, split 3+1 to 25, reject occupied/4096, merge, reload, previous, HTML cell 25")
 w.queue_free()
 await process_frame
 quit()
