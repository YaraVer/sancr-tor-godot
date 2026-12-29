extends RefCounted
const Model=preload("res://scripts/model.gd")
const REFERENCE="d5e2b7d0906e2b483b5f3479771ef4d579470ecc7bb5fa9a39fdd4f5a198cb96"
const EDITOR_REFERENCE="96e52e1d55f41096c27daaeab7de1e0d03ec1cce70ae9854c99ea6b6fa218b91"
const LAYER_REFERENCE="5bc7dd0c617f6c7737731b11e69b165321783715589b89a9bda553a62b4146ff"
const AREAS=["charles_room","celestina_room","katarina_room","corridor_2f","hall_1f","kitchen","cellar","refugee_camp","hideout","patrol_road"]
const Episodes=preload("res://scripts/episode_link.gd")
const States=preload("res://scripts/save_states.gd")
const STATS=["craft","hp","mana","level","xp","skills","practice","stamina","exhaustion","uses","priest"]
static func supported():
 var info=JSON.parse_string(FileAccess.get_file_as_string("res://migration.json"))
 return info is Dictionary and (info.get("html") in [REFERENCE,EDITOR_REFERENCE,LAYER_REFERENCE] or info.get("questContract")==1)
static func compatible(s):
 if not s is Dictionary or s.get("mode")!="play" or not s.get("flags") is Dictionary or s.get("training"):return false
 if s.get("mapId") in Episodes.IDS:return not s.get("battle") and s.get("beforeCampaign") is Dictionary and s.flags.get("campaignStarted")==true
 if s.flags.get("chapterComplete"):return false
 if s.get("mapId") in ["cauldron_hall","reagent_hall"]:return s.get("battle") is Dictionary and s.get("beforeCampaign") is Dictionary and s.flags.get("campaignStarted")==true
 return s.get("mapId") in (AREAS+["fork","patrol_road_battle"]) and not s.flags.get("campaignStarted") and not s.get("beforeCampaign")
static func parse(text,checkpoint=false):
 States.last_problem=""
 if not supported() or text.to_utf8_buffer().size()>2000000 or text.contains('"__proto__"'):return {}
 var json=JSON.new()
 if json.parse(text,false)!=OK:return {}
 var payload=json.data
 if not payload is Dictionary or payload.get("version")!=3 or payload.has("format"):return {}
 var s=payload.get("state")
 if not compatible(s) or s.get("phase") not in ["world","battle","defeat","ending"]:return {}
 if s.phase=="ending" and s.mapId!="E10":return {}
 for k in ["inventory","resources","story","player","pack","characters","rpg","seen","quests","receipts"]:
  if not s.get(k) is Dictionary:return {}
 if not s.get("party") is Array or not s.get("journal") is Array or not s.get("log") is Array or not s.get("done") is Array:return {}
 if (not s.get("battle") and not s.get("activeCharacter") in s.party) or not s.pack.get("items") is Array or s.pack.items.size()>3000 or not Model.whole(s.pack.get("next")) or s.pack.next<1:return {}
 if s.inventory.get("gold")!=s.resources.get("gold") or not s.story.get("tags") is Dictionary:return {}
 if not (s.get("volume") is float or s.get("volume") is int) or s.volume<0 or s.volume>1:return {}
 var m=Model.new()
 for id in s.party:
  if not m.progress.has(id):return {}
 for id in s.quests:
  if not s.quests[id] is Dictionary:return {}
  if id not in ["old_men","beer_for_hird"]:
   var rule=m.chapter_data("quests").get(id,{}).get("journalRule",{})
   var rec=s.quests[id]
   if not rule.get("episode") or not rec.get("steps") is Array or rec.get("result") not in ["","win","fail"]:return {}
   for i in rec.steps:
    if not Model.whole(i) or i<0 or i>=rule.steps.size() or rec.steps.count(i)!=1:return {}
 for id in s.inventory:
  if not m.item_defs.has(id) or not Model.whole(s.inventory[id]) or s.inventory[id]>999:return {}
 for id in s.flags:
  if not s.flags[id] is bool:return {}
 var cells={}
 var items=s.pack.items.duplicate(true)
 for it in items:
  if not it is Dictionary or not it.get("uid") is String or not m.item_defs.has(it.get("id")) or it.id=="gold":return {}
  var uid=it.uid
  if not uid.begins_with("it") or not uid.substr(2).is_valid_int():return {}
  var n=int(uid.substr(2))
  if uid!="it"+str(n) or n<1 or n>=s.pack.next:return {}
  if not it.get("slot") is String or not it.get("owner") is String:return {}
  if it.has("cell"):
   if it.slot or not Model.whole(it.cell) or it.cell<0 or it.cell>4095:return {}
   var key=it.owner+"/"+str(int(it.cell))
   if cells.has(key) and (it.id!=cells[key] or not m.item_defs[it.id].get("stackable") or it.has("enchant")):return {}
   cells[key]=it.id
  if it.has("enchant") and (not it.enchant is Dictionary or it.id!="mail34" or it.enchant.get("armor")!=1 or it.enchant.get("recipe")!="reinforce" or not m.characters.has(it.enchant.get("source"))):return {}
  if m.item_defs[it.id].has("hands"):it.hands=m.item_defs[it.id].hands
 var snap=m.snapshot()
 for k in ["mapId","activeCharacter","flags","inventory","resources","seen","visit","quests","player","rpg"]:
  if not s.has(k):return {}
  snap[k]=s[k].duplicate(true) if s[k] is Dictionary else s[k]
 snap.tags=s.story.tags
 if not s.story.get("flags") is Dictionary:return {}
 for scene in m.graph.values():
  for opt in scene.options:
   for flag in opt.get("flags",[]):
    if s.story.flags.get(flag)==true:snap.flags[flag]=true
 snap.stones=s.get("stones",{})
 snap.pack={"items":items,"serial":int(s.pack.next)-1}
 if s.receipts.get("kit34") or s.receipts.get("fit34"):snap.flags.kit34=true
 for j in s.journal:
  if not j is Dictionary or not j.get("text") is String:return {}
  snap.journal.append(j.text)
 for id in m.progress:
  if not s.characters.get(id) is Dictionary or not s.characters[id].get("progress") is Dictionary:return {}
  var g=s.characters[id].progress
  for k in STATS:
   if g.has(k):snap.progress[id][k]=g[k]
  for k in ["skills","practice","uses"]:
   if not g.get(k,{}) is Dictionary:return {}
   for v in g.get(k,{}).values():
    if not Model.whole(v) or v<0 or k=="skills" and v>100:return {}
  if g.get("school"):
   if not g.school is Dictionary or not g.get("spells") is Dictionary or not g.spells.get("fire") is Dictionary:return {}
   snap.progress[id].school=g.school.get("xp")
   if g.school.has("talents"):snap.progress[id].talents=g.school.talents
   snap.progress[id].spell=g.spells.fire.get("xp")
   snap.progress[id].boost=g.spells.fire.get("boost")
 snap.volume=roundi(s.volume*100)
 if s.has("battleHistory"):
  if not s.battleHistory is Dictionary:return {}
  for key in s.battleHistory:
   var h=s.battleHistory[key]
   if not key in States.Link.ARENAS or not h is Dictionary or not h.get("units") is Array or not h.get("log") is Array or not Model.whole(h.get("turn")) or not s.receipts.get("won/"+key) or not s.flags.get(key):return {}
   snap.history[key]=h.duplicate(true)
 snap.htmlSource=text
 if s.flags.get("campaignStarted"):
  var ep={"cauldron_hall":"E5","reagent_hall":"E10"}.get(s.mapId,s.mapId)
  var idx=10 if s.mapId=="E10" and s.get("episodeIndex")==10 else int(ep.substr(1))-1
  if checkpoint or s.get("currentEpisode")!=ep or s.get("episodeIndex")!=idx or not s.story.get("flags") is Dictionary:return {}
  var saved=s.beforeCampaign
  if saved.get("mapId")!="fork" or saved.get("battle") or saved.get("beforeCampaign"):return {}
  var start=parse(JSON.stringify({"version":3,"state":saved,"date":payload.get("date","")},"",false,true),true)
  if not start:return {}
  snap.beforeCampaign=start
  snap.episodeIndex=s.episodeIndex
  if s.story.has("branches"):snap.branches=s.story.branches
  for flag in s.story.flags:
   if not s.story.flags[flag] is bool:return {}
   snap.flags[flag]=s.story.flags[flag]
 if not m.restore(snap.duplicate(true)) or m.blocked(m.tile):return {}
 if checkpoint and s.mapId=="fork" and not s.get("talk") and s.phase=="world":return snap
 if s.mapId in Episodes.IDS:
  if not chapter_land(s,m,snap):return {}
  return snap
 if not States.hydrate(s,m,snap):return {}
 return snap

