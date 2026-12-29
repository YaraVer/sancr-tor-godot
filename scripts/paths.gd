extends RefCounted
var rules
var defs
var abilities
var layout
var state={"actions":{},"paths":{},"banks":{}}
func _init(m):
 rules=m.read_data("tactics")
 defs=m.read_data("disciplines")
 abilities=m.read_data("abilities")
 layout=m.read_data("interface")

func allowed(id,key,skill):
 if not defs.has(key) or not abilities.has(skill) or not rules.heroes.has(id):return false
 var d=defs[key]
 var a=abilities[skill]
 var h=rules.heroes[id]
 return skill in d.actions and a.kind==layout.keys[int(d.row)*5] and a.get("hero",id)==id and (not a.has("deity") or a.deity==rules.traditions.get(id,{}).get("name")) and (not d.has("family") or h.skills.has(d.family)) and (not d.has("school") or d.school==h.get("school")) and (d.row!=2 or rules.traditions.has(id))

func candidates(id,row):
 var list=[]
 for key in defs:
  if defs[key].row!=row:continue
  for skill in defs[key].actions:
   if allowed(id,key,skill):
    list.append(key)
    break
 return list

func current(id,row):return state.paths.get(id,{}).get(str(int(row)),"")
func line(id):
 var blank=[]
 blank.resize(15)
 return state.actions.get(id,blank)
func select(id,key):
 if not defs.has(key):return false
 var row=int(defs[key].row)
 if key not in candidates(id,row):return false
 var old=current(id,row)
 if key==old:return true
 var bank=state.banks.get(id,{})
 var slots=line(id)
 if old:bank[old]=slots.slice(row*5,row*5+5)
 for i in range(5):slots[row*5+i]=bank.get(key,[null,null,null,null,null])[i]
 if not state.paths.has(id):state.paths[id]={}
 state.paths[id][str(row)]=key
 state.banks[id]=bank
 state.actions[id]=slots
 return true
func assign(id,index,skill):
 if index<0 or index>=15:return false
 var key=current(id,int(index/5))
 if not key or skill!=null and not allowed(id,key,skill):return false
 var a=line(id)
 if skill!=null and a.has(skill):a[a.find(skill)]=null
 a[index]=skill
 state.actions[id]=a
 return true
func restore(s):
 if not s is Dictionary:return false
 if s.has("tab") and s.tab not in layout.tabs:return false
 if s.has("docked") and not s.docked is bool:return false
 if not s.get("positions",{}) is Dictionary:return false
 for name in s.get("positions",{}):
  var value=s.positions[name]
  if name not in ["bag","profile","pair"] or not value is Array or value.size()!=2:return false
  for x in value:
   if not (x is int or x is float) or not is_finite(x) or x<0 or x>1:return false
 if not s.get("rows",{}) is Dictionary:return false
 # Godot parses JSON numbers as float. Array membership uses exact types.
 # Normalize only validated indices, preserving the caller's snapshot.
 s=s.duplicate(true)
 for id in s.get("rows",{}):
  if not rules.heroes.has(id):return false
  var values=s.rows[id]
  if not values is Array or values.size()!=3:return false
  for i in range(3):
   var v=values[i]
   if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v<0 or v>2 or v!=int(v):return false
   values[i]=int(v)
  if 0 not in values or 1 not in values or 2 not in values:return false
 for field in ["paths","actions","banks"]:
  if not s.get(field) is Dictionary:return false
  for id in s[field]:
   if not rules.heroes.has(id):return false
   if field=="actions":
    if not s.actions[id] is Array or s.actions[id].size()!=15:return false
   elif not s[field][id] is Dictionary:return false
 for id in s.paths:
  for row in s.paths[id]:
   if row not in ["0","1","2"] or not s.paths[id][row] in candidates(id,int(row)):return false
 for id in s.actions:
  var a=s.actions[id]
  for i in range(15):
   var key=s.paths.get(id,{}).get(str(int(i/5)),"")
   if a[i]!=null and (a.find(a[i])!=i or not allowed(id,key,a[i])):return false
 for id in s.banks:
  for k in s.banks[id]:
   var a=s.banks[id][k]
   if not defs.has(k) or not k in candidates(id,defs[k].row) or not a is Array or a.size()!=5:return false
   for i in range(5):
    if a[i]!=null and (a.find(a[i])!=i or not allowed(id,k,a[i])):return false
 state=s
 return true
