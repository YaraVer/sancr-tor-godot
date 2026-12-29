extends RefCounted
const Model=preload("res://scripts/model.gd")
var model
var rules:Dictionary
var abilities:Dictionary
var battle={}
var target={}
var ability="attack"
var goal:Dictionary
# Number of notes emitted during a replay, including lines evicted by HTML.
var note_count=0

func _init(m):
 model=m
 rules=m.read_data("tactics")
 abilities=m.read_data("abilities")

func start(id,training=false):
 note_count=0
 var checkpoint=model.snapshot()
 var data=model.read_data("battles").maps.filter(func(d):return d.id==id)[0]
 goal=rules.objectives[id]
 model.enter(id)
 battle={"retry":checkpoint,"id":id,"engine":34,"units":[],"turn":1,"seq":0,"commands":[],"claims":{},"seed":124+model.visit,"log":[],"secured":false,"won":false,"lost":false,"training":training,"selected":data.playerUnits[0].id}
 ability="attack"
 for enemy in [false,true]:
  var entries=data.enemyUnits if enemy else data.playerUnits
  for i in range(entries.size()):
   var v=entries[i].duplicate(true)
   if v.id=="katarina" and not training and not model.flags.get("katarinaJoined"):continue
   var h=rules.heroes.get(v.id,{})
   var p=model.maps[id]["foes" if enemy else "allies"][i]
   v.merge({"x":int(p[0]),"y":int(p[1]),"dir":2 if enemy else 0,"enemy":enemy,"guarding":false,"reaction":true,"ap":rules.ap,"steps":rules.steps,"state":"ready","status":{},"mana":h.get("mana",0)})
   v.maxHp=h.get("hp",v.maxHp)
   var growth=model.progress.get(v.id,{})
   v.hp=max(1,growth.get("hp",v.maxHp))
   v.mana=growth.get("mana",v.mana)
   v.stamina=growth.get("stamina",h.get("stamina",0))
   v.exhaustion=growth.get("exhaustion",0)
   v.pending=0
   v.modifiers={}
   v.gear=model.gear(v.id)
   v.attack=h.get("power",v.attack)
   v.defense=h.get("armor",v.defense)
   v.energy=growth.get("priest",{}).get("energy",0)
   v.cool={}
   v.sources={}
   if growth.has("priest"):growth.priest.free=model.devotion(v.id)>=3
   if not enemy:
    growth.hp=v.hp
    if v.exhaustion==3:v.ap-=1
    if v.exhaustion==1:v.steps-=1
   battle.units.append(v)

func note(text):
 note_count+=1
 battle.log.push_front(text)
 if battle.log.size()>48:battle.log.pop_back()

func claim(key):
 if not battle.has("claims"):battle.claims={}
 if battle.claims.has(key):return false
 battle.claims[key]=true
 return true

func conduct(a,help):
 var p=model.progress.get(a.id,{}).get("priest")
 if not p or p.name!="Мелиокс" or not claim("ethic/"+a.id+"/"+battle.id+("/help" if help else "/training")):return
 var old=p.sense
 p.sense=min(100,old+(5 if help else 3))
 p.history.push_front({"visit":model.visit,"location":battle.id,"reason":"Товарищество · защита союзника" if help else "Воинская подготовка","change":p.sense-old})

func status_on(u,key,value,source):
 if not u.hp or key in u.get("immune",[]):return
 var resist=clampi(int(u.gear.resist.get(key,0)+u.get("resist",{}).get(key,0)),0,80)
 u.status[key]=max(2,u.status.get(key,0))
 u.modifiers[key]=max(u.modifiers.get(key,0),ceili(value*(100-resist)/100.0))
 if not u.has("sources"):u.sources={}
 u.sources[key]=source

func dispel(u,key):
 u.status.erase(key)
 u.modifiers.erase(key)
 if u.has("sources"):u.sources.erase(key)

func side(enemy):
 return battle.units.filter(func(u):return u.enemy==enemy and u.hp>0)
func selected():
 for a in side(false):
  if a.id==battle.selected:return a
 return {}
func at(p):
 for u in battle.units:
  if u.hp and point(u)==p:return u
 return {}
func point(u):
 return Vector2i(u.x,u.y)
func distance(a,b):
 return abs(a.x-b.x)+abs(a.y-b.y)
func near(a,p):
 return p!=null and distance(a,Vector2i(p[0],p[1]))<=1
