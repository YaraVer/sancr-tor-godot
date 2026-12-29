extends RefCounted

static func stackable(item,defs):
 return not item.slot and not item.has("enchant") and defs[item.id].get("stackable",false)
static func layout(items,defs,owner):
 var cells={}
 var stacks={}
 var index={}
 for explicit in [true,false]:
  var gap=0
  for it in items:
   if it.owner!=owner or it.slot or it.has("cell")!=explicit:continue
   var stack=stackable(it,defs)
   var pos
   if explicit:
    if typeof(it.cell) not in [TYPE_FLOAT,TYPE_INT] or int(it.cell)!=it.cell or it.cell<0 or it.cell>4095:return {}
    pos=int(it.cell)
   else:
    while cells.has(gap):gap+=1
    pos=stacks.get(it.id,gap) if stack else gap
   if not cells.has(pos):cells[pos]=[]
   elif not stack or cells[pos][0].id!=it.id or not stackable(cells[pos][0],defs):return {}
   cells[pos].append(it)
   index[it.uid]=pos
   if stack and not stacks.has(it.id):stacks[it.id]=pos
 return {"cells":cells,"index":index}
static func move(m,owner,uid,to,one=false,origin=-1):
 if to<0 or to>4095 or int(to)!=to or owner=="chest" and not m.chest_open():return false
 var bag=layout(m.carried,m.item_defs,owner)
 if not bag or not bag.index.has(uid):return false
 var n=bag.index[uid]
 if origin!=-1 and n!=origin:return false
 if n==to:return true
 var group=bag.cells[n]
 var other=bag.cells.get(int(to),[])
 var swap=other.size()>0 and not (other[0].id==group[0].id and stackable(group[0],m.item_defs) and stackable(other[0],m.item_defs))
 if swap and one and group.size()>1:return false
 m.remember_pack(["move",uid,owner,n,int(to),one])
 for cell in bag.cells:
  for item in bag.cells[cell]:item.cell=cell
 if swap:
  for item in other:item.cell=n
 for item in group:
  if not one or item.uid==uid:item.cell=int(to)
 return true
static func arrange(m,owner,uid,split):
 var bag=layout(m.carried,m.item_defs,owner)
 if not bag or not bag.index.has(uid):return false
 var n=bag.index[uid]
 var group=bag.cells[n]
 if not stackable(group[0],m.item_defs):return false
 if split:
  if group.size()<2:return false
  var free=0
  while bag.cells.has(free):free+=1
  return move(m,owner,uid,free,true,n)
 for i in bag.cells:
  if i!=n and bag.cells[i][0].id==group[0].id and stackable(bag.cells[i][0],m.item_defs):
   return move(m,owner,uid,i,false,n)
 return false
