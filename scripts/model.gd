extends RefCounted

const steps = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const Grid=preload("res://scripts/grid.gd")
const Stones=preload("res://scripts/stones.gd")
var origin=""
# Consecutive chapter exits and actual moves since the last exit.
const Branches=preload("res://scripts/branches.gd")
var branches={}
var frames={}
var journey=[]
# Reproduce the actions against the incoming ledger. Never replace a ledger
# wholesale with the coordinates or quantities requested by an outgoing slot.
var pack_ops=[]
func remember_pack(row):
 if flags.get("campaignStarted") and area.begins_with("E") and area.substr(1).is_valid_int():
  pack_ops.append(row)

func choose_school(id,key):
 if not paths.select(id,key):return false
 remember_pack(["school",key,id,0])
 return true

func assign_skill(id,index,skill):
 if not paths.assign(id,index,skill):return false
 remember_pack(["skill",str(index),id,skill])
 return true

func promote_row(id,row):
 if row<0 or row>2 or not progress.has(id):return false
 var state=paths.state
 if not state.has("rows"):state.rows={}
 var order=state.rows.get(id,[0,1,2]).duplicate()
 order.erase(row)
 order.push_front(row)
 state.rows[id]=order
 remember_pack(["row",str(row),id,0])
 return true

func hand_item(uid,hero):
 if hero not in roster():return false
 for it in carried:
  if it.uid!=uid:continue
  if it.slot or it.owner not in ["shared",hero]:return false
  remember_pack(["hand",uid,hero,it.owner])
  it.erase("cell")
  it.owner="shared" if it.owner==hero else hero
  return true
 return false

func field_drink(uid,hero):
 if hero!="pyrokar" or hero not in roster():return false
 var p=progress[hero]
 var rules=read_data("tactics")
 var cap=rules.heroes[hero].mana+gear(hero).mana
 for it in carried:
  if it.uid!=uid:continue
  var d=item_defs[it.id]
  if not d.has("potion") or it.owner not in ["shared",hero] or it.slot or p.mana>=cap or bag.get(it.id,0)<1:return false
  if d.potion=="small" and rules.schoolThresholds.filter(func(t):return t<=p.school).size()>=3:return false
  remember_pack(["drink",uid,hero,it.owner])
  p.mana=mini(cap,p.mana+d.restore)
  bag[it.id]-=1
  carried.erase(it)
  return true
 return false
var visited={}
var heading=-1
var trail=""
var paths
var stones={}
var maps: Dictionary
var graph: Dictionary
var characters: Dictionary
var doors: Dictionary
var flags := {}
var bag := {}
var who := "celestina"
var progress={}
var item_defs={}
var visit=0
var area := "charles_room"
var tile := Vector2i.ZERO

func read_data(id: String):
 return JSON.parse_string(FileAccess.get_file_as_string("res://data/"+id+".json"))

func _init():
 paths=preload("res://scripts/paths.gd").new(self)
 maps=read_data("maps")
 characters=read_data("characters")
 equipment=read_data("equipment")
 graph=read_data("scenario")
 doors=read_data("transitions")
 for item in read_data("items").items:
  item_defs[item.id]=item
  if item.get("initial",0)>0:
   if item.id=="gold":bag.gold=int(item.initial)
   else:grant(item.id,int(item.initial))
 enter(area)
 var rules=read_data("tactics")
 for id in rules.heroes:
  var h=rules.heroes[id]
  progress[id]={"skills":h.skills.duplicate(),"practice":{},"level":1,"xp":0,"hp":h.hp,"mana":h.get("mana",0),"school":0,"spell":0,"boost":0,"uses":{}}
  progress[id].stamina=h.stamina
  progress[id].exhaustion=0
  if h.has("school"):progress[id].talents=0
  if rules.traditions.has(id):
   var t=rules.traditions[id]
   progress[id].priest={"name":t.name,"base":t.energy,"energy":t.energy,"sense":0,"calls":0,"visit":-1,"history":[],"free":false}
  var key="suit_"+id
  grant(key)
  carried.back().owner=id
  carried.back().slot="armor"

func rules_heroes():return read_data("tactics").heroes.keys()

