extends RefCounted
const INK="151819fa"
const GOLD="edc77d"
const PAPER="f0e2c6"
const EDGE="87673e"
var serif=SystemFont.new()
var sans=SystemFont.new()
var italic=SystemFont.new()
func _init():
 serif.font_names=PackedStringArray(["Georgia","Times New Roman","Liberation Serif","DejaVu Serif"])
 italic.font_names=serif.font_names
 italic.font_italic=true
 sans.font_names=PackedStringArray(["Segoe UI","Liberation Sans","DejaVu Sans"])
func style(fill=INK,border=EDGE,line=1):
 var s=StyleBoxFlat.new()
 s.bg_color=Color(fill)
 s.border_color=Color(border)
 s.set_border_width_all(line)
 return s
func place(root,n,x,y,w,h):
 root.add_child(n)
 n.position=Vector2(roundf(x),roundf(y))
 n.size=Vector2(roundf(w),roundf(h))
 return n
func blank(root,x,y,w,h):
 var n=Control.new()
 n.mouse_filter=Control.MOUSE_FILTER_IGNORE
 return place(root,n,x,y,w,h)
func box(root,x,y,w,h,fill=INK,border=EDGE,line=1):
 var n=Panel.new()
 n.add_theme_stylebox_override("panel",style(fill,border,line))
 return place(root,n,x,y,w,h)
func frame(root,x,y,w,h):
 var n=box(root,x,y,w,h)
 var inside=box(n,4,4,w-8,h-8,"00000000","503e27")
 inside.mouse_filter=Control.MOUSE_FILTER_IGNORE
 for dx in [0,w]:
  for dy in [0,h]:
   var dot=box(n,dx,dy-4,6,6,GOLD,EDGE)
   dot.rotation=PI/4
   dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
 return n
func caption(root,t,x,y,w,h,px=18,color=PAPER,center=true,modern=false):
 var l=Label.new()
 l.text=t
 l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.add_theme_font_override("font",sans if modern else serif)
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",Color(color))
 l.add_theme_color_override("font_shadow_color",Color.BLACK)
 l.clip_text=true
 return place(root,l,x,y,w,h)
func button(root,t,action,x,y,w,h,px=17,flat=false):
 var b=Button.new()
 b.text=t
 b.clip_text=true
 b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 b.add_theme_font_override("font",serif)
 b.add_theme_font_size_override("font_size",px)
 b.add_theme_color_override("font_color",Color(PAPER))
 b.add_theme_color_override("font_hover_color",Color(GOLD))
 b.add_theme_stylebox_override("normal",style("00000000","00000000",0) if flat else style("212226ef","694d2e"))
 b.add_theme_stylebox_override("hover",style("7751305a","b4874b"))
 b.add_theme_stylebox_override("pressed",style("453527","f4bf72"))
 b.add_theme_stylebox_override("disabled",style("1518195e","443a30"))
 b.add_theme_stylebox_override("focus",style("00000000","be975e"))
 b.pressed.connect(action)
 return place(root,b,x,y,w,h)
func picture(root,path,x,y,w,h,cover=false):
 var n=TextureRect.new()
 if ResourceLoader.exists(path):n.texture=load(path)
 n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 n.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 n.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 n.mouse_filter=Control.MOUSE_FILTER_IGNORE
 return place(root,n,x,y,w,h)
func line(root,x,y,w):
 for dx in [0,w*.5+22]:box(root,x+dx,y,w*.5-22,1,"614a2c",EDGE,0)
 caption(root,"✦",x+w*.5-20,y-12,40,24,16,GOLD)
func shade(root,w,h,radial=false):
 var g=Gradient.new()
 g.colors=PackedColorArray([Color("322a26"),Color("080a0c")]) if radial else PackedColorArray([Color("020408fa"),Color("05090a96"),Color("080b0f00")])
 g.offsets=PackedFloat32Array([0,1]) if radial else PackedFloat32Array([0,.31,.74])
 var tex=GradientTexture2D.new()
 tex.gradient=g
 tex.width=512
 tex.height=256
 if radial:
  tex.fill=GradientTexture2D.FILL_RADIAL
  tex.fill_from=Vector2(.5,.46)
  tex.fill_to=Vector2(1,.75)
 else:tex.fill_to=Vector2(1,0)
 var n=picture(root,"res://assets/environment/title.webp",0,0,w,h)
 n.stretch_mode=TextureRect.STRETCH_SCALE
 n.texture=tex
 return n
func book(root,x,y,w,h,px=18):
 var r=RichTextLabel.new()
 r.add_theme_font_override("normal_font",serif)
 r.add_theme_font_override("italics_font",italic)
 r.add_theme_font_size_override("normal_font_size",px)
 r.add_theme_font_size_override("italics_font_size",px)
 r.add_theme_constant_override("line_separation",5)
 r.add_theme_color_override("default_color",Color(PAPER))
 return place(root,r,x,y,w,h)
func wipe(n):
 for v in n.get_children():
  n.remove_child(v)
  v.queue_free()
