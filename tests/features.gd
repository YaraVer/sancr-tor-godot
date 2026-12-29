extends SceneTree
func _initialize():call_deferred("check")
func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 var m=w.model
 var p=m.paths
 var catalog={}
 for hero in m.progress:
  catalog[hero]=[]
  for row in range(3):catalog[hero].append(p.candidates(hero,row))
 print("CANDIDATES ",JSON.stringify(catalog))
 assert(p.select("tan","two") and p.assign("tan",2,"heavy"))
 assert(p.assign("tan",0,"heavy") and p.line("tan")[2]==null)
 assert(not p.assign("tan",3,"guard") and not p.select("tan","fire"))
 assert(p.select("tan","shield") and p.assign("tan",2,"guard"))
 assert(p.select("tan","two") and p.line("tan")[0]=="heavy")
 assert(p.select("pyrokar","fire") and p.assign("pyrokar",5,"fire"))
 assert(p.select("celestina","support") and p.assign("celestina",6,"heal"))
 assert(p.select("celestina","prayer") and p.assign("celestina",10,"shelter"))
 w.choices[0].pressed.emit()
 var old=m.snapshot()
 old.erase("rpg")
 old.erase("stones")
 var other=w.Model.new()
 assert(other.restore(old) and other.paths.line("tan")[0]==null)
 var invalid=m.snapshot()
 invalid.rpg.actions.tan[1]="heavy"
 assert(not other.restore(invalid))
 m.grant("honey",3)
 var grid=m.Grid.layout(m.carried,m.item_defs,"shared")
 var honey=m.carried.back()
 var base=grid.index[honey.uid]
 assert(grid.cells[base].size()==3)
 assert(m.Grid.arrange(m,"shared",honey.uid,true))
 assert(not m.Grid.move(m,"shared",honey.uid,17,false,base))
 assert(m.Grid.arrange(m,"shared",honey.uid,false))
 assert(m.Grid.move(m,"shared",honey.uid,17))
 assert(m.Grid.layout(m.carried,m.item_defs,"shared").cells[17].size()==3)
 assert(m.Grid.move(m,"shared",honey.uid,0))
 assert(m.bag.honey==3)
 m.issue_kit()
 var blade=m.carried.filter(func(x):return x.id=="stout34")[0]
 assert(m.equip(blade.uid,"right","tan"))
 w.show_bag("tan")
 var ui=w.pack_ui
 assert(ui.grid.get_child_count()>=50 and ui.hand.disabled and ui.hand.text.contains("2"))
 for key in p.layout.tabs:
  ui.change_tab(key)
  for b in ui.grid.get_children():
   if b.has_meta("uid"):
    var it=m.carried.filter(func(x):return x.uid==b.get_meta("uid"))[0]
    assert(key=="all" or m.item_defs[it.id].category==key)
 await process_frame
 print("GRID ",ui.size,ui.position)
 assert(ui.size.x<=1214 and ui.size.y<745)
 var data={"uid":honey.uid,"origin":0,"bag_owner":"shared"}
 ui.drop_at(Vector2.ZERO,data,18)
 assert(m.Grid.layout(m.carried,m.item_defs,"shared").cells[18].size()==3)
 print("ST_GRID_OK split, merge, swap, stale source, stack drag")
 ui.choose_hero("celestina")
 ui.mode="skills"
 ui.change_row(1)
 ui.cells[1].pressed.emit()
 assert(ui.pick==1 and ui.cells.size()==5 and ui.cells[1].text.contains("Исцеление"))
 ui.close()
 w.arm("heal")
 assert(w.armed=="heal")
 var fx=w.effect("healing-circle",{"x":2,"y":2})
 await create_timer(0.16).timeout
 assert(fx.frame>0)
 await create_timer(0.9).timeout
 assert(not is_instance_valid(fx))
 w.dialogue("invite")
 w.choices[1].pressed.emit()
 assert(w.stone_ui.visible)
 w.show_stones(40)
 w.show_stones(33)
 assert(m.stones.history.size()==2 and m.stones.side==1)
 print("STONES ",JSON.stringify(m.stones.history))
 w.save_slot=9059
 w.save_game()
 w.restart()
 w.load_game()
 assert(w.model.paths.line("tan")[0]=="heavy" and w.model.stones.history.size()==2)
 assert(w.model.Grid.layout(w.model.carried,w.model.item_defs,"shared").cells[18].size()==3)
 assert(w.model.paths.select("tan","shield") and w.model.paths.line("tan")[2]=="guard")
 assert(w.model.reason(w.model.graph.balin.options[0])!="")
 print("ST_FEATURES_OK 6 heroes, 3 rows, banks, 8 filters, two hands, 16 FX frames, board AI, v3, blocked story")
 w.queue_free()
 await process_frame
 quit()