func route(a,p,adjacent=false) -> Variant:
 var origin=point(a)
 var todo=[[origin,[]]]
 var seen={origin:true}
 while todo.size():
  var pair=todo.pop_front()
  var xy=pair[0]
  if distance(xy,p)==(1 if adjacent else 0):return pair[1]
  for d in Model.steps:
   var v=xy+d
   if not seen.has(v) and not model.blocked(v) and at(v).is_empty():
    seen[v]=true
    todo.append([v,pair[1]+[v]])
 return null

func obstacle(p,a,b):
 if p==point(a) or p==point(b):return false
 return model.blocked(p) or not at(p).is_empty()

func free_line(a,b):
 var p=point(a)
 var diff=point(b)-p
 var step=diff.sign()
 while p!=point(b):
  var u=(2*abs(p.x-a.x)+1)*abs(diff.y)
  var v=(2*abs(p.y-a.y)+1)*abs(diff.x)
  if u==v and obstacle(p+Vector2i(step.x,0),a,b) and obstacle(p+Vector2i(0,step.y),a,b):return false
  if u<=v:p.x+=step.x
  if v<=u:p.y+=step.y
  if obstacle(p,a,b):return false
 return true

func divine_available(a,kind):
 var skill=abilities.get(kind,{})
 var tradition=rules.traditions.get(a.id,{})
 return skill.get("kind")=="divine" and not tradition.is_empty() and skill.get("hero",a.id)==a.id and skill.get("deity",tradition.name)==tradition.name

func divine(a,kind,t):
 if not divine_available(a,kind) or not t or t.hp<=0 or not battle.units.has(t):return false
 var skill=abilities[kind]
 var faith=model.progress[a.id].priest
 if a.cool.get(kind,0)>0 or not faith.free and a.energy<skill.energy or distance(a,t)>skill.range or not free_line(a,t):return false
 if t.enemy and not (kind=="cleanse" and t.id.begins_with("pale")):return false
 if kind=="cleanse" and not t.enemy and not t.status.has("curse"):return false
 if kind=="mend" and t.hp==t.maxHp and not t.status.has("burn"):return false
 var power=skill.power+a.gear.divine+faith.get("fervor",0)+(2 if model.devotion(a.id)==5 else 0)
 if faith.free:faith.free=false
 else:a.energy-=skill.energy
 faith.energy=a.energy
 a.cool[kind]=skill.cd
 var result=""
 if t.enemy:
  var n=min(t.hp,reduction(t,power,"light"))
  wound(t,n)
  result=" −"+str(int(n)) if n else " · поглощено"
 else:
  if kind=="mend":
   result=" +"+str(int(min(t.maxHp-t.hp,power)))
   t.hp=min(t.maxHp,t.hp+power)
   model.progress[t.id].hp=t.hp
   dispel(t,"burn")
  if kind in ["cleanse","ancestors"]:dispel(t,"curse")
  if kind in ["shelter","ancestors"]:
   status_on(t,"ward",power,a.id)
  if kind=="valor":
   status_on(t,"valor",power,a.id)
   dispel(t,"fear")
  if t.id!=a.id:conduct(a,true)
 note(a.name+" · "+skill.name+" → "+t.name+result)
 return true

func cover_at(p):
 for o in model.maps[model.area].objects:
  if o.get("solid",false) and distance(o,p)==1:return true
 return false

func flank(a,b):
 if distance(a,b)!=1:return false
 for u in side(a.enemy):
  if u.id!=a.id and point(u)+point(a)==2*point(b):return true
 return false

func reduction(b,n,kind,pierce=0,ranged=false):
 if b.get("immune",[]).has(kind):return 0
 var armor=0
 if kind in ["cut","pierce","blunt"]:
  var p=model.progress.get(b.id,{}).get("priest",{})
  armor=max(0,b.defense+b.gear.armor+p.get("blessing",0)-p.get("burden",0))+(2 if b.guarding else 0)+(2 if ranged and cover_at(b) else 0)
 if not b.enemy and not battle.is_empty() and side(false).any(func(a):return model.devotion(a.id)>=4 and distance(a,b)<=2):armor+=1
 if b.status.has("ward"):armor+=b.modifiers.get("ward",3)
 var resist=rules.heroes.get(b.id,{}).get("resist",{}).get(kind,0)+b.gear.resist.get(kind,0)+b.get("resist",{}).get(kind,0)-b.get("vulnerable",{}).get(kind,0)
 return floori(max(0,n-max(0,armor-pierce))*(100-min(resist,80))/100.0)