func enter(id: String):
 if area!=id and visit>0:quest_step("Get_out_from_location",area)
 if heading>=0:visited[area]={"x":tile.x,"y":tile.y,"dir":heading}
 if area!=id or visit>0:visit+=1
 area=id
 var p=maps[id].spawn
 heading=int(p[2])
 tile=Vector2i(p[0],p[1])
 quest_step("Get_in_location",area)

static func iso(x,y,z=0):
 return Vector2((x-y)*48,(x+y)*24-48*z)

static func inverse(v:Vector2,z=0):
 return Vector2((v.y+48*z)/48+v.x/96,(v.y+48*z)/48-v.x/96)

static func depth(x,y,z=0):
 return 1000+floori(20*(x+y)+10*z+0.5)

func roster():
 if flags.get("campaignStarted"):return ["celestina","tan","bronn","pyrokar"]
 if not flags.get("prologue2Complete"):return [who]
 return ["charles","katarina"] if flags.get("katarinaJoined") else ["charles"]

func visible(o):
 var asset=o.get("asset","")
 if asset is String and asset.begins_with("@") and asset.substr(1) in roster():
  var meta=maps[area].get("editorMeta",{})
  if not (meta.get("schema")=="sancr.location" and meta.get("version")==1 and o.get("id") in meta.get("authored",[])):return false
 return (not o.has("until") or not flags.get(o.until,false)) and (not o.has("when") or flags.get(o.when,false))

func occupied(o,point):
 for xy in o.get("cells",[[o.x,o.y]]):
  if point.x==xy[0] and point.y==xy[1]:
   return true
 return false

func blocked(p):
 var m=maps[area]
 if p.x<0 or p.y<0 or p.x>=m.w or p.y>=m.h:
  return true
 for o in m.objects:
  if visible(o) and o.get("solid",true) and occupied(o,p):
   return true
 return false

func route(target:Dictionary,adjacent:bool,obstacles=[],origin=null):
 var start=tile if origin==null else origin
 var seen={start:true}
 var todo=[[start,[]]]
 while todo.size()>0:
  var node=todo.pop_front()
  var p=node[0]
  var path=node[1]
  if not adjacent and occupied(target,p):
   return path
  for delta in steps:
   var v=p+delta
   if adjacent and occupied(target,v):
    return path
   if not seen.has(v) and v not in obstacles and not blocked(v):
    seen[v]=true
    todo.append([v,path+[v]])
 return null

func choose(o,scene=""):
 if reason(o)!="":return "?"
 if scene:
  for key in o.get("flags",[]):flags[key]=true
  quest_step("dia_npc_name",scene,o.id)
 if o.get("optional",false):seen[o.id]=true
 if o.id=="plans":flags.heardTardin=true
 if o.id=="cache":flags.heardGrudo=true
 transcript.append(o.label)
 var dest=o.to
 if graph.has(dest):
  return dest
 match dest:
  "!stones":return "#stones"
  "!heal": flags.tutorialStarted=true
  "!table": flags.table=true
  "!restRoom":
   who="celestina"
   flags.prologue1Complete=true
   enter("celestina_room")
  "!slept":
   who="charles"
   flags.prologue2Complete=true
   enter("charles_room")
  "!join":
   flags.katarinaJoined=true
   flags.talkedKatarina=true
  "!katarina","!bronn","!pyrokar","!apologized","!xand":
   var name_id=dest.substr(1)
   if name_id=="apologized":
    flags.bronnBranch=true
    name_id="bronn"
   flags["talked"+name_id.capitalize()]=true
   if name_id=="pyrokar":flags.pyrokarSpoken=true
   if name_id=="xand":
    flags.oldMenStarted=true
    quests.old_men={"started":true}
  "!ordinary_offering","!katarina_offering":
   spend("bread")
   spend("alcohol_flask" if dest=="!ordinary_offering" else "meat")
   flags.ancestorOffering=true
   flags.katarinaBlessing=dest=="!katarina_offering"
  "!fix_all","!fix_sediment","!fix_flavour","!fix_sparkle":
   if dest in ["!fix_all","!fix_sediment"]:flags.repairSediment=true
   if dest in ["!fix_all","!fix_flavour"] and not flags.get("repairFlavour"):
    spend("fresh_hops")
    spend("wormwood" if bag.get("wormwood") else "juniper")
    flags.repairFlavour=true
   if dest in ["!fix_all","!fix_sparkle"] and not flags.get("repairSparkle"):
    spend("honey" if bag.get("honey") else "young_wort")
    flags.repairSparkle=true
   if flags.get("repairSediment") and flags.get("repairFlavour") and flags.get("repairSparkle"):
    flags.beerRepaired=true
    flags.beerHerrickComplete=true
  "!acceptBeer":
   flags.beerStarted=true
   flags.talkedTan=true
   quests.beer_for_hird={"started":true}
  "!unlock_herrick_route":flags.herrickRoute=true
  "!unlock_grudo_route":flags.raidRoute=true
  "!ask_balin":return "balin"
  "!grudo_doubt":return "grudoDoubt"
  "!accept_raid":flags.raidAccepted=true
  "!pay_hillmi":
   flags.letterPending=true
   resources.gold-=15
   bag.gold=resources.gold
  "!patrol_bribe","!patrol_market","!patrol_fake","!patrol_sleep":
   if dest=="!patrol_bribe":resources.gold-=20
   if dest=="!patrol_fake":spend("decoy_keg",2)
   bag.gold=resources.gold
   if dest=="!patrol_sleep":flags.patrolAsleep=true
   flags.patrolPassed=true
   flags.beerRaidComplete=true
   enter("hall_1f")
  "!patrol_fight":return "#battle"
  "!supply":
   flags.beerTurnedIn=true
   quests.beer_for_hird={"complete":true}
   if flags.get("beerRaidComplete"):spend("beer_keg",2)
  "!close","!close_dialogue": pass
  _: return "?"
 var complete=true
 for k in ["Katarina","Tan","Bronn","Pyrokar","Xand"]:
  if not flags.get("talked"+k):complete=false
 if complete:
  flags.prologue3Complete=true
  flags.chapter1Unlocked=true
 return ""

