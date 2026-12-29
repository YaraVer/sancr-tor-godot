extends RefCounted
const Model=preload("res://scripts/model.gd")
const Same=preload("res://scripts/combat_link.gd")
const IDS=["E1","E2","E3","E4","E5","E6","E7","E8","E9","E10"]

static func choice(ep):
 var speaker=ep.beats.back().speaker if ep.beats else "narrator"
 var options=[]
 for beat in ep.beats:
  if beat.speaker=="zereks":speaker="zereks"
 for item in ep.choice.options:
  options.append({"id":item.id,"label":item.label,"why":"","to":"!episode","index":options.size()})
 return {"key":ep.id,"speaker":speaker,"from":0,"prompt":ep.choice.prompt,"options":options,"history":false,"page":0,"textPage":0}

static func outcome(ep):
 var text="В бой" if ep.get("encounter") else "Продолжить"
 return {"key":"outcome","speaker":"celestina","from":ep.beats.size()+1,"prompt":"","options":[{"id":"next","label":text,"why":"","to":"!next"}],"history":false,"page":0,"textPage":0}

static func answer(text):return {"kind":"answer","speaker":"celestina","text":text}

static func page_count(rows):
 var count=1
 var length=0
 var re=RegEx.new()
 re.compile("(?s).{1,350}(?:\\s+|$)|\\S+")
 for r in rows:
  for part in re.search_all(r.text):
   var n=part.get_string().to_utf16_buffer().size()/2
   if length and length+n>380:
    count+=1
    length=0
   length+=n+45
 return count

# Replay authored decisions on an isolated model. Preserve extension keys
# carried by the original JSON. Only fields owned by the story are projected.
static func replay(s,through):
 var before=s.beforeCampaign
 if not before.get("story") is Dictionary or not before.story.get("tags") is Dictionary or not before.get("resources") is Dictionary:return null
 var sim=Model.new()
 sim.tags=before.story.tags.duplicate(true)
 sim.resources=before.resources.duplicate(true)
 if not before.story.get("flags") is Dictionary:return null
 sim.flags=before.story.flags.duplicate(true)
 for key in ["unity","faith","frost","time","insight"]:
  if not Model.whole(sim.resources.get(key,0)):return null
 for key in ["G","C","D"]:
  if not Model.whole(sim.tags.get(key)):return null
 var episodes=sim.read_data("episodes").episodes
 var records=s.story.get("branches",{})
 if not records is Dictionary:return null
 var i=0
 while i<through:
  sim.episode_index=i
  var ep=sim.Branches.restore_steps(sim,episodes[i],records)
  if not ep or ep.has("group"):return null
  sim.frames[i]=ep
  var found=ep.choice.options.filter(func(o):return o.id==s.story.get(ep.id))
  if found.size()!=1:return null
  sim.episode_index=i
  sim.resolve_option(found[0])
  var after=sim.Branches.view(sim,ep,true)
  if after<=i:return null
  i=after
 sim.episode_index=i
 return sim

static func result_rows(m):
 var rows=[{"speaker":"narrator","text":m.previous}]
 if m.last_check:rows.append({"speaker":"","text":m.check_text()})
 return rows

static func flags_of(sim,eps):
 var flags=sim.flags.duplicate(true)
 for ep in eps:
  for o in ep.choice.options:flags.erase(o.id)
 return flags