static func upgrade_snapshot(old,reference):
 if not old is Dictionary or not reference is Dictionary or old.get("htmlSource")!=reference.get("htmlSource"):return
 for k in ["visited","heading","journey","trail"]:
  if not old.has(k) and reference.has(k):old[k]=reference[k]

static func encode(native_state):
 if not supported() or not compatible(native_state) or native_state.get("phase","") not in ["","fork","choice","result","final","ending"]:return ""
 var m=Model.new()
 if not m.restore(native_state.duplicate(true)):return ""
 var base=m.origin if m.origin else FileAccess.get_file_as_string("res://compat/html34.json")
 var source=parse(base) if m.origin else {}
 if m.origin and not source:return ""
 if source:
  # Upgrade only the embedded snapshots that are independently recoverable
  # from the same HTML source. A CP38 save never had these four fields.
  native_state=native_state.duplicate(true)
  upgrade_snapshot(native_state.get("beforeCampaign"),source.get("beforeCampaign"))
  if source.get("battle"):
   var record=native_state.get("battle",{})
   if not record:record=native_state.history.get(source.mapId,{})
   if record is Dictionary:upgrade_snapshot(record.get("retry"),source.battle.get("retry"))
 if source:
  var same=not native_state.get("packOps") and not native_state.get("journey") and not native_state.get("trail")
  for k in ["progress","inventory","flags","pack","mapId","player","activeCharacter","rpg","volume","reader","talk","phase","battle","followers","facing","resources","journal","seen","quests","visit","tags","stones","history","transcript"]:
   if k=="reader" and not source.get("reader") and not native_state.get("talk") and not native_state.get("reader",{}).get("archive"):continue
   if not States.copy_equal(source.get(k),native_state.get(k,source.get(k))):
    if not source.get(k) and not native_state.get(k):continue
    same=false
  if same:return base
 if native_state.flags.get("campaignStarted") and (not source or source.mapId=="fork"):return fork_origin(native_state)
 if source.get("mapId") in Episodes.IDS and source.get("phase") not in ["final","ending"]:
  return chapter_chain(native_state,source,base)
 if source.get("mapId") in ["cauldron_hall","reagent_hall"] and not native_state.get("battle",{}).get("id")==source.mapId:
  return chapter_chain(native_state,source,base)
 if native_state.get("battle") and not source.get("battle"):
  if source.get("mapId") in ["E5","E10"] and source.get("phase")=="result":
   var arena=States.Link.ARENAS.get(native_state.battle.get("id"))
   if arena!=source.mapId or native_state.visit!=source.visit+1:return ""
   for k in ["progress","inventory","pack","mapId","player","resources","tags","rpg","visit","flags"]:
    if not States.copy_equal(native_state.battle.get("retry",{}).get(k),source.get(k)):return ""
   return start_from_world(native_state,base,true)
  return native_patrol(native_state)
 if source.get("battle") and not native_state.get("battle"):
  if source.mapId!=States.PATROL:return chapter_return(native_state,source,base)
  return after_patrol(native_state,source,base)
 if native_state.mapId in Episodes.IDS:
  if native_state.get("phase")=="ending":return chapter_finish(native_state,source,base)
  if not source or source.mapId not in Episodes.IDS:return ""
  var chapter=JSON.parse_string(base)
  if not Episodes.project(chapter.state,native_state):return ""
  return checked_world(chapter,native_state)
 if native_state.get("battle") or source.get("battle"):return opening(native_state,source,base)
 var json=JSON.new()
 if json.parse(base,false)!=OK:return ""
 var v=json.data
 var s=v.state
 var original=s.duplicate(true)
 var old_area=s.mapId
 s.mapId=m.area
 s.player.x=m.tile.x
 s.player.y=m.tile.y
 if m.area!=old_area:s.player.dir=m.maps[m.area].spawn[2]
 s.activeCharacter=m.who
 s.visit=m.visit
 s.phase="world"
 s.talk=null
 s.flags.merge(m.flags,true)
 for scene in m.graph.values():
  for opt in scene.options:
   for flag in opt.get("flags",[]):
    if m.flags.get(flag):
     s.story.flags[flag]=true
     if not original.flags.has(flag):s.flags.erase(flag)
 merge_journal(s,m.quests)
 s.story.tags=m.tags
 s.seen=m.seen
 s.resources=m.resources
 if not m.origin or roundi(s.volume*100)!=int(native_state.get("volume",0)):s.volume=native_state.get("volume",0)/100.0
 s.rpg.merge(m.paths.state,true)
 if m.stones:s.stones=m.stones
 if m.flags.get("kit34") and not s.receipts.get("kit34") and not s.receipts.get("fit34"):
  s.receipts.kit34=true
  s.receipts.fit34=true
 var f=s.flags
 s.party=["charles","katarina"] if f.get("prologue2Complete") and f.get("katarinaJoined") else [m.who]
 if f.get("charlesRecovered"):s.characters.charles.merge({"canMove":true,"status":"Восстановлен магией и зельем","healthLabel":"Может двигаться"},true)
 if f.get("prologue2Complete"):s.characters.celestina.merge({"canMove":false,"status":"Спит"},true)
 s.characters.katarina.canMove=f.get("katarinaJoined",false)
 for i in range(1,4):
  var token="prologue_"+str(i)
  if f.get("prologue"+str(i)+"Complete") and token not in s.done:s.done.append(token)
 if f.get("oldMenStarted"):s.quests.old_men=m.quests.get("old_men",{"started":true})
 if f.get("beerStarted"):
  var q=s.quests.get("beer_for_hird",{})
  for route in ["raid","herrick"]:
   var values=q.get(route,{})
   if not values is Dictionary:return ""
   if f.get(route+"Route"):values.started=true
   if f.get("beer"+route.capitalize()+"Complete"):values.complete=true
   q[route]=values
  if f.get("beerTurnedIn"):q.turnedIn=true
  s.quests.beer_for_hird=q
 if m.area!=old_area or not m.origin:
  s.followers={}
  s.objective="В таверне открыт путь в катакомбы." if f.get("chapter1Unlocked") else "Познакомьтесь с отрядом в Приюте." if f.get("prologue2Complete") else "Помогите Шарлю." if not f.get("charlesRecovered") else "Продолжите пролог."
 var seen=s.journal.map(func(j):return j.text)
 for line in m.journal:
  if line not in seen:s.journal.push_front({"kind":"note","text":line})
 for id in m.progress:
  var g=s.characters[id].progress
  var p=m.progress[id]
  for k in STATS:
   if p.has(k) and (k!="uses" or p.uses or g.has(k)):g[k]=p[k]
  if g.get("school"):
   if p.has("talents"):g.school.talents=p.talents
   g.school.xp=p.school
   g.spells.fire.xp=p.spell
   g.spells.fire.boost=p.boost
 for id in m.item_defs:s.inventory[id]=m.bag.get(id,0)
 s.pack.items=m.carried.duplicate(true)
 for it in s.pack.items:
  if it.uid.begins_with("g-"):it.uid="it"+it.uid.substr(2)
  it.erase("hands")
 s.pack.next=m.serial+1
 for id in m.progress:
  var g=s.characters[id].progress
  if g.get("craft"):
   var craft=g.craft.duplicate(true)
   for i in range(craft.analyzed.size()):craft.analyzed[i]=craft.analyzed[i].replace("g-","it")
   if craft.get("prepared"):craft.prepared=craft.prepared.replace("g-","it")
   g.craft=craft
 if not States.project(s,m,native_state,original):return ""
 var output=JSON.stringify(v,"",false,true)
 if not parse(output):return ""
 return output

