extends SceneTree
func _initialize():call_deferred("check")
func play(f):
 for round_id in range(18):
  for a in f.side(false):
   for i in range(2):
    if f.finish():return
    if f.goal.type=="secure" and not f.battle.secured:
     if f.act(a,"secure"):continue
     var p=f.goal.reach
     var path:Variant=f.route(a,Vector2i(p[0],p[1]),true)
     if path and a.steps and f.act(a,"move",path[mini(int(a.steps),path.size())-1]):continue
    if not f.decide(a):break
  if f.finish():return
  f.end_turn()
  if f.finish():return

func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 w.save_slot=9053
 var m=w.model
 w.answer(m.graph.awake.options[0])
 w.dialogue(m.use("bed_charles"))
 w.answer(m.graph.healed.options[0])
 m.use("table_potion")
 w.dialogue(m.use("bed_charles"))
 w.save_game()
 w.restart()
 w.load_game()
 assert(w.current_dialog=="recover" and w.model.flags.charlesRecovered)
 for i in [0,0,0,0,0]:
  if w.current_dialog=="":break
  w.choices[i].pressed.emit()
 print("RESTORE dialogue ",w.current_dialog," area ",w.model.area)
 w.begin_battle("patrol_road_battle",true)
 var f=w.fight
 var u=f.selected()
 assert(f.act(u,"guard"))
 assert(not f.act(u,"guard"))
 w.save_game()
 w.end_round()
 w.load_game()
 f=w.fight
 assert(f.selected().ap==1 and f.selected().guarding and f.battle.seq==1)
 w.retry()
 play(f)
 print("PATROL ",f.battle.won," round ",f.battle.turn)
 assert(f.battle.won)
 w.leave_battle()
 w.restart()
 w.model.episode_index=-1
 w.next_episode()
 for i in range(10):
  assert(w.episode_phase=="choice" and w.model.episode_index==i)
  w.choices[0].pressed.emit()
  assert(w.episode_phase=="result")
  w.choices[0].pressed.emit()
  if i in [4,9]:
   assert(not w.fight.battle.is_empty())
   f=w.fight
   play(f)
   print(f.battle.id," win=",f.battle.won," lost=",f.battle.lost," turn=",f.battle.turn," secured=",f.battle.secured)
   if not f.battle.won:print(f.battle.log)
   assert(f.battle.won)
   w.leave_battle()
 assert(w.episode_phase=="final")
 w.choices[0].pressed.emit()
 assert(w.episode_phase=="ending" and w.model.flags.chapterComplete)
 assert(w.model.history.size()==2)
 w.save_game()
 w.restart()
 w.load_game()
 assert(w.episode_phase=="ending" and w.model.history.size()==2)
 print("ST_CAMPAIGN_OK E1-E10, 3 battles, ending, native v3 restores")
 w.queue_free()
 await process_frame
 quit()
