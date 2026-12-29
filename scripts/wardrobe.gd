extends RefCounted
static func slots(m,id):
 var result={}
 for item in m.carried:
  if item.owner==id and item.slot:result[item.slot]=m.item_defs[item.id]
 return result
static func baked(s,id):
 if s.get("armor",{}).get("suit")!=id:return false
 for k in ["right","left","head","belt","feet","cloak"]:
  if s.has(k):return false
 return true
static func add(layer,k,pt,w,h,z,px=.5,py=.5,angle=0,side=1):
 var sp=Sprite2D.new()
 var path="res://assets/characters/fittings/"+k+".png"
 if not ResourceLoader.exists(path):
  sp.free()
  return
 sp.texture=load(path)
 sp.position=Vector2(pt[0]-40,pt[1]-105)
 sp.centered=false
 sp.offset=-sp.texture.get_size()*Vector2(px,py)
 sp.scale=Vector2(w,h)/sp.texture.get_size()
 sp.flip_h=side<0
 sp.rotation_degrees=angle
 sp.z_index=z
 layer.add_child(sp)
 return sp
static func paint(world,layer,id,dir,frame,dressed):
 var s=slots(world.model,id)
 var cfg=world.anchors[id]
 var row=cfg.directions[dir]
 var p=row.frames[frame].duplicate(true)
 if dressed:p.merge(p.get("outfit",{}),true)
 var back=dir>=2
 var side=[1,-1,-1,1][dir]
 var out=1 if back else -1
 var named=s.get("armor",{}).get("suit")==id
 var trim=world.cuts[id]
 if not dressed:
  if named or id=="celestina" or s.has("cloak"):
   var at=[(p.shoulders[0][0]+p.shoulders[1][0])*.5-side*3,p.chest[1]+1]
   var cape=add(layer,"cloak",at,(row.span+10)*trim.capeWidth,cfg.cape*trim.hem,6 if back else -1,.5,0,side*3+[0,-2,0,2,0][frame],side)
   if id=="celestina" and cape:cape.modulate=Color(2.6,2.4,2.2)
  if s.has("feet"):
   for foot in p.shoes:add(layer,"bootRear" if back else "boot",[foot[0],foot[1]+1],cfg.shoe,16,2,.5,1,0,side)
  if s.has("armor"):
   var k=("broad" if cfg.broad else "steel")+("Back" if back else "Front")
   var tilt=rad_to_deg(atan2(p.chest[0]-p.belt[0],p.belt[1]-p.chest[1]))
   add(layer,k,[p.chest[0],p.chest[1]-1],(row.span+3)*trim.plate,p.belt[1]-p.chest[1]+8,3,.5,0,tilt,-side if back else side)
  if s.has("head"):add(layer,"helmRear" if back else "helm",[p.head[0],p.head[1]-2],cfg.head+2,cfg.head,9,.5,.5,0,side)
  if s.has("belt"):add(layer,"belt",p.belt,cfg.belt+2,6,4,.5,.5,side*3,side)
  if s.has("right"):
   var key=s.right.get("visual","greatsword" if s.right.get("hands")==2 else "sword")
   var g=world.grips.get(key,world.grips.sword)
   var rotation=(g.rest+[0,3,0,-3,0][frame])*(side if g.second else out)
   if g.second and s.right.get("hands")==2:
    var x=p.belt[0]+side*(8 if cfg.broad else 6)
    var y=p.belt[1]-2
    p.right=[x,y]
    p.left=[x-g.second*sin(deg_to_rad(rotation))*cfg.weapon,y+g.second*cos(deg_to_rad(rotation))*cfg.weapon]
    for hand in ["right","left"]:
     var arm=Line2D.new()
     var e=p.elbows[int((hand=="right")==back)]
     arm.points=PackedVector2Array([Vector2(e[0],e[1]),Vector2(p[hand][0],p[hand][1])])
     arm.position=Vector2(-40,-105)
     arm.width=cfg.fist
     arm.default_color=Color("957558")
     arm.z_index=-1 if back else 8
     layer.add_child(arm)
   add(layer,key,p.right,g.width*cfg.weapon,g.height*cfg.weapon,-1 if g.second and back else 9,g.pivot[0],g.pivot[1],rotation)
  if s.has("left"):
   var shield=world.grips.shield
   add(layer,"shield",p.left,(26 if cfg.broad else 22)*cfg.weapon,shield.height*cfg.weapon,11,.5,.48,-out*shield.rest)
 for k in ["neck","ring1","ring2"]:
  if not s.has(k):continue
  var a=p.get(k,p.right if k=="ring1" else p.left)
  var piece=Polygon2D.new()
  piece.position=Vector2(a[0]-40,a[1]-105)
  piece.polygon=PackedVector2Array([Vector2(-2,0),Vector2(0,-2),Vector2(2,0),Vector2(0,2)])
  piece.color=Color("edc57d")
  piece.z_index=12
  layer.add_child(piece)