static func create_file(path,text):
 if FileAccess.file_exists(path) or not text or not path.to_lower().ends_with(".json"):return false
 var f=FileAccess.open(path,FileAccess.WRITE)
 if not f:return false
 f.store_string(text)
 f.close()
 return FileAccess.get_file_as_string(path)==text

# Only commit a projection that can be independently replayed from HTML.
static func opening(n,src,base):
 if not src or not src.get("battle") or not n.get("battle"):return ""
 var b=n.battle
 var prior=src.battle
 if not States.copy_equal(b.retry,prior.retry):return ""
 var json=JSON.new()
 if json.parse(base,false)!=OK:return ""
 if b.get("restarted"):
  if not prior.lost:
   var proof=b.get("defeatProof")
   if not proof is Dictionary or not proof.get("battle") is Dictionary or not proof.battle.get("lost"):return ""
   var previous=src.duplicate(true)
   for k in ["battle","progress","pack","inventory"]:
    if not proof.get(k) is Dictionary:return ""
    previous[k]=proof[k].duplicate(true)
   if not previous.battle.get("units") is Array or not previous.battle.get("log") is Array:return ""
   previous.battle.retry=prior.retry
   previous.rpg=n.rpg
   if not States.Link.project(json.data.state,previous):return ""
   var verified=parse(JSON.stringify(json.data,"",false,true))
   if not verified or not verified.get("battle",{}).get("lost"):return ""
  if not States.Link.reset_snapshot(json.data.state,b):return ""
 if not States.Link.project(json.data.state,n):return ""
 var out=JSON.stringify(json.data,"",false,true)
 var check=parse(out)
 if not check or not check.get("battle"):return ""
 for k in check.battle:
  if k not in ["retry","commands"] and not States.copy_equal(check.battle[k],b.get(k)):return ""
 for k in ["progress","inventory","flags","pack","mapId","player","activeCharacter","rpg","volume","talk","phase","followers","facing","resources","journal","seen","quests","visit","tags","stones","history","transcript","training","beforeCampaign"]:
  if not check.get(k) and not n.get(k):continue
  if not States.copy_equal(check.get(k),n.get(k)):return ""
 return out

