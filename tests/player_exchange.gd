extends SceneTree
func _initialize():call_deferred("run")
func run():
 var dir=OS.get_cmdline_user_args()[0]
 assert(OS.get_environment("XDG_DATA_HOME").contains("test-user"))
 var w=load("res://scenes/Game.tscn").instantiate()
 root.add_child(w)
 await process_frame
 w.new_game()
 w.awaken()
 w.flip(true,1)
 var native=w.Exchange.encode(w.data())
 assert(native and w.Exchange.create_file(dir+"/native.json",native),"native talk")
 for key in ["awake","healed","inn","patrol","fork","battle"]:
  var raw=FileAccess.get_file_as_string(dir+"/"+key+".json")
  var n=w.Exchange.parse(raw)
  assert(n,"parse "+key)
  w.apply_save(n)
  assert(w.model.origin==raw,"apply "+key)
  var out=w.Exchange.encode(w.data())
  if out!=raw:
   var cmp=w.data()
   for k in n:
    if not w.Exchange.States.copy_equal(n[k],cmp.get(k)):print("DIFF ",key," ",k)
  assert(out and w.Exchange.create_file(dir+"/"+key+"-out.json",out),"encode "+key)
  print("PASS ",key)
  if key=="battle":
   var s=JSON.parse_string(raw)
   s.state.battle.units[0].hp-=1
   assert(not w.Exchange.parse(JSON.stringify(s)))
   w.fight.battle.seq=1
   assert(not w.Exchange.encode(w.data()))
  elif key=="patrol":
   w.reply_page=1
   assert(w.Exchange.create_file(dir+"/changed.json",w.Exchange.encode(w.data())))
 w.music.stop()
 w.music.stream=null
 await create_timer(.15).timeout
 w.queue_free()
 await process_frame
 print("ST_CROSS_OK")
 quit()
