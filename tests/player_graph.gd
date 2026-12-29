extends SceneTree
const P=preload("res://scripts/progression.gd")
func _initialize():
 var m=preload("res://scripts/model.gd").new()
 var count=0
 var bad={}
 for r in JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])):
  m.flags=r.flags
  m.seen=r.seen
  m.bag=r.bag
  m.resources.gold=r.gold
  for n in m.graph.values():
   for o in n.options:
    count+=1
    if r.want[o.id]!=m.reason(o).is_empty():bad[o.id]=bad.get(o.id,0)+1
    if o.to=="!ancestor_memory":assert(not m.reason(o).is_empty())
 print(count," gates, mismatches ",bad)
 assert(bad.is_empty())
 m=preload("res://scripts/model.gd").new()
 m.issue_kit()
 var uid={}
 for v in m.carried:uid[v.id]=v.uid
 var id="celestina"
 var stamina=m.progress[id].stamina
 var crystals=m.bag.shard34
 P.work(m,id,uid.plan34,"inspect")
 for action in ["inspect","prepare","prepare","apprentice","commit","commit"]:
  P.work(m,id,uid.mail34,action)
 assert(m.progress[id].stamina==stamina-3 and m.bag.shard34==crystals-1)
 assert(m.restore(JSON.parse_string(JSON.stringify(m.snapshot()))))
 var p=m.progress.pyrokar
 p.mana=0
 p.school=300
 assert(P.practice_magic(m,"pyrokar",false) and p.mana>0)
 p.school=m.paths.rules.schoolThresholds.back()+210
 assert(P.practice_magic(m,"pyrokar",true) and p.boost==1)
 print("ST_GRAPH_OK ",count," gates · craft/reload/meditation/talent")
 quit()