static func after_patrol(n,src,base):
 var id=States.PATROL
 if n.mapId!="hall_1f" or src.mapId!=id or not n.history.get(id) is Dictionary or n.visit!=src.visit+1:return ""
 var b=n.history[id]
 if not b.get("won") or b.get("training") or not b.has("units") or b.get("id")!=id:return ""
 var payload=JSON.parse_string(base)
 var s=payload.state
 if not s.get("positions") is Dictionary or s.receipts.has("won/"+id):return ""
 # Validate terminal combat independently, even if the player has already left.
 var terminal=src.duplicate(true)
 terminal.battle=b
 terminal.rpg=n.rpg
 for u in b.units:
  if u.enemy:continue
  var p=terminal.progress[u.id]
  for k in ["hp","mana","stamina","exhaustion"]:p[k]=u[k]
  for k in ["uses","practice","skills"]:p[k]=n.progress[u.id][k]
 if not opening(terminal,src,base):return ""
 if not States.Link.project(s,terminal):return ""
 var compact=[]
 for a in s.battle.units:compact.append({"id":a.id,"hp":a.hp,"state":a.state,"ap":a.ap,"status":a.status})
 if not s.has("battleHistory"):s.battleHistory={}
 s.battleHistory[id]={"turn":b.turn,"secured":b.secured,"log":b.log,"units":compact}
 s.receipts["won/"+id]=true
 for a in s.battle.units:
  if a.enemy:continue
  var g=s.characters[a.id].progress
  var p=n.progress[a.id]
  for k in ["hp","mana","stamina","exhaustion","level","xp","priest"]:
   if p.has(k):g[k]=p[k]
 s.positions[id]=s.player
 s.mapId=n.mapId
 s.visit=n.visit
 s.player={"x":n.player.x,"y":n.player.y,"dir":n.get("facing",0)}
 s.phase="world"
 s.battle=null
 s.party=["charles","katarina"] if s.flags.get("katarinaJoined") else ["charles"]
 for k in ["patrolPassed","beerRaidComplete",id]:s.flags[k]=true
 s.quests.beer_for_hird.raid.complete=true
 for i in [1,0]:s.journal.push_front({"text":n.journal[i],"kind":"note"})
 var out=JSON.stringify(payload,"",false,true)
 var verified=parse(out)
 if not verified:return ""
 for k in ["mapId","player","activeCharacter","progress","rpg","flags","inventory","quests","pack","journal","visit","volume","resources","tags","seen","stones","facing","followers","talk","phase","reader","training"]:
  if k=="reader" and not n.get("reader",{}).get("archive"):continue
  if not verified.get(k) and not n.get(k):continue
  if not States.copy_equal(verified.get(k),n.get(k)):return ""
 return out

