extends SceneTree
func _initialize():call_deferred("run")
func run():
 if not OS.get_environment("XDG_DATA_HOME").contains("test-user"):
  quit(3)
  return
 var dir=OS.get_cmdline_user_args()[0]+"/"
 var w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 await process_frame
 for key in ["start","guard","stride","double","walk","bag"]:
  var raw=FileAccess.get_file_as_string(dir+key+".json")
  var n=w.Exchange.parse(raw)
  assert(n,"parse "+key)
  w.apply_save(n)
  assert(w.model.origin==raw,"apply "+key)
  assert(w.Store.store(790,w.data()))
  w.apply_save(w.Store.load_slot(790))
  var out=w.Exchange.encode(w.data())
  assert(out and w.Exchange.create_file(dir+key+"-out.json",out),"return "+key)
  print("ROUND ",key)
  if key=="bag":
   assert(w.model.paths.state.docked and w.model.paths.state.positions.pair==[0.2,0.6])
   var bread=w.model.carried.filter(func(i):return i.id=="bread")[0]
   assert(w.model.equip(bread.uid,"pouch","celestina"))
   w.model.paths.state.positions.pair=[0.35,0.45]
   out=w.Exchange.encode(w.data())
   assert(out and w.Exchange.create_file(dir+"belt-out.json",out),"belt")
  elif key in ["start","guard"]:
   if key=="start":w.choose_command("guard")
   else:assert(w.fight.act(w.fight.selected(),"move",Vector2i(3,4)))
   out=w.Exchange.encode(w.data())
   assert(out and w.Exchange.create_file(dir+("guard" if key=="start" else "stride")+"-new.json",out),"step "+key)
   assert(w.Exchange.parse(out))
  else:
   var changed=JSON.parse_string(raw)
   changed.state.battle.units[0].hp-=1
   assert(not w.Exchange.parse(JSON.stringify(changed)))
   changed=JSON.parse_string(raw)
   changed.state.battle.seq=3
   assert(not w.Exchange.parse(JSON.stringify(changed)))
   changed=JSON.parse_string(raw)
   changed.state.battle.log[0]="?"
   assert(not w.Exchange.parse(JSON.stringify(changed)))
   changed=JSON.parse_string(raw)
   changed.state.battle.units[0].spent=not changed.state.battle.units[0].spent
   assert(not w.Exchange.parse(JSON.stringify(changed)))
 print("OPENING_OK 6 HTML states, independent reload, guard, movement, belt, 12 unsafe mutations refused")
 w.queue_free()
 await process_frame
 quit()