func spend(id,count=1):
 if bag.get(id,0)<count:return false
 bag[id]-=count
 for i in range(count):
  for it in carried:
   if it.id==id and it.owner!="chest":
    carried.erase(it)
    break
 return true

func issue_kit():
 if flags.get("kit34"):return false
 for it in item_defs.values():
  if it.get("optional") and not (it.get("suit") and bag.get(it.id)):grant(it.id)
 flags.kit34=true
 return true

func chest_open():
 return area=="charles_room" and flags.get("prologue2Complete",false)
func chest_move(uid):
 if not chest_open():return false
 for it in carried:
  if it.uid==uid and not it.slot and it.owner in ["shared","chest"]:
   var take=it.owner=="chest"
   it.erase("cell")
   it.owner="shared" if take else "chest"
   bag[it.id]+=1 if take else -1
   return true
 return false

func use(id):
 if id=="chest":return "#chest" if chest_open() else "?"
 if id=="advance":return "#episode" if flags.get("campaignStarted") else "?"
 if area=="fork":return "#exit" if id=="charles" else "#chapter"
 if id=="hearth":return "#hearth"
 if id in ["pyrokar","xand"] and flags.get("talked"+id.capitalize()):return "#bio"+id
 if id=="bed_charles":
  if flags.get("tutorialStarted") and not flags.get("charlesSpellHealed"):
   flags.charlesSpellHealed=true
   return "healed"
  if bag.get("healing_potion",0)>0:
   spend("healing_potion")
   flags.charlesRecovered=true
   quest_step("Use_an_object_on","bed_charles")
   who="charles"
   return "recover"
 if id=="table_potion" and flags.get("charlesSpellHealed") and not flags.get("potionTaken"):
  flags.potionTaken=true
  grant("healing_potion")
  return ""
 if id=="rest" and not flags.get("prologue2Complete"):
  return "sleep"
 if id=="shelf_ingredients" and not flags.get("ingredients"):
  for k in ["honey","young_wort","fresh_hops","wormwood","juniper","bread","meat","alcohol_flask"]:grant(k)
  flags.ingredients=true
  return ""
 if id=="cold_cellar":
  flags.coldCellarReady=true
  return ""
 if id in ["herrick","counter"]:
  if not flags.get("herrickRoute"):return "?"
  if not flags.get("kegsInspected"):
   flags.kegsInspected=true
   grant("Key002-Pdvl")
  return "herrick"
 if id=="minzen":
  flags.visitedMinzen=true
  return ""
 if id=="ancestor_altar" or id=="grudo" and area=="hideout":
  return "?" if flags.get("ancestorOffering") else "hideout_grudo"
 if id=="katarina" and flags.get("talkedKatarina"):return "invite"
 if id=="market_crates":
  if not flags.get("marketInfo"):grant("field_notes")
  flags.marketInfo=true
  return ""
 if id=="barrels_hidden" and not flags.get("kegsSwapped"):
  if not flags.get("letterReceived") or not flags.get("raidAccepted") or flags.get("beerTurnedIn"):return "?"
  flags.kegsSwapped=true
  quest_step("Put_an_object","barrels_hidden")
  grant("decoy_keg",2)
  grant("beer_keg",2)
  return ""
 if id=="dvalin":return "askBrothers"
 if id=="wagon" or id=="patrol_guard":return "patrol" if flags.get("kegsSwapped") and not flags.get("patrolPassed") and bag.get("beer_keg",0)>=2 else "?"
 if id=="grudo" and not flags.get("raidRoute"):return "?"
 if id=="hillmi" and not flags.get("raidAccepted"):return "?"
 if id=="tardin" and not flags.get("beerStarted"):return "?"
 if id=="tan" and flags.get("talkedTan"):return "tanAgain"
 if id=="bronn" and flags.get("talkedBronn"):return "bronnAgain"
 if doors.get(area,{}).has(id):
  var t=doors[area][id]
  if t.get("closed") or not t.get("map") or (t.get("require") and not flags.get(t.require)):return "?"
  if t.get("map")=="patrol_road" and (bag.get("beer_keg",0)<2 or not flags.get("kegsSwapped") or flags.get("patrolPassed")):return "?"
  if area=="celestina_room" and not flags.get("prologue2Complete"):
   return "?"
  if t.get("lock"):
   var latch=t.lock.get("stateId","unlocked")
   if not t.lock.keep or not flags.get(latch):
    if not bag.get(t.lock.item):return "?"
    if t.lock.consume and not spend(t.lock.item):return "?"
    if t.lock.keep:flags[latch]=true
  enter(t.map)
  if t.get("spawn"):
   tile=Vector2i(t.spawn[0],t.spawn[1])
   heading=int(t.spawn[2])
  if t.get("setFlag"):flags[t.setFlag]=true
  if area=="hall_1f" and flags.get("letterPending"):
   flags.letterPending=false
   flags.letterReceived=true
   grant("contact_letter")
  if area=="hall_1f" and not flags.get("talkedKatarina"):return "katarina"
  if area=="patrol_road":return "patrol"
  return ""
 if graph.has(id):
  return id
 return "?"