func arcana(a):
 var g=model.progress[a.id]
 var school=rules.schoolThresholds.filter(func(v):return v<=g.school).size()
 var rank=rules.spellThresholds.filter(func(v):return v<=g.spell).size()
 var chance=abilities.fire.chanceV if rank==5 else (70 if rank==4 else 90)
 chance+=2*(school-1)+a.gear.chance-10*g.boost-(10 if a.exhaustion>=2 else 0)
 var power=ceili((abilities.fire.base+rank-1+g.boost*2)*(10+min(school,abilities.fire.cap))/10.0)
 return {"chance":clamp(chance,5,95),"power":power,"school":school}

func damage(a,b,kind):
 if kind=="fire":return reduction(b,arcana(a).power,"fire")
 var h=rules.heroes.get(a.id,{})
 var w=a.gear.weapon
 var skill=model.progress.get(a.id,{}).get("skills",{}).get(w.get("family",""),0)
 var base=ceili(w.get("damage",a.attack)*(200+(clamp(skill,0,100) if skill>=rules.ranks[1] else 0))/200.0)
 base+=h.get("strength",0)+a.gear.strength+(3 if kind=="heavy" else 0)
 if a.status.has("valor"):base+=a.modifiers.get("valor",2)
 var penalty=(20 if a.exhaustion==3 else (10 if a.exhaustion==2 else 0))+(10 if a.status.has("curse") else 0)
 var pierce=a.gear.pierce+(2 if kind=="heavy" else 0)+int(flank(a,b))
 return reduction(b,floori(base*(100-penalty)/100.0),w.get("damageType",a.get("damageType","cut")),pierce,distance(a,b)>1)

func wound(u,n):
 u.hp=max(0,u.hp-n)
 if not u.enemy:model.progress[u.id].hp=u.hp
 if u.hp==0:
  u.state="shutdown"
  u.guarding=false
  u.reaction=false
  u.ap=0

func hit(a,b,kind):
 a.dir=0 if b.x>a.x else (1 if b.y>a.y else (2 if b.x<a.x else 3))
 var n=min(b.hp,damage(a,b,kind))
 wound(b,n)
 if n and kind!="fire":model.practice(a.id,a.gear.weapon.get("family",""))
 if n and kind!="fire" and not a.enemy and a.gear.weapon:conduct(a,false)
 if b.guarding and kind!="fire":
  for o in model.carried:
   if o.owner==b.id and o.slot and model.item_defs.get(o.id,{}).get("family")=="shield":model.practice(b.id,"shield")
 if b.hp and n:
  if kind=="fire" and not b.get("immune",[]).has("burn"):status_on(b,"burn",2,a.id)
  if kind=="heavy" and a.id.begins_with("pale") and not b.get("immune",[]).has("curse"):status_on(b,"curse",1,a.id)
 var prefix={"reaction":"Ответ · ","heavy":"Сильный удар · ","fire":"Огонь · "}.get(kind,"")
 note(prefix+a.name+" → "+b.name+(" −"+str(int(n)) if n else " · поглощено")+(" · без сознания" if not b.hp else ""))
 return n

func drink(a,uid):
 if not a or a.id!="pyrokar" or battle.selected!=a.id or a.ap<1 or a.hp<=0 or finish():return false
 for it in model.carried:
  if it.uid!=uid or not it.owner in ["shared",a.id]:continue
  var item=model.item_defs[it.id]
  var cap=rules.heroes[a.id].mana+a.gear.mana
  if not item.has("potion") or a.mana>=cap or (item.potion=="small" and arcana(a).school>=3):return false
  if item.potion=="large":a.mana=min(cap,a.mana+item.restore)
  else:a.pending+=floori(item.restore*(0.75 if item.potion=="medium" else 1.0))
  model.progress[a.id].mana=a.mana
  note(a.name+" · "+item.name+(" · со следующего хода" if a.pending else ""))
  if battle.has("commands"):battle.commands.append([a.id,"drink",uid])
  model.bag[it.id]-=1
  model.carried.erase(it)
  ability="attack"
  a.ap-=1
  battle.seq+=1
  if not a.ap:
   battle.selected=""
   for other in side(false):
    if other.ap:
     battle.selected=other.id
     break
  return true
 return false

func settle():
 if not battle.won or battle.training:return
 for a in battle.units:
  if a.enemy:continue
  var g=model.progress[a.id]
  g.stamina=rules.heroes[a.id].stamina
  g.exhaustion=0
  if g.has("priest"):
   g.priest.free=false
   for k in ["burden","fervor","blessing"]:g.priest[k]=0
   g.priest.energy=model.max_energy(a.id)
  g.hp=max(1,a.hp)
  g.mana=min(rules.heroes[a.id].get("mana",0)+a.gear.mana,a.mana+a.pending)
  if not model.history.has(battle.id):
   g.xp+=50
   while g.xp>=100*g.level:
    g.xp-=100*g.level
    g.level+=1

