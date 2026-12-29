extends SceneTree
func _initialize():call_deferred("check")
func item(m,id):
 return m.carried.filter(func(x):return x.id==id)[0]
func check():
 var w=load("res://scenes/World.tscn").instantiate()
 root.add_child(w)
 await process_frame
 w.save_slot=9056
 w.volume.value=5
 assert(w.music_key=="room" and w.music.stream)
 w.studio.clips["celestina.walk"]={"mode":"ping","asset":"characters/pixel/celestina_walk.png","frames":[]}
 for x in [160,80,0]:
  w.studio.clips["celestina.walk"].frames.append({"dir":0,"w":80,"h":112,"x":x,"y":0,"ms":280,"dx":3,"dy":2,"px":40,"py":105})
 w.render()
 w.player.play("walk0")
 assert(w.player.sprite_frames.get_frame_count("walk0")==4 and w.player.offset==Vector2(3,-47))
 assert(w.player.sprite_frames.get_frame_texture("walk0",0).region.position.x==160)
 assert(w.player.sprite_frames.get_frame_duration("walk0",0)==2)
 assert(w.player.sprite_frames.get_frame_texture("walk0",3).region.position.x==80)
 print("ST_CLIP_OK ping, frame order, direction, duration, pivot, room audio")
 w.volume.value=0
 var m=w.model
 m.flags.prologue2Complete=true
 m.flags.chapter1Unlocked=true
 w.dialogue("")
 assert(m.use("chest")=="#chest")
 assert(m.issue_kit() and not m.issue_kit())
 var blade=item(m,"blade34")
 assert(m.chest_move(blade.uid) and m.bag.blade34==0)
 assert(m.chest_move(blade.uid) and m.bag.blade34==1)
 assert(m.equip(blade.uid,"right","celestina"))
 assert(not m.equip(item(m,"stout34").uid,"right","celestina"))
 assert(m.equip(item(m,"stout34").uid,"right","tan"))
 assert(not m.equip(item(m,"shield34").uid,"left","tan"))
 assert(m.equip(item(m,"ring34").uid,"ring2","pyrokar"))
 w.show_bag("tan")
 w.resume_view()
 m.enter("hall_1f")
 w.fork()
 assert(w.episode_phase=="fork" and m.area=="fork")
 w.show_exit()
 w.save_game()
 w.restart()
 w.load_game()
 assert(w.episode_phase=="exit" and w.model.flags.charlesAtExit)
 w.start_chapter()
 assert(w.model.episode_index==0 and w.model.flags.campaignStarted)
 w.replay_chapter()
 assert(w.model.area=="fork" and w.episode_phase=="fork")
 w.resume_inn()
 w.begin_battle("cauldron_hall",false)
 var f=w.fight
 var a=f.side(false)[0]
 var py=f.side(false)[2]
 assert(a.gear.weapon.id=="blade34" and py.gear.regen==1 and py.gear.mana==4)
 var t=f.side(true)[0]
 assert(f.damage(a,t,"attack")==max(0,9-t.defense))
 py.mana=0
 py.x=t.x-1
 py.y=t.y
 assert(f.act(py,"fire",t) and py.exhaustion==1 and py.stamina==8)
 f.battle.selected="pyrokar"
 assert(f.drink(py,item(w.model,"mana_medium").uid) and py.pending>0)
 w.save_game()
 w.restart()
 w.load_game()
 assert(not w.fight.battle.is_empty())
 py=w.fight.side(false)[2]
 assert(py.pending>0 and py.exhaustion==1 and py.stamina==8)
 w.retry()
 assert(w.fight.side(false)[2].pending==0 and w.model.bag.mana_medium==1)
 var s=w.data()
 var bad=s.duplicate(true)
 bad.pack.items.append(bad.pack.items[0])
 assert(not w.model.restore(bad) and w.data()==s)
 bad=s.duplicate(true)
 bad.battle.units[0].hp=-1
 assert(not w.valid_combat(bad.battle,w.model))
 print("ST_EQUIPMENT_OK chest, hands, rank, ring, fork, replay, spell overdraw, consumable, combat restore, retry, invalid UID/HP")
 w.queue_free()
 await process_frame
 quit()