var seen={}
var episode_index=-1
var tags={"C":0,"G":0,"D":0}
var resources={"faith":3,"unity":3,"frost":0,"gold":35,"ancestorReputation":null}
var quests={}
var journal=[]
var equipment={}
var carried=[]
var history={}
var previous=""
var transcript=[]
var serial=0

func grant(id,count=1):
 bag[id]=bag.get(id,0)+count
 for i in range(count):
  serial+=1
  carried.append({"uid":"g-"+str(serial),"id":id,"owner":"shared","slot":""})

 quest_step()

func gear(id):
 var out={"divine":0,"armor":0,"mana":0,"chance":0,"regen":0,"strength":0,"pierce":0,"drain":0,"resist":{},"weapon":{}}
 for item in carried:
  if item.owner!=id or not item.slot:continue
  var d=item_defs.get(item.id,{})
  if item.slot=="right" and d.has("family"):out.weapon=d
  out.armor+=d.get("defense",0)+item.get("enchant",{}).get("armor",0)
  for k in ["divine","mana","chance","regen","strength","pierce","drain"]:out[k]+=d.get(k,0)
  for k in d.get("resist",{}):out.resist[k]=out.resist.get(k,0)+d.resist[k]
 return out

func practice(id,family):
 var stats=progress.get(id,{})
 if not stats.get("skills",{}).has(family):return
 stats.practice[family]=stats.practice.get(family,0)+1
 if int(stats.practice[family])%3==0:stats.skills[family]=min(100,stats.skills[family]+1)