static func hydrate(s,m,n):
 if s.phase!="world" or s.flags.get("chapterComplete") or s.story.has("finalChoice"):return false
 var episodes=m.read_data("episodes").episodes
 var i=int(s.episodeIndex)
 if i<0 or i>=episodes.size():return false
 var ep=episodes[i]
 var t=s.get("talk")
 if t!=null and not t is Dictionary:return false
 var result=t!=null and t.get("key")=="outcome"
 if s.story.has(ep.id)!=result or s.done.has(ep.id):return false
 if i>=5 and not n.history.has("cauldron_hall"):return false
 if i<5 and n.history.has("cauldron_hall"):return false
 for j in range(episodes.size()):
  if s.done.count(episodes[j].id)!=(1 if j<i and s.story.has(episodes[j].id) else 0):return false
  if j>i and s.story.has(episodes[j].id):return false
 var sim=replay(s,i+(1 if result else 0))
 if not sim or not Same.equal(s.story.tags,sim.tags):return false
 if result:ep=sim.frames[i]
 else:
  if sim.episode_index!=i:return false
  ep=sim.Branches.restore_steps(sim,ep,s.story.get("branches",{}))
  if not ep:return false
 if not Same.equal(sim.branches,s.story.get("branches",{})):return false
 for j in range(i):
  if sim.frames.has(j)!=s.story.has(episodes[j].id):return false
 for k in ["faith","unity","frost","time","insight"]:
  if not Same.equal(s.resources.get(k),sim.resources.get(k)):return false
 for k in flags_of(sim,episodes):
  if s.story.flags.get(k)!=sim.flags[k]:return false
 if not t:return true
 if s.activeCharacter!="celestina" or s.get("objective")!=ep.title:return false
 var ref=outcome(ep) if result else choice(ep)
 for key in ["key","speaker","from","prompt","options"]:
  if not Same.equal(ref[key],t.get(key)):return false
 var log=ep.beats.duplicate(true)
 if result:
  var action=ep.choice.options.filter(func(o):return o.id==s.story[ep.id])[0]
  log.append(answer(action.label))
  if sim.last_check and not Same.equal(s.get("lastCheck"),sim.last_check):return false
  n.previous=sim.previous
  n.lastCheck=sim.last_check
  n.flags[action.id]=true
  log.append_array(result_rows(sim))
 if not Same.equal(log,s.log):return false
 if not t.get("history") is bool or not Model.whole(t.get("page")) or not Model.whole(t.get("textPage")):return false
 if t.page<0 or t.page>=ceili(t.options.size()/2.0) or t.textPage<0 or t.textPage>=page_count(log.slice(int(t.from))):return false
 n.reader={"archive":s.log,"text":t.textPage,"reply":t.page,"history":t.history}
 n.phase="result" if result else "choice"
 return true

const Formation=preload("res://scripts/party.gd")
const LEADS="CTBP"

static func arrive(s,m):
 m.enter(s.mapId)
 var spawn=m.maps[s.mapId].spawn
 s.player=Formation.entry(m.tile,spawn[2])
 s.followers={}
 var used=[m.tile]
 for id in s.party:
  if id==s.activeCharacter:continue
  var pos=Formation.place(m,id,used,spawn[2])
  if not pos:return false
  s.followers[id]=pos
  used.append(Formation.cell(pos))
 return true

# Validate the positions, order and directions by moving a separate formation
# on the original map. No inference from the last destination.
static func walk(s,m,path,player,followers):
 if not path is String or path.length()>8192:return false
 m.area=s.mapId
 m.tile=Formation.cell(s.player)
 if m.blocked(m.tile):return false
 for key in path:
  var d="0123".find(key)
  if d>=0:
   var dest=m.tile+Model.steps[d]
   if m.blocked(dest):return false
   var next=Formation.step(m,s.followers,dest)
   if next==null:return false
   s.followers=next
   s.player=Formation.entry(dest,d)
   m.tile=dest
  else:
   var idx=LEADS.find(key)
   if idx<0 or idx>=s.party.size():return false
   var id=s.party[idx]
   if not s.followers.has(id):return false
   var old=s.player
   s.player=s.followers[id]
   s.followers.erase(id)
   s.followers[s.activeCharacter]=old
   s.activeCharacter=id
   var sorted={}
   for hero in s.party:
    if hero!=id:sorted[hero]=s.followers[hero]
   s.followers=sorted
   m.tile=Formation.cell(s.player)
 if not Same.equal(s.followers,followers) or not player is Dictionary:return false
 for k in ["x","y","dir"]:
  if not Same.equal(s.player.get(k),player.get(k)):return false
 return true