# Start from the actual pre-combat world snapshot. No foreign battle seed,
# inventory or deployments are copied from a sample game.
static func native_patrol(n):
 var b=n.battle
 if b.get("id")!=States.PATROL or b.get("training") or not b.get("retry") is Dictionary:return ""
 var checkpoint=b.retry.duplicate(true)
 if checkpoint.get("mapId")!="patrol_road" or checkpoint.get("battle") or checkpoint.get("visit")!=n.visit-1 or not checkpoint.flags.get("kegsSwapped") or checkpoint.inventory.get("beer_keg",0)<2:return ""
 checkpoint.volume=n.get("volume",100)
 var base=encode(checkpoint)
 if not base:return ""
 return start_from_world(n,base,false)

static func start_from_world(n,base,chapter):
 var b=n.battle
 var v=JSON.parse_string(base)
 var s=v.state
 var m=Model.new()
 var stage=parse(base)
 if not stage or not m.restore(stage.duplicate(true)):return ""
 if not s.get("positions") is Dictionary:return ""
 if chapter:s.log.append(Episodes.answer("В бой"))
 var f=States.Fight.new(m)
 f.start(b.id)
 var retry={"visit":s.visit,"preferredItem":s.get("preferredItem","")}
 for k in ["characters","inventory","pack","receipts"]:retry[k]=s[k].duplicate(true)
 s.positions[s.mapId]=s.player
 s.mapId=b.id
 s.phase="battle"
 s.talk=null
 s.visit=m.visit
 s.player={"x":m.tile.x,"y":m.tile.y,"dir":m.maps[b.id].spawn[2]}
 s.followers={}
 s.party=f.side(false).map(func(a):return a.id)
 var initial=f.battle
 var units=[]
 for u in initial.units:
  var row={"spent":not u.ap,"status":{}}
  for key in States.Link.FIELDS+["resist","vulnerable","immune","damageType"]:
   if u.has(key):row[key]=u[key]
  units.append(row)
 s.battle={"id":b.id,"engine":34,"turn":1,"retry":retry,"units":units,"seed":initial.seed,"log":[],"seq":0,"action":"","secured":false,"selected":initial.selected,"message":f.goal.goal}
 if not States.Link.project(s,n):return ""
 var out=JSON.stringify(v,"",false,true)
 var check=parse(out)
 if not check:return ""
 for k in check.battle:
  if k not in ["retry","commands"] and not States.copy_equal(check.battle[k],b.get(k)):return ""
 for k in ["player","visit","activeCharacter","progress","volume","resources","tags","seen","stones"]:
  if not States.copy_equal(check.get(k),n.get(k)):return ""
 return out

static func final_dialog(m):
 var options=[]
 for item in m.read_data("finale"):
  options.append({"id":item.id,"label":item.label,"to":"!final","why":""})
 return {"key":"final","speaker":"bronn","options":options,"from":0,"prompt":"Зерекс в плену. Как поступить?","page":0,"textPage":0,"history":false}

static func ending(m,choice):
 if not Model.whole(m.tags.get("D")) or not Model.whole(m.tags.get("G")):return {}
 var score=m.tags.D*2+m.tags.G
 var data=m.chapter_data("endings")
 for o in m.chapter_data("finale"):
  if o.id!=choice:continue
  for e in data.endings:
   if score<e.min or score>e.max:continue
   var text=e.title+"\n"+o.text+"\n"+e.text
   var losses=[]
   for loss in e.losses:
    if not loss.get("requiresFlag") or m.flags.get(loss.requiresFlag):
     losses.append(loss.text)
     text+="\n"+loss.text
   return {"id":e.id,"losses":losses,"answer":o.label,"decision":o.text,"body":e.text,"letter":data.letters.mixed,"text":text+"\n\nПисьмо Бронна\n"+data.letters.mixed}
 return {}

static func chapter_land(s,m,n):
 var final=s.mapId=="E10" and s.get("episodeIndex")==10
 var id="reagent_hall" if final else "cauldron_hall"
 var ep="E10" if final else "E5"
 if final and (not n.history.has(id) or s.done.count(ep)!=1):return false
 if s.party!=["celestina","tan","bronn","pyrokar"]:return false
 if not s.get("followers") is Dictionary or not Model.whole(s.player.get("dir")) or s.player.dir<0 or s.player.dir>3:return false
 var used=[m.tile]
 for hero in s.party:
  if hero==s.activeCharacter:continue
  var q=s.followers.get(hero)
  if not q is Dictionary:return false
  for k in ["x","y","dir"]:
   if not Model.whole(q.get(k)):return false
  var cell=Vector2i(q.x,q.y)
  if m.blocked(cell) or cell in used or q.dir<0 or q.dir>3:return false
  used.append(cell)
 n.followers=s.followers.duplicate(true)
 n.player={"x":s.player.x,"y":s.player.y}
 n.facing=s.player.dir
 if not final:
  if not Episodes.hydrate(s,m,n):
   States.last_problem="Глава I · "+s.mapId+" · не совпадают журнал реплик, проверка, страницы или последствия выбора."
   return false
  return true
 var t=s.get("talk")
 if s.phase=="ending":
  if t or not s.flags.get("chapterComplete"):return false
  var detail=ending(m,s.story.get("finalChoice"))
  if not detail or detail.id!=s.story.get("ending") or detail.losses!=s.story.get("losses"):return false
  if s.log.size()!=1 or not s.log[0] is Dictionary or s.log[0].get("text")!=detail.answer or s.log[0].get("kind")!="answer":return false
  n.previous=detail.text
  n.flags.ending=detail.id
  n.flags.finalChoice=s.story.finalChoice
  n.phase="ending"
  n.reader={"archive":s.log,"text":0,"reply":0,"history":false}
  return true
 if s.phase!="world" or s.flags.get("chapterComplete") or s.log or not t is Dictionary:return false
 var ref=final_dialog(m)
 for key in ["key","speaker","options","prompt","from"]:
  if not States.copy_equal(ref[key],t.get(key)):return false
 if not Model.whole(t.get("page")) or t.page<0 or t.page>1 or t.get("textPage")!=0 or not t.get("history") is bool:return false
 n.reader={"archive":[],"text":0,"reply":t.page,"history":t.history}
 n.phase="final"
 return true

