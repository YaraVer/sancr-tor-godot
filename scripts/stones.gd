extends RefCounted
static func start():
 var cells=[]
 for i in range(64):cells.append((-1 if i<24 else 1 if i>=40 else 0) if (i%8+(i>>3))%2 else 0)
 return {"cells":cells,"side":1,"captured":[],"chain":null,"history":[],"quiet":0,"result":""}
static func valid(g):
 if not g is Dictionary:return false
 if g.is_empty():return true
 if not g.get("cells") is Array or g.cells.size()!=64 or g.get("side")!=1 or not g.get("captured") is Array or not g.get("history") is Array or not g.get("result") is String or not g.has("chain"):return false
 if not (g.get("quiet") is int or g.get("quiet") is float) or g.quiet<0:return false
 for v in g.cells:
  if not (v is int or v is float) or int(v)!=v or abs(v)>2:return false
 for i in g.captured:
  if not index_ok(i):return false
 return (g.chain==null and g.captured.is_empty()) or index_ok(g.chain) and g.cells[int(g.chain)]>0
static func index_ok(i):
 return (i is int or i is float) and int(i)==i and i>=0 and i<64
static func normalize(g):
 if not g.is_empty():
  g.cells=g.cells.map(func(n):return int(n))
  g.captured=g.captured.map(func(n):return int(n))
  if g.chain!=null:g.chain=int(g.chain)
  g.side=int(g.side)
 return g
static func options(g):
 var moves=[]
 var jumps=[]
 for i in range(64):
  var v=g.cells[i]
  if sign(v)!=g.side or g.chain!=null and g.chain!=i:continue
  for d in [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
   var victim=null
   for n in range(1,8):
    var p=Vector2i(i%8,i>>3)+d*n
    var to=p.y*8+p.x
    if p.x<0 or p.y<0 or p.x>7 or p.y>7 or to in g.captured:break
    if g.cells[to]:
     if victim!=null or sign(g.cells[to])==g.side:break
     victim=to
     continue
    if victim!=null:jumps.append([i,to,victim])
    elif g.chain==null and (abs(v)==2 or d.y==-g.side):moves.append([i,to,null])
    if abs(v)!=2:break
 return jumps+moves
static func apply(g,m):
 var v=g.cells[m[0]]
 g.cells[m[1]]=2*g.side if (m[1]<8 if g.side==1 else m[1]>=56) else v
 g.cells[m[0]]=0
 if m[2]!=null:
  g.captured.append(m[2])
  g.chain=m[1]
  if options(g):return
 g.quiet=0 if g.captured or abs(v)==1 else g.quiet+1
 for i in g.captured:g.cells[int(i)]=0
 g.chain=null
 g.captured=[]
 g.side*=-1
 var key=",".join(g.cells.map(func(n):return str(int(n))))+"/"+str(int(g.side))
 g.history.append(key)
 if options(g).is_empty():g.result="Катарина выиграла" if g.side==1 else "Вы выиграли"
 elif g.quiet>=30 or g.history.count(key)>=3:g.result="Ничья"
static func score(g,depth,lo=-INF,hi=INF):
 if g.result:return 0 if g.result=="Ничья" else g.side*(1000+depth)
 if depth==0:
  var val=0.0
  for i in range(64):
   var v=g.cells[i]
   val-=sign(v)*(32 if abs(v)==2 else 10+((i>>3) if v<0 else 7-(i>>3))*0.45)
  return val
 var best=-INF if g.side<0 else INF
 for move in options(g):
  var h=g.duplicate(true)
  apply(h,move)
  var z=score(h,depth-1,lo,hi)
  if g.side<0:
   best=max(z,best)
   lo=max(lo,best)
  else:
   best=min(z,best)
   hi=min(hi,best)
  if lo>=hi:break
 return best
static func respond(g):
 while g.side==-1 and not g.result:
  var best=-INF
  var choice
  for m in options(g):
   var h=g.duplicate(true)
   apply(h,m)
   var v=score(h,2)
   if v>best:
    best=v
    choice=m
  apply(g,choice)