func finish():
 if side(false).is_empty():battle.lost=true
 elif goal.type=="secure":battle.won=battle.secured and (side(true).is_empty() or battle.turn>=goal.round)
 elif goal.type=="cargo":battle.won=side(true).is_empty() and (battle.training or (model.flags.get("kegsSwapped",false) and model.bag.get("beer_keg",0)>=2))
 else:battle.won=side(true).is_empty()
 if battle.won or battle.lost:battle.selected=""
 return battle.won or battle.lost

# The toolbar and both save readers use the same checks before aiming.
func can_prepare(key):
 if not battle or battle.won or battle.lost:return false
 var a=selected()
 if not a or key not in ["dash","fire","heavy","shelter","valor","cleanse","mend","ancestors"] or key not in model.paths.line(a.id):return false
 var skill=abilities[key]
 if a.ap<skill.ap or a.cool.get(key,0)>0 or (key in ["heavy","fire"] and a.status.has("fear")):return false
 if key=="dash":return a.steps>0
 if key=="heavy":return a.gear.weapon.get("range",1)<=1
 if key=="fire":return a.id=="pyrokar" and (a.mana>=skill.mana or (skill.emergency and a.exhaustion<3 and a.stamina>=2*(skill.mana-a.mana)))
 return divine_available(a,key) and (model.progress[a.id].priest.free or a.energy>=skill.energy)

func act(a,kind,t=null):
 if a.is_empty() or a.hp<=0 or not battle.units.has(a) or finish():return false
 if a.enemy and kind in ["secure","dash"]:return false
 if kind in ["fire","heavy","attack"] and a.status.has("fear"):return false
 if a.cool.get(kind,0)>0:return false
 var cost=abilities.get(kind,{}).get("ap",1)
 if cost>a.ap:return false
 match kind:
  "shelter","valor","cleanse","mend","ancestors":
   if not divine(a,kind,t):return false
  "guard":
   if a.guarding:return false
   a.guarding=true
   note(a.name+" · прикрытие")
  "secure":
   if a.enemy or battle.secured or not near(a,goal.get("reach")):return false
   battle.secured=true
   note("Реагенты обезврежены.")
  "move","dash":
   var path:Variant=route(a,t)
   if not path or path.size()>a.steps*(2 if kind=="dash" else 1):return false
   a.steps=max(0,a.steps-path.size())
   for dest in path:
    for foe in side(not a.enemy):
     if foe.reaction and distance(foe,a)==1 and distance(foe,dest)>1:
      foe.reaction=false
      hit(foe,a,"reaction")
      if not a.hp:break
    if not a.hp:break
    a.dir=Model.steps.find(dest-point(a))
    a.x=dest.x
    a.y=dest.y
   if a.hp:note(a.name+" · перемещение")
  "attack","heavy","fire":
   if not t or not battle.units.has(t) or t.hp<=0 or t.enemy==a.enemy:return false
   var dist=distance(a,t)
   if kind=="fire":
    if a.id!="pyrokar" or dist>abilities.fire.range or not free_line(a,t):return false
    var paid=min(a.mana,abilities.fire.mana)
    var extra=2*(abilities.fire.mana-paid)
    if extra and (not abilities.fire.emergency or a.exhaustion>=3 or a.stamina<extra):return false
    var chance=arcana(a).chance
    a.mana-=paid
    if extra:
     a.exhaustion+=1
     a.stamina-=extra
    battle.seed=(1664525*int(battle.seed)+1013904223)&0xffffffff
    if battle.seed/4294967296.0*100<chance:
     var dealt=hit(a,t,kind)
     var progress=model.progress[a.id]
     if claim(battle.id+"/fire/"+str(int(battle.seq)+1)):
      progress.school+=25
      progress.spell+=20+(15 if not t.hp and dealt>=t.maxHp/4.0 else 0)
    else:
     a.mana+=floori(paid/2.0)
     note("Огонь не сформирован · возвращено маны "+str(floori(paid/2.0)))
    for k in ["mana","exhaustion","stamina"]:model.progress[a.id][k]=a[k]
   else:
    var reach=a.gear.weapon.get("range",1)
    if (kind=="heavy" and reach>1) or dist>reach or not free_line(a,t):return false
    hit(a,t,kind)
  _:return false
 if not a.enemy and abilities.has(kind) and kind!="fire":
  var uses=model.progress[a.id].uses
  uses[kind]=uses.get(kind,0)+1
 if not a.enemy and battle.has("commands"):
  var arg=[t.x,t.y] if t is Vector2i else (t.id if t is Dictionary else null)
  battle.commands.append([a.id,kind,arg])
 a.ap=max(0,a.ap-cost)
 battle.seq+=1
 ability="attack"
 if not finish() and not a.enemy and not a.ap:
  battle.selected=""
  for u in side(false):
   if u.ap:
    battle.selected=u.id
    break
 return true

