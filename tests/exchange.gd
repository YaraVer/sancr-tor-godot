extends SceneTree
func _initialize():call_deferred("check")
func check():
 var folder=OS.get_cmdline_user_args()[0]
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 w.save_slot=9070
 var bridge=w.Exchange
 assert(bridge.supported())
 assert(bridge.encode(w.data())=="")
 w.choices[0].pressed.emit()
 var a=w.model
 assert(a.invoke("celestina",true) and a.invoke("celestina",false) and not a.invoke("celestina",true))
 assert(a.progress.celestina.priest.sense==2 and a.progress.celestina.priest.blessing==2)
 assert(a.paths.select("celestina","support") and a.paths.assign("celestina",6,"heal"))
 var native=bridge.encode(w.data())
 assert(native)
 assert(bridge.create_file(folder+"/native.json",native) and not bridge.create_file(folder+"/native.json","{}"))
 var input=FileAccess.get_file_as_string(folder+"/html.json")
 var state=bridge.parse(input)
 assert(state and state.htmlSource==input)
 for which in ["version","research","dialog","battle","campaign","uid","map","school","gold","incompatible"]:
  var v=JSON.parse_string(input)
  match which:
   "version":v.version=4
   "research":v.state.mode="research"
   "dialog":v.state.talk={"options":[]}
   "battle":v.state.battle={"id":"unknown"}
   "campaign":v.state.flags.campaignStarted=true
   "uid":v.state.pack.items[1].uid=v.state.pack.items[0].uid
   "map":v.state.mapId="outside"
   "school":v.state.rpg.paths.charles={"1":"fire"}
   "gold":v.state.inventory.gold+=1
   "incompatible":v.state.rpg={}
  assert(not bridge.parse(JSON.stringify(v)),which)
 w.apply_save(state)
 assert(w.model.area=="hall_1f" and w.model.flags.oldMenStarted and w.model.flags.chapter1Unlocked)
 assert(w.model.paths.line("charles")[0]=="heavy" and w.model.bag.gold==35)
 w.save_game()
 w.restart()
 w.load_game()
 assert(w.model.origin==input)
 var unchanged=bridge.encode(w.data())
 assert(unchanged and bridge.create_file(folder+"/roundtrip.json",unchanged))
 var t=w.model.maps.hall_1f.objects.filter(func(o):return o.get("id")=="kitchen_door")[0]
 await w.walk_to(t)
 assert(w.model.area=="kitchen")
 w.model.use("shelf_ingredients")
 assert(w.model.paths.select("charles","shield") and w.model.paths.assign("charles",4,"guard"))
 var out=bridge.encode(w.data())
 assert(out and bridge.create_file(folder+"/modified.json",out))
 print("ST_EXCHANGE_OK native export, imported world, slot, reload, door, ingredients, paths, 10 rejections")
 w.volume.value=0
 w.music.stream=null
 await create_timer(0.35).timeout
 w.queue_free()
 await process_frame
 quit()
