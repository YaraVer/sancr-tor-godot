extends RefCounted
# Per-character craft state and resources follow Stage 3.4 enchant.js and magic.js.
static func work(m,id,uid,action):
 var p=m.progress.get(id,{})
 var available={}
 var item
 for v in m.carried:
  if v.owner not in [id,"shared"]:continue
  if not available.has(v.id):available[v.id]=v
  if v.uid==uid:item=v
 if not p or not item or not item.id in ["plan34","mail34"]:return "Недоступный предмет."
 var c=p.get("craft",{"rank":"Новичок","known":[],"analyzed":[],"journal":[]})
 if action=="inspect":
  p.craft=c
  if uid not in c.analyzed:
   c.analyzed.append(uid)
   if item.id=="plan34":
    if not "reinforce" in c.known:c.known.append("reinforce")
    c.journal.append("Изучена схема защитного потока.")
   else:c.journal.append("Основа · простая броня. "+("Магический след." if item.get("enchant") else "Ячейка свободна."))
  return c.journal.back()
 if item.id!="mail34" or item.get("enchant"):return "Нет свободного места для зачарования."
 if not "reinforce" in c.known:return "Сначала изучите чертёж укрепления."
 if uid not in c.analyzed:return "Осмотрите походную броню."
 if not available.has("tool34"):return "Нужен чеканный молоток."
 if not available.has("shard34"):return "Нужен зелёный кристалл."
 if m.area not in ["charles_room","hall_1f"]:return "Для работы нужен стол в комнате Шарля или в таверне."
 if action=="prepare":
  if p.stamina<1:return "Не хватает выносливости."
  if c.get("prepared")!=uid:
   p.stamina-=1
   c.prepared=uid
   c.journal.append("Основа подготовлена. Записана схема потока.")
 elif c.get("prepared")!=uid:return "Требуется подготовка."
 elif action=="apprentice" and c.rank=="Новичок":
  c.rank="Подмастерье"
  c.journal.append("Проектная ступень · Подмастерье.")
 elif action=="commit" and c.rank=="Подмастерье" and p.stamina>=2:
  p.stamina-=2
  m.bag.shard34-=1
  m.carried.erase(available.shard34)
  item.enchant={"armor":1,"source":id,"recipe":"reinforce"}
  c.prepared=null
  c.journal.append("Укрепление · броня +1. Расход 1 кристалл и 2 выносливости.")
 else:return "Проверьте подготовку, ступень и выносливость."
 return c.journal.back()

static func practice_magic(m,id,talent):
 var p=m.progress.get(id,{})
 var rules=m.paths.rules
 if not rules.heroes.get(id,{}).has("school") or not p:return false
 var tier=0
 for threshold in rules.schoolThresholds:
  if p.school>=threshold:tier+=1
 if talent:
  if p.boost>=2 or p.school-rules.schoolThresholds[maxi(0,tier-1)]<200:return false
  p.school-=200
  p.boost+=1
  p.talents=p.get("talents",0)+1
  m.remember_pack(["magic",m.area,id,true])
  return true
 var source=bool(m.maps[m.area].get("power",false))
 for item in m.carried:
  if item.owner==id and item.slot and m.item_defs[item.id].get("source")==id:source=true
 if tier==5 and not source:return false
 var limit=rules.heroes[id].mana+m.gear(id).mana
 p.mana=mini(limit,p.mana+floori(limit*(.25 if tier==5 else 1.0 if source else .5)))
 if p.exhaustion==1:p.exhaustion=0
 m.remember_pack(["magic",m.area,id,false])
 return true