static func merge_journal(s,records):
 for key in records:
  if key not in ["old_men","beer_for_hird"]:s.quests[key]=records[key].duplicate(true)

static func checked_world(payload,n):
 merge_journal(payload.state,n.quests)
 var out=JSON.stringify(payload,"",false,true)
 var v=parse(out)
 if not v:return ""
 if n.history.size()!=v.history.size():return ""
 for id in v.history:
  var h=n.history.get(id)
  if not h is Dictionary:return ""
  if not h.has("beforeAward"):
   if not States.copy_equal(h,v.history[id]):return ""
   continue
  for k in ["log","turn","secured"]:
   if not States.copy_equal(h.get(k),v.history[id].get(k)):return ""
 # A choice ID in Godot is a native convenience flag. HTML stores the same
 # decision under story[episode] and must not gain an extra global flag.
 for key in Episodes.IDS:
  var answer=payload.state.story.get(key)
  if answer is String and n.flags.get(answer)==true:v.flags[answer]=true
 for key in ["branches","mapId","episodeIndex","player","activeCharacter","progress","rpg","flags","inventory","quests","pack","journal","visit","volume","resources","tags","seen","stones","facing","followers","talk","phase","training","beforeCampaign"]:
  if not v.get(key) and not n.get(key):continue
  if not States.copy_equal(v.get(key),n.get(key)):return ""
 return out

# Fold the verified native trace without replacing the imported source. Only
# actual arena records may cross a battle boundary. Settle each victory once.
static func chapter_chain(n,src,base):
 var work=n.duplicate(true)
 var active=n.get("battle",{})
 for arena in ["cauldron_hall","reagent_hall"]:
  var id=States.Link.ARENAS[arena]
  var entered=src.mapId==arena
  if not entered and (src.episodeIndex>Episodes.IDS.find(id) or (n.episodeIndex<=Episodes.IDS.find(id) and active.get("id")!=arena)):continue
  var live=active.get("id")==arena
  var b=active if live else n.history.get(arena)
  if not b is Dictionary or not b.get("retry") is Dictionary or b.get("training"):return ""
  if not entered:
   var pos=work.journey.map(func(x):return x.get("id")).find(id)
   if pos<0 or work.journey.size()<=pos:return ""
   var row=work.journey[pos]
   if not row is Dictionary or row.get("id")!=id or not row.get("log") is Array or not row.get("player") is Dictionary:return ""
   var retry=b.retry.duplicate(true)
   if retry.get("mapId")!=id or retry.get("visit")!=row.get("visit") or not retry.get("player") is Dictionary:return ""
   var log=row.log.duplicate(true)
   if not States.copy_equal(log.pop_back(),Episodes.answer("В бой")):return ""
   retry.merge({"phase":"result","facing":row.player.get("dir"),"followers":row.get("followers"),
    "volume":n.volume,"reader":{"archive":log,"reply":0,"text":0,"history":false},
    "beforeCampaign":n.beforeCampaign,"journey":work.journey.slice(0,pos),"trail":row.get("trail"),"lastCheck":row.get("check")},true)
   for k in ["x","y"]:
    if retry.player.get(k)!=row.player.get(k):return ""
   if row.has("packOps"):retry.packOps=row.packOps
   var payload=JSON.parse_string(base)
   if not Episodes.project(payload.state,retry):return ""
   if payload.state.story[id]!=row.get("answer") or not States.copy_equal(retry.tags,row.get("tags")) or not States.copy_equal(retry.resources,row.get("resources")):return ""
   base=checked_world(payload,retry)
   if not base:return ""
   work.journey=work.journey.slice(pos+1)
   if live:
    if work.journey or work.trail:return ""
    return start_from_world(n,base,true)
   var pre=parse(base)
   var m=Model.new()
   if not pre or not m.restore(pre):return ""
   var start=States.Fight.new(m)
   start.start(arena)
   var initial=m.snapshot()
   initial.battle=start.battle
   initial.volume=n.volume
   base=start_from_world(initial,base,true)
   if not base:return ""
   src=parse(base)
   if not src:return ""
  if live:return ""
  var after=work.duplicate(true)
  after.history[arena].retry=src.battle.retry
  if arena=="cauldron_hall":
   var next=active if active.get("id")=="reagent_hall" else n.history.get("reagent_hall",{})
   if next:
    if not next is Dictionary or not next.get("retry") is Dictionary:return ""
    for k in ["rpg","inventory","pack"]:
     if not next.retry.has(k):return ""
     after[k]=next.retry[k]
  base=chapter_return(after,src,base,true)
  if not base:return ""
  src=parse(base)
  if not src:return ""
 if active:return ""
 if src.get("phase")=="final":
  if work.journey or work.trail:return ""
  if n.phase=="ending":return chapter_finish(work,src,base)
  if n.phase!="final":return ""
  var payload=JSON.parse_string(base)
  payload.state.talk.page=n.reader.reply
  payload.state.talk.history=n.reader.history
  return checked_world(payload,work)
 var payload=JSON.parse_string(base)
 if not Episodes.project(payload.state,work):return ""
 return checked_world(payload,work)