func allowed_slots(id):
 var def=item_defs.get(id,{})
 if def.get("hands")==2:return ["right"]
 var permitted=[]
 for k in def.get("slots",[]):
  if paths.layout.slots.has(k):permitted.append(k)
 for k in equipment:
  if id in equipment[k].items:permitted.append(k)
 return permitted

func equip(uid,slot,hero=""):
 var wearer=hero if hero else who
 var item=null
 for o in carried:
  if o.uid==uid:item=o
 if not item:return false
 if item.owner not in ["shared",wearer] or not progress.has(wearer):return false
 var def=item_defs.get(item.id,{})
 if slot and def.has("family"):
  var skill=progress[wearer].skills.get(def.family,-1)
  var ranks=read_data("tactics").ranks
  if skill<ranks[int(def.get("rank",0))]:return false
 if slot!="" and not slot in allowed_slots(item.id):return false
 if slot!="" and def.get("models",[]).size() and not wearer in def.models:return false
 for o in carried:
  if o.owner!=wearer or o.uid==uid:continue
  if slot=="left" and o.slot=="right" and item_defs[o.id].get("hands",1)==2:return false
  if slot and (o.slot==slot or slot=="right" and def.get("hands",1)==2 and o.slot=="left"):return false
 if item.slot==slot and item.owner==("shared" if not slot else wearer):return true
 remember_pack(["wear",uid,wearer,slot,item.owner,item.slot])
 item.erase("cell")
 item.slot=slot
 if def.has("hands"):item.hands=def.hands
 item.owner="shared" if slot=="" else wearer
 var cap=read_data("tactics").heroes[wearer].get("mana",0)+gear(wearer).mana
 progress[wearer].mana=mini(progress[wearer].mana,cap)
 return true

func snapshot():
 var state={"mode":"play","htmlSource":origin,"visited":visited,"heading":heading,"journey":journey,"trail":trail,"rpg":paths.state,"stones":stones,"progress":progress,"visit":visit,"mapId":area,"player":{"x":tile.x,"y":tile.y},"activeCharacter":who,"flags":flags,"inventory":bag,"seen":seen,"episodeIndex":episode_index,"tags":tags,"resources":resources,"quests":quests,"journal":journal,"pack":{"items":carried,"serial":serial},"history":history,"previous":previous,"transcript":transcript}.duplicate(true)
 if branches:state.branches=branches.duplicate(true)
 if pack_ops:state.packOps=pack_ops.duplicate(true)
 return state