func decide(a):
 var plans=[]
 var friends=side(a.enemy)
 var foes=side(not a.enemy)
 for t in foes:
  var path:Variant=route(a,point(t),true)
  var priority=t.attack+(3 if t.mana>=4 else 0)+(4 if near(t,goal.get("reach")) else 0)+(2 if t.status.has("curse") else 0)+10*(1-t.hp/float(t.maxHp))
  if distance(a,t)==1 and not a.status.has("fear"):
   for mode in ["attack","heavy"]:
    if mode=="heavy" and (a.ap<2 or not a.enemy and "heavy" not in model.paths.line(a.id)):continue
    var n=damage(a,t,mode)
    var score=100+priority+n+(n if mode=="attack" and a.ap>=2 and n*2>damage(a,t,"heavy") else 0)+(60 if n>=t.hp else 0)+(3 if flank(a,t) else 0)+(3 if mode=="heavy" and a.id.begins_with("pale") else 0)
    plans.append([score,t.id,mode,t])
  if path and a.steps and a.ap:
   var length=mini(int(a.steps),path.size())
   var dest=path[length-1]
   var retaliation=0
   for x in foes:
    if x.reaction and distance(a,x)==1:
     for i in range(length):
      if distance(path[i],x)>1:
       retaliation+=damage(x,a,"reaction")
       break
   if retaliation>=a.hp and not a.guarding:continue
   var support=false
   var flank_plan=false
   for x in friends:
    if x.id==a.id:continue
    if distance(x,dest)<=2:support=true
    if point(x)+dest==2*point(t) and distance(t,dest)==1:flank_plan=true
   var score=50+priority-path.size()*6+(3 if cover_at(dest) else 0)+(2 if support else 0)+(9 if flank_plan else 0)-retaliation*3
   plans.append([score,"","move",dest])
 if not a.guarding:plans.append([55 if a.hp<=a.maxHp/4.0 else 1,"","guard",null])
 if plans.is_empty():return false
 var best=plans[0]
 for plan in plans:
  if plan[0]>best[0] or (plan[0]==best[0] and plan[1]<best[1]):best=plan
 return act(a,best[2],best[3])

func end_turn():
 ability="attack"
 if finish():return
 if battle.has("commands"):battle.commands.append(["end"])
 for a in side(true):
  for i in range(int(rules.ap)):
   if not a.ap or not a.hp or not decide(a) or finish():break
  if finish():return
 battle.turn+=1
 for a in battle.units:
  if a.hp<=0:continue
  var danger=not a.enemy and not battle.secured and near(a,goal.get("hazard"))
  for tick in [["Горение",a.modifiers.get("burn",2) if a.status.has("burn") else 0,"fire"],["Носимый урон",a.gear.drain,"curse"],["Зона риска",2 if danger else 0,goal.get("damage","")]]:
   if a.hp and tick[1]:
    var n=min(a.hp,reduction(a,tick[1],tick[2]))
    wound(a,n)
    note(a.name+" · "+tick[0]+" −"+str(int(n)))
  if not a.hp:continue
  a.mana=min(rules.heroes.get(a.id,{}).get("mana",0)+a.gear.mana,a.mana+a.pending+a.gear.regen)
  a.pending=0
  if not a.enemy:model.progress[a.id].mana=a.mana
  for k in a.cool.keys():
   a.cool[k]-=1
   if a.cool[k]<=0:a.cool.erase(k)
  a.ap=max(0,rules.ap-a.modifiers.get("stun",int(a.status.has("stun")))-int(a.exhaustion==3))
  a.steps=max(0,rules.steps-a.modifiers.get("slow",int(a.status.has("slow")))-int(a.exhaustion==1))
  for k in a.status.keys():
   a.status[k]-=1
   if a.status[k]<=0:
    dispel(a,k)
  a.guarding=false
  a.reaction=true
 if not finish():
  battle.selected=""
  for u in side(false):
   if u.ap:
    battle.selected=u.id
    break