# The source ledger retains unknown fields, order, individual UIDs and the
# original serial. Only operations accepted by the actual inventory may edit it.
static func replay_pack(s,ops):
 if not ops is Array or ops.size()>2048:return false
 if not ops:return true
 if s.get("talk") or s.phase!="world" or not s.get("party") is Array:return false
 var m=Model.new()
 m.area=s.mapId
 m.flags=s.flags.duplicate(true)
 m.visit=int(s.visit)
 m.who=s.activeCharacter
 if not m.paths.restore(s.rpg):return false
 m.carried=s.pack.items.duplicate(true)
 m.bag=s.inventory.duplicate(true)
 for id in s.party:
  if not m.progress.has(id):return false
  var g=s.characters[id].progress
  m.progress[id].mana=g.mana
  m.progress[id].skills=g.skills
  if g.get("priest"):
   m.progress[id].priest=g.priest.duplicate(true)
   m.progress[id].stamina=g.stamina
  if id=="pyrokar":
   if not g.get("school") is Dictionary or not g.get("spells",{}).get("fire") is Dictionary:return false
   m.progress[id].school=g.school.xp
   m.progress[id].talents=g.school.get("talents",0)
   m.progress[id].boost=g.spells.fire.boost
   m.progress[id].exhaustion=g.exhaustion
 for op in ops:
  if not op is Array or op.size()<4 or not op[1] is String or not op[2] is String:return false
  var id=op[2]
  if id!="shared" and id not in s.party:return false
  if id=="shared" and op[0]!="move":return false
  match op[0]:
   "invoke":
    if not op[3] is bool or not m.invoke(id,op[3]):return false
   "magic":
    if not op[3] is bool or not preload("res://scripts/progression.gd").practice_magic(m,id,op[3]):return false
   "school":
    if not m.choose_school(id,op[1]):return false
   "skill":
    if not op[1].is_valid_int() or (op[3]!=null and not op[3] is String) or not m.assign_skill(id,int(op[1]),op[3]):return false
   "row":
    if not op[1].is_valid_int() or not m.promote_row(id,int(op[1])):return false
   "move":
    if op.size()!=6 or not Model.whole(op[3]) or not Model.whole(op[4]) or not op[5] is bool:return false
    if not m.Grid.move(m,id,op[1],int(op[4]),op[5],int(op[3])):return false
   "wear":
    if id=="shared" or op.size()!=6 or not op[3] is String or not m.equip(op[1],op[3],id):return false
   "hand":
    if not m.hand_item(op[1],id):return false
   "drink":
    if not m.field_drink(op[1],id):return false
    s.preferredItem=""
   _:return false
 if not Same.equal(m.pack_ops,ops):return false
 for i in range(m.carried.size()):
  var it=m.carried[i]
  if it.has("hands"):
   var src=s.pack.items.filter(func(x):return x.uid==it.uid)[0]
   if src.has("hands"):it.hands=src.hands
   else:it.erase("hands")
 s.pack.items=m.carried
 s.inventory=m.bag
 s.rpg=m.paths.state
 for id in s.party:
  var g=s.characters[id].progress
  var p=m.progress[id]
  g.mana=p.mana
  if g.get("priest"):
   g.priest=p.priest
   g.stamina=p.stamina
  if id=="pyrokar":
   g.school.xp=p.school
   if g.school.has("talents") or p.talents:g.school.talents=p.talents
   g.spells.fire.boost=p.boost
   g.exhaustion=p.exhaustion
 return true