func restore(s):
 if typeof(s)!=TYPE_DICTIONARY or s.get("mode")!="play" or not maps.has(s.get("mapId","")) or not characters.has(s.get("activeCharacter","")):return false
 for key in ["flags","inventory","seen","resources","quests","tags","history","player","pack"]:
  if typeof(s.get(key))!=TYPE_DICTIONARY:return false
 if not s.player.has("x") or not s.player.has("y") or not s.pack.has("items") or not s.pack.has("serial") or not s.has("episodeIndex"):return false
 for value in [s.player.x,s.player.y,s.pack.serial,s.episodeIndex,s.get("visit",0)]:
  if not whole(value):return false
 if s.episodeIndex < -1 or s.episodeIndex>read_data("episodes").episodes.size():return false
 for k in ["journal","transcript"]:
  if not s.get(k,[]) is Array:return false
 for k in ["C","G","D"]:
  if not whole(s.tags.get(k)) or s.tags[k]<0:return false
 for k in ["faith","unity","frost","gold"]:
  if not whole(s.resources.get(k)):return false
 if not s.pack.items is Array:return false
 var uids={}
 var slots={}
 var amounts={}
 for it in s.pack.items:
  if not it is Dictionary or not item_defs.has(it.get("id")) or not it.get("uid") is String or not it.get("slot") is String:return false
  if uids.has(it.uid) or not (it.get("owner") in ["chest","shared"] or progress.has(it.get("owner"))):return false
  uids[it.uid]=true
  if it.slot:
   if it.has("cell"):return false
   if not progress.has(it.owner) or not it.slot in allowed_slots(it.id):return false
   var key=it.owner+"/"+it.slot
   if slots.has(key):return false
   slots[key]=true
  if it.owner!="chest":amounts[it.id]=amounts.get(it.id,0)+1
 for owner in ["shared","chest"]+progress.keys():
  if not Grid.layout(s.pack.items,item_defs,owner):return false
 for it in s.pack.items:
  if it.slot=="right" and item_defs[it.id].get("hands",1)==2 and slots.has(it.owner+"/left"):return false
 for id in s.inventory:
  if not whole(s.inventory[id]) or s.inventory[id]<0:return false
  if id!="gold" and amounts.get(id,0)!=s.inventory[id]:return false
 for id in amounts:
  if s.inventory.get(id)!=amounts[id]:return false
 if s.has("progress"):
  if not s.progress is Dictionary:return false
  for id in progress:
   var g=s.progress.get(id)
   if not g is Dictionary:return false
   if g.has("craft"):
    var c=g.craft
    if not c is Dictionary or c.get("rank") not in ["Новичок","Подмастерье"]:return false
    for field in ["known","analyzed","journal"]:
     if not c.get(field) is Array or c[field].any(func(line):return not line is String):return false
   for key in ["level","xp","hp","mana","spell","school","boost"]:
    if not whole(g.get(key)) or g[key]<0:return false
   if g.level<1:return false
   for key in ["skills","practice","uses"]:
    if not g.get(key) is Dictionary:return false
 var p=Vector2i(s.player.x,s.player.y)
 if p.x<0 or p.y<0 or p.x>=maps[s.mapId].w or p.y>=maps[s.mapId].h:return false
 var bank=preload("res://scripts/paths.gd").new(self)
 if not Stones.valid(s.get("stones",{})) or s.has("rpg") and not bank.restore(s.rpg):return false
 if not s.get("htmlSource","") is String:return false
 if s.has("progress"):
  for id in progress:
   var old=s.progress[id]
   for k in ["stamina","exhaustion","priest","talents"]:
    if not old.has(k) and progress[id].has(k):old[k]=progress[id][k]
   if not whole(old.stamina) or old.stamina<0 or not whole(old.exhaustion) or old.exhaustion<0 or old.exhaustion>3:return false
   if old.has("priest"):
    var f=old.priest
    if not progress[id].has("priest") or not f is Dictionary or f.get("name")!=progress[id].priest.name or f.get("base")!=progress[id].priest.base or not f.get("history") is Array or not f.get("free") is bool:return false
    for k in ["sense","calls","energy","visit","burden","fervor","blessing"]:
     if not whole(f.get(k,0 if k in ["burden","fervor","blessing"] else null)):return false
    if f.calls<0 or f.calls>2 or f.energy<0 or f.energy>f.base+2 or f.sense<0 or f.sense>100:return false
 if not s.get("lastCheck",{}) is Dictionary:return false
 var checked=s.get("lastCheck",{})
 if checked and (checked.get("key") not in ["unity","faith"] or not checked.get("passed") is bool or not checked.get("episode") is String):return false
 last_check=checked
 if not s.get("journey",[]) is Array or not s.get("trail","") is String:return false
 if s.get("journey",[]).size()>10:return false
 if not s.get("visited",{}) is Dictionary or not whole(s.get("heading",-1)):return false
 visited=s.get("visited",{}).duplicate(true)
 heading=int(s.get("heading",-1))
 if heading< -1 or heading>3:return false
 if not s.get("packOps",[]) is Array:return false
 pack_ops=s.get("packOps",[]).duplicate(true)
 if not s.get("branches",{}) is Dictionary:return false
 branches=s.get("branches",{}).duplicate(true)
 for row in branches.values():
  if not row is Array:return false
 journey=s.get("journey",[]).duplicate(true)
 trail=s.get("trail","")
 origin=s.get("htmlSource","")
 paths=bank
 stones=Stones.normalize(s.get("stones",{}))
 progress=s.get("progress",progress)
 visit=int(s.get("visit",0))
 area=s.mapId
 tile=p
 who=s.activeCharacter
 flags=s.flags
 bag=s.inventory
 seen=s.seen
 resources=s.resources
 tags=s.tags
 episode_index=int(s.episodeIndex)
 quests=s.quests.duplicate(true)
 # JSON.parse returns floats even for phase indices. Array.has distinguishes 0 and 0.0.
 for id in quests:
  var r=chapter_data("quests").get(id,{}).get("journalRule")
  if not r or not r.get("episode"):continue
  var rec=quests[id]
  if not rec is Dictionary or not rec.get("steps") is Array or rec.get("result") not in ["","win","fail"]:return false
  var completed=[]
  for step in rec.steps:
   if not whole(step) or step<0 or step>=r.steps.size() or int(step) in completed:return false
   for i in int(step):
    if not r.steps[i].get("optional") and i not in completed:return false
   completed.append(int(step))
  if rec.result=="win":
   for i in r.steps.size():
    if not r.steps[i].get("optional") and i not in completed:return false
  if rec.result=="fail" and not r.get("fail"):return false
  rec.steps=completed
 journal=s.get("journal",[])
 carried=s.pack.items
 serial=int(s.pack.serial)
 history=s.history
 previous=s.get("previous","")
 transcript=s.get("transcript",[])
 return true