static func chapter_return(n,src,base,intermediate=false):
 var id=src.mapId
 var final=id=="reagent_hall"
 if not intermediate and (n.mapId!=("E10" if final else "E6") or n.visit!=src.visit+(1 if final else 2)):return ""
 var b=n.history.get(id)
 if not b is Dictionary or not b.get("won") or not b.get("beforeAward") is Dictionary:return ""
 var terminal=src.duplicate(true)
 terminal.battle=b.duplicate(true)
 terminal.progress=terminal.battle.beforeAward
 terminal.battle.erase("beforeAward")
 terminal.rpg=terminal.battle.get("beforeRpg",n.rpg)
 terminal.battle.erase("beforeRpg")
 # Inventory can change after the victory. Validate the arena snapshot first.
 terminal.pack=terminal.battle.get("beforePack",n.pack)
 terminal.inventory=terminal.battle.get("beforeCounts",n.inventory)
 terminal.battle.erase("beforePack")
 terminal.battle.erase("beforeCounts")
 var raw=opening(terminal,src,base)
 if not raw:return ""
 var payload=JSON.parse_string(raw)
 var s=payload.state
 if not s.get("positions") is Dictionary or s.receipts.has("won/"+id) or s.currentEpisode in s.done:return ""
 var m=Model.new()
 if not m.restore(terminal.duplicate(true)):return ""
 var f=States.Fight.new(m)
 f.battle=terminal.battle
 f.settle()
 if not intermediate and not States.copy_equal(m.progress,n.progress):return ""
 var compact=[]
 for a in s.battle.units:
  compact.append({"id":a.id,"hp":a.hp,"state":a.state,"ap":a.ap,"status":a.status})
  if a.enemy:continue
  var p=m.progress[a.id]
  for k in ["hp","mana","stamina","exhaustion","level","xp","priest"]:
   if p.has(k):s.characters[a.id].progress[k]=p[k]
 if not s.has("battleHistory"):s.battleHistory={}
 s.battleHistory[id]={"turn":b.turn,"secured":b.secured,"log":b.log,"units":compact}
 s.receipts["won/"+id]=true
 s.flags[id]=true
 s.positions[id]=s.player
 s.done.append(s.currentEpisode)
 s.episodeIndex+=1
 var spawn=m.maps[s.currentEpisode].spawn
 if not final:
  s.positions[s.currentEpisode]={"x":spawn[0],"y":spawn[1],"dir":spawn[2]}
  s.currentEpisode="E6"
  s.objective=m.read_data("episodes").episodes[5].location+" · подойдите к отметке."
 else:
  s.talk=final_dialog(m)
  s.log=[]
 s.mapId=n.mapId
 s.visit=n.visit
 s.player={"x":n.player.x,"y":n.player.y,"dir":n.facing}
 s.phase="world"
 s.battle=null
 s.party=["celestina","tan","bronn","pyrokar"]
 s.followers=n.followers
 for entry in m.read_data("battles").maps:
  if entry.id==id:s.journal.push_front({"text":entry.victory,"kind":"note"})
 if intermediate:
  s.mapId=s.currentEpisode
  s.visit=src.visit+(1 if final else 2)
  if not Episodes.arrive(s,m):return ""
  return JSON.stringify(payload,"",false,true)
 if n.get("phase")=="ending":return chapter_finish(n,{"phase":"final","mapId":"E10"},JSON.stringify(payload,"",false,true))
 return checked_world(payload,n)

static func chapter_finish(n,src,base):
 if src.get("mapId")!="E10" or src.get("phase")!="final" or n.get("phase")!="ending":return ""
 var payload=JSON.parse_string(base)
 var s=payload.state
 var m=Model.new()
 if not m.restore(n.duplicate(true)):return ""
 var detail=ending(m,n.flags.get("finalChoice"))
 if not detail or detail.text!=n.previous:return ""
 s.story.finalChoice=n.flags.finalChoice
 s.story.ending=detail.id
 s.story.losses=detail.losses
 s.log=[{"speaker":s.activeCharacter,"text":detail.answer,"kind":"answer"}]
 s.flags.chapterComplete=true
 s.phase="ending"
 s.talk=null
 return checked_world(payload,n)