static func project(s,n):
 if s.mapId not in IDS or n.mapId not in IDS or not n.get("reader") is Dictionary:return false
 var first=IDS.find(s.mapId)
 var last=IDS.find(n.mapId)
 var route=n.get("journey",[])
 if last<first or route.size()>last-first or n.visit!=s.visit+route.size() or n.episodeIndex!=last:return false
 if n.phase not in ["","choice","result"] or not s.get("positions") is Dictionary:return false
 var m=Model.new()
 m.flags=s.flags.duplicate(true)
 var eps=m.read_data("episodes").episodes
 var records=n.get("branches",{})
 if not records is Dictionary:return false
 for k in s.story.get("branches",{}):
  var old=s.story.branches[k]
  if not records.get(k) is Array or records[k].slice(0,old.size())!=old:return false
 if records:s.story.branches=records.duplicate(true)
 var step=0
 for i in range(first,last+1):
  if i<int(s.episodeIndex):continue
  var ep=eps[i]
  var done=i<last
  if done and step>=route.size():return false
  var row=route[step] if done else {}
  if done:step+=1
  if done and (not row is Dictionary or ep.get("encounter") or row.get("id")!=ep.id or row.get("visit")!=s.visit):return false
  var prev=s.get("talk")
  var path=row.get("trail") if done else n.get("trail","")
  var player=row.get("player") if done else Formation.entry(Formation.cell(n.player),n.facing)
  if prev and path:return false
  if not replay_pack(s,(row if done else n).get("packOps",[])):return false
  if not walk(s,m,path,player,row.get("followers") if done else n.followers):return false
  if not done and n.phase=="":
   if prev or n.activeCharacter!=s.activeCharacter:return false
   if i>first and not Same.equal(s.log,n.reader.get("archive")):return false
   break
  if s.activeCharacter!="celestina":return false
  if done or n.phase=="result":
   var selected=ep.choice.options.filter(func(o):return n.flags.get(o.id))
   if selected.size()!=1:return false
   var o=selected[0]
   if s.story.has(ep.id) and s.story[ep.id]!=o.id:return false
   s.story[ep.id]=o.id
   var sim=replay(s,i+1)
   if not sim or not sim.frames.has(i):return false
   ep=sim.frames[i]
   for k in ["unity","faith","frost","time","insight"]:
    if sim.resources.has(k):s.resources[k]=sim.resources[k]
   s.story.flags.merge(flags_of(sim,eps),true)
   s.story.tags=sim.tags
   if sim.last_check:s.lastCheck=sim.last_check
   s.log=ep.beats.duplicate(true)
   s.log.append(answer(o.label))
   s.log.append_array(result_rows(sim))
   s.talk=outcome(ep)
   s.objective=ep.title
   if done:
    s.log.append(answer("Продолжить"))
    if row.get("answer")!=o.id or not Same.equal(row.get("log"),s.log):return false
    if not Same.equal(row.get("tags"),s.story.tags) or not Same.equal(row.get("resources"),s.resources) or not Same.equal(row.get("check"),sim.last_check):return false
    if ep.id in s.done:return false
    s.talk=null
    s.done.append(ep.id)
    s.positions[ep.id]=s.player.duplicate(true)
    s.episodeIndex=sim.episode_index
    if s.episodeIndex>last:return false
    s.mapId=eps[s.episodeIndex].id
    s.currentEpisode=s.mapId
    s.visit+=1
    s.objective=eps[s.episodeIndex].location+" · подойдите к отметке."
    if not arrive(s,m):return false
    continue
   if sim.previous!=n.previous or not Same.equal(sim.last_check,n.get("lastCheck",{})):return false
  else:
   if prev and prev.key=="outcome":return false
   var partial=replay(s,i)
   if not partial or partial.episode_index!=i:return false
   ep=partial.Branches.restore_steps(partial,ep,records)
   if not ep:return false
   s.story.flags.merge(flags_of(partial,eps),true)
   for k in ["unity","faith","frost","time","insight"]:
    if partial.resources.has(k):s.resources[k]=partial.resources[k]
   s.talk=choice(ep)
   s.log=ep.beats.duplicate(true)
   s.objective=ep.title
  if not Same.equal(s.log,n.reader.get("archive")):return false
  if prev and prev.key==s.talk.key and Same.equal(prev.options,s.talk.options):s.talk=prev.duplicate(true)
  s.talk.page=n.reader.reply
  s.talk.textPage=n.reader.text
  s.talk.history=n.reader.history
 return true