func reason(o):
 if o.get("to")=="!ancestor_memory":return "Авторское продолжение отсутствует"
 if flags.get("beerTurnedIn") and o.id in ["unlock_herrick_route","unlock_grudo_route","accept_raid","pay_hillmi"]:return "Припасы уже переданы"
 if o.id.begins_with("fix_"):
  if flags.get({"fix_sediment":"repairSediment","fix_flavour":"repairFlavour","fix_sparkle":"repairSparkle"}.get(o.id,"")):return "Выполнено"
  if flags.get("beerRepaired"):return "Выполнено"
  if o.id in ["fix_all","fix_sediment"] and not flags.get("coldCellarReady"):return "Подготовьте подвал"
  if o.id in ["fix_all","fix_sparkle"] and not flags.get("repairSparkle") and not (bag.get("honey") or bag.get("young_wort")):return "Нужны мёд или сусло"
  if o.id in ["fix_all","fix_flavour"] and not flags.get("repairFlavour") and not (bag.get("fresh_hops") and (bag.get("wormwood") or bag.get("juniper"))):return "Нужны хмель и травы"
 if o.id in ["ordinary_offering","katarina_offering"] and not (bag.get("bread") and bag.get("meat" if o.id=="katarina_offering" else "alcohol_flask")):return "Нужны припасы с кухни"
 if o.id.begins_with("patrol_") and (flags.get("patrolPassed") or not flags.get("kegsSwapped") or bag.get("beer_keg",0)<2):return "Нет груза для перевозки"
 if o.id=="patrol_bribe" and resources.gold<20:return "Не хватает золота"
 if o.id=="pay_hillmi":
  if flags.get("letterPending") or flags.get("letterReceived"):return "Уже оплачено"
  if resources.gold<15:return "Не хватает золота"
 if o.id=="patrol_fake" and bag.get("decoy_keg",0)<2:return "Нужны подставные бочонки"
 var condition=o.get("condition","")
 match condition:
  "heardDeath":return "" if seen.has("92") else "Обсудите подготовку паладинов"
  "heardDelain":return "" if seen.has("94") else "Расспросите о покровителе"
  "heardAncestors":return "" if seen.has("123") else "Бронн ещё не рассказывал об угрозе"
  "afterBeer":return "" if flags.get("beerTurnedIn") else "Сначала помогите хирду"
  "pyro":return "" if flags.get("pyrokarSpoken") else "Вы ещё не говорили с Пирокаром"
  "bronn":return "" if flags.get("bronnBranch") else "Сначала примиритесь с Бронном"
  "ready":return "" if not flags.get("beerTurnedIn") and (flags.get("beerRaidComplete") or flags.get("beerHerrickComplete")) else "Нужны припасы"
  "alone":return "Уже в отряде" if flags.get("katarinaJoined") else ""
  "market_info":return "" if flags.get("marketInfo") else "Изучите торговые ряды"
  "katarina_joined":return "" if flags.get("katarinaJoined") else "Пригласите Катарину"
  "kegs_swapped":return "" if flags.get("kegsSwapped") else "Нужна подмена"
  "ancestor_reputation_high":return "Недостаточно репутации у Предков"
  "":pass
  _:return "Не перенесено условие "+condition

 return ""

var last_check={}
func check_text():
 if not last_check:return ""
 return ("Сплочённость" if last_check.key=="unity" else "Вера")+" ≥ 1 · "+("успех" if last_check.passed else "неудача")

var chapter_rules={}
func chapter_data(key):
 if not chapter_rules.has(key):chapter_rules[key]=read_data(key)
 return chapter_rules[key]

