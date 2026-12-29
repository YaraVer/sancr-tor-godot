extends RefCounted
# Preserve the order of HTML Iso.steps on equal distances.
const Model=preload("res://scripts/model.gd")
static func cell(q):return Vector2i(q.x,q.y)
static func entry(v,dir):return {"x":v.x,"y":v.y,"dir":dir}

static func place(m,id,used,dir):
 var solid=m.maps[m.area].objects.filter(func(o):return m.visible(o) and o.get("solid",true))
 for obj in m.maps[m.area].objects:
  if obj.get("asset")!="@"+id:continue
  var p=cell(obj)
  if (p-m.tile).length_squared()==1 and p not in used and not m.blocked(p):return entry(p,obj.get("dir",dir))
 var best={}
 var score=-100
 for origin in used:
  for v in Model.steps:
   var p=origin+v
   if p in used or m.blocked(p):continue
   var room=9999
   for q in used:room=mini(room,abs(p.x-p.y-q.x+q.y))
   for obj in solid:
    var offset=obj.x+obj.y-p.x-p.y
    if obj.x-obj.y==p.x-p.y and offset>0 and offset<5:
     room-=2
     break
   if room>score:
    best=entry(p,dir)
    score=room
 return best

static func step(m,old,next):
 var members=old.duplicate(true)
 var used=[m.tile]
 for q in members.values():used.append(cell(q))
 if next in used:
  # Reverse just the adjoining chain. The other actors stay on their cells.
  var queue=[[m.tile,[]]]
  var seen={}
  while queue:
   var head=queue.pop_front()
   if head[0]==next:
    var dest=m.tile
    for id in head[1]:
     var p=cell(old[id])
     members[id]=entry(dest,Model.steps.find(dest-p))
     dest=p
    return members
   for id in old:
    var p=cell(old[id])
    if not seen.has(id) and (p-head[0]).length_squared()==1:
     seen[id]=true
     queue.append([p,head[1]+[id]])
  return null
 var front=next
 var i=0
 for id in members:
  var p=cell(old[id])
  var blocks=[next]
  for k in members:
   if id!=k:blocks.append(cell(members[k]))
  if (p-front).length_squared()>1:
   var path=m.route(entry(front,0),true,blocks,p)
   if path==null:path=m.route(entry(used[i],0),false,blocks,p)
   if path:members[id]=entry(path[0],Model.steps.find(path[0]-p))
  front=cell(members[id])
  i+=1
 return members