# Build the ordinary HTML checkpoint from the *actual* Godot fork, then
# validate the campaign exactly as for an imported chapter. Never synthesize
# a skipped encounter or an author decision.
static func fork_origin(n):
 var before=n.get("beforeCampaign")
 if not before is Dictionary or before.get("mapId")!="fork" or before.get("battle") or before.get("beforeCampaign"):return ""
 if not before.get("flags",{}).get("chapter1Unlocked") or before.flags.get("campaignStarted"):return ""
 var checkpoint=before.duplicate(true)
 var old=checkpoint.get("history",{})
 if not old is Dictionary or old.size()>1 or (old and not old.has(States.PATROL)):return ""
 checkpoint.history={}
 checkpoint.volume=n.volume
 checkpoint.facing=checkpoint.get("heading",3)
 if checkpoint.facing<0:checkpoint.facing=3
 checkpoint.phase="fork"
 checkpoint.reader={"archive":[],"reply":0,"text":0,"history":false}
 var raw=encode(checkpoint)
 if not raw:return ""
 var payload=JSON.parse_string(raw)
 var s=payload.state
 var m=Model.new()
 if not m.restore(checkpoint):return ""
 s.objective="Выберите, за кем идти."
 s.log=[{"speaker":"narrator","text":States.TEXT},{"kind":"answer","speaker":"charles","text":States.FORK[0].label}]
 s.talk=null
 if not before.get("htmlSource"):
  for id in m.visited:
   var pos=m.visited[id]
   if not m.maps.has(id) or not pos is Dictionary:return ""
   for key in ["x","y","dir"]:
    if not Model.whole(pos.get(key)) or pos[key]<0:return ""
   if pos.x>=m.maps[id].w or pos.y>=m.maps[id].h or pos.dir>3:return ""
   s.positions[id]=pos.duplicate(true)
  s.journal=[]
  for line in before.journal:s.journal.append({"kind":"note","text":line})
  for id in before.quests:
   if not s.quests.has(id):s.quests[id]={}
   if not before.quests[id] is Dictionary:return ""
   s.quests[id].merge(before.quests[id],true)
  if old:
   var b=old[States.PATROL]
   if not b is Dictionary or b.get("training") or not b.get("won") or not b.get("retry") is Dictionary or not before.flags.get("patrolPassed"):return ""
   var prior=Model.new()
   if not prior.restore(b.retry.duplicate(true)) or prior.area!="patrol_road":return ""
   var f=States.Fight.new(prior)
   f.start(States.PATROL)
   if not States.Link.new().apply_commands(f,{"version":1,"commands":b.get("commands")}):return ""
   if not f.battle.won:return ""
   for key in ["units","seq","turn","seed","log","secured","claims","commands"]:
    if not States.copy_equal(f.battle[key],b.get(key)):return ""
   var compact=[]
   for a in f.battle.units:
    compact.append({"id":a.id,"hp":a.hp,"state":a.state,"ap":a.ap,"status":States.Link.statuses(a,{})})
   s.battleHistory={States.PATROL:{"turn":b.turn,"secured":b.secured,"log":b.log,"units":compact}}
   s.receipts.merge(b.claims,true)
   s.receipts["won/"+States.PATROL]=true
   f.settle()
   if not States.copy_equal(prior.progress,before.progress):return ""
 s.beforeCampaign=s.duplicate(true)
 s.positions.fork=s.player
 s.flags.campaignStarted=true
 s.party=["celestina","tan","bronn","pyrokar"]
 s.activeCharacter="celestina"
 s.characters.celestina.status="На ногах"
 s.characters.celestina.canMove=true
 s.tracked=""
 s.episodeIndex=0
 s.currentEpisode="E1"
 s.mapId="E1"
 s.visit+=1
 m.flags.campaignStarted=true
 if not Episodes.arrive(s,m):return ""
 var ep=m.read_data("episodes").episodes[0]
 s.log=ep.beats
 s.talk=Episodes.choice(ep)
 s.objective=ep.title
 raw=JSON.stringify(payload,"",false,true)
 var start=parse(raw)
 if not start:return ""
 var work=n.duplicate(true)
 var snapshots=[work]
 for id in ["cauldron_hall","reagent_hall"]:
  var battle=work.history.get(id,work.get("battle",{}))
  if battle.get("id")==id:
   if not battle.get("retry") is Dictionary:return ""
   snapshots.append(battle.retry)
   # The hero may have changed equipment after victory. Project the 
   # independently captured end-of-battle inventory just like a retry.
   if battle.has("beforePack"):
    var inventory=battle.beforePack
    if not inventory is Dictionary or not inventory.get("items") is Array:return ""
    if not battle.get("beforeCounts") is Dictionary or not battle.get("beforeRpg") is Dictionary:return ""
    battle.beforeCounts.merge(start.inventory)
    battle.beforeRpg.merge(start.rpg)
    if not project_uids(inventory,m):return ""
   for cmd in battle.get("commands",[]):
    if cmd is Array and cmd.size()==3 and cmd[1]=="drink" and cmd[2] is String:cmd[2]=cmd[2].replace("g-","it")
 for frame in snapshots:
  if not States.copy_equal(frame.get("quests"),before.quests):return ""
  if not States.copy_equal(frame.get("history",{}).get(States.PATROL),old.get(States.PATROL)):return ""
  if old:frame.history[States.PATROL]=start.history[States.PATROL]
  frame.quests=start.quests
  frame.flags.merge(start.flags)
  frame.inventory.merge(start.inventory)
  frame.rpg.merge(start.rpg)
  if not project_uids(frame.pack,m):return ""
 # Convert only references to native item UIDs, never free-form metadata.
 for row in work.journey+[work]:
  if not row is Dictionary or not row.get("packOps",[]) is Array:return ""
  for op in row.get("packOps",[]):
   if not op is Array or op.size()<2 or not op[1] is String:return ""
   if op[0] in ["hand","move","drink","wear"] and op[1].begins_with("g-"):
    op[1]="it"+op[1].substr(2)
 work.beforeCampaign=start.beforeCampaign
 return chapter_chain(work,start,raw)

static func project_uids(pack,m):
 if not pack is Dictionary or not pack.get("items") is Array:return false
 for item in pack.items:
  if not item is Dictionary or not item.get("uid") is String or not m.item_defs.has(item.get("id")):return false
  if item.uid.begins_with("g-"):item.uid="it"+item.uid.substr(2)
  if m.item_defs[item.id].has("hands"):item.hands=m.item_defs[item.id].hands
 return true