func resolve_option(o):
 last_check={}
 tags[o.tag]+=1
 flags[o.id]=true
 if o.has("flag"):flags[o.flag]=true
 for k in o.get("flags",[]):flags[k]=true
 for rule in o.get("flagsIf",[]):
  if flags.get(rule.hasFlag):
   for k in rule.flags:flags[k]=true
 for k in o.get("effects",{}):
  var key={"cohesion":"unity","warmth":"frost"}.get(k,k)
  var v=resources.get(key,0)+o.effects[k]*(-1 if k=="warmth" else 1)
  resources[key]=clampi(v,0,10) if key in ["faith","unity","frost"] else v
 previous=o.outcome
 for v in o.get("outcomeIf",[]):
  if flags.get(v.hasFlag):
   previous=v.outcome
   break
 var ep=chapter_data("episodes").episodes[episode_index]
 if ep.get("check"):
  for test in chapter_data("checks").checks:
   if test.id!=ep.check:continue
   var attr="faith" if ep.id in ["E4","E9"] else "unity"
   last_check={"episode":ep.id,"key":attr,"passed":resources[attr]>=1}
   var verdict=test.onSuccess if resources[attr]>=1 else test.onFailure
   for k in verdict.flags:flags[k]=true
   for k in verdict.get("effects",{}):
    var key={"cohesion":"unity","warmth":"frost"}.get(k,k)
    var v=resources.get(key,0)+verdict.effects[k]*(-1 if k=="warmth" else 1)
    resources[key]=clampi(v,0,10) if key in ["faith","unity","frost"] else v

 quest_step("dia_npc_name",ep.choice.id,o.id)

static func whole(value):
 return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)) and value==int(value)

func devotion(id):
 var p=progress.get(id,{}).get("priest")
 if not p:return 0
 return paths.rules.devotion.filter(func(n):return n<=p.sense).size()
func max_energy(id):
 return progress[id].priest.base+(2 if devotion(id)>=2 else 0)
func invoke(id,virtue):
 if not progress.get(id,{}).has("priest") or id not in roster():return false
 var g=progress[id]
 var p=g.priest
 if virtue and g.stamina<2 or p.visit==visit and p.calls>=2:return false
 if p.visit!=visit:
  p.visit=visit
  p.calls=0
 p.calls+=1
 var rank=devotion(id)
 var prev=p.sense
 if virtue:
  g.stamina-=2
  p.blessing=rank+1
 else:
  p.burden=rank
  p.fervor=rank+1
 p.sense=clampi(prev+(5 if virtue else -3),0,100)
 p.energy=mini(max_energy(id),p.energy+(0 if virtue else rank+2))
 var why="Добродетель · защита до конца следующего боя, −2 выносливости" if virtue else "Искушение · дополнительная сила, уязвимость до конца следующего боя"
 p.history.push_front({"visit":visit,"location":area,"reason":why,"change":p.sense-prev})
 remember_pack(["invoke",area,id,virtue])
 return true

func quest_step(kind="",ref="",answer=""):
 for d in chapter_data("quests").values():
  var rule=d.get("journalRule")
  if not rule or not rule.get("episode"):continue
  var rec=quests.get(d.id)
  if not rec:
   if rule.episode!="E0" and area!=rule.episode or not Branches.test(rule.start,flags):continue
   rec={"steps":[],"result":""}
   quests[d.id]=rec
  if rec.result:continue
  if rule.get("fail") and Branches.test(rule.fail,flags):
   rec.result="fail"
   continue
  var ready=true
  var spent=false
  for i in rule.steps.size():
   if i in rec.steps:continue
   var t=rule.steps[i]
   var ev=t.get("event")
   var fits=true
   if ev:
    if ev.kind=="Have_an_objects":fits=bag.get(ev.item,0)>0
    else:fits=not spent and kind==ev.kind and ref==ev.get("dialog",ev.get("map",ev.get("target"))) and (not ev.get("option") or answer==ev.option)
   if fits and Branches.test(t.when,flags):
    rec.steps.append(i)
    if ev and ev.kind!="Have_an_objects":spent=true
   elif not t.get("optional"):
    ready=false
    break
  if ready and Branches.test(rule.finish,flags):rec.result="win"
