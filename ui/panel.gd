extends PanelContainer
var box=VBoxContainer.new()
func _init():
 var bg=StyleBoxFlat.new()
 bg.bg_color=Color("17232af7")
 bg.border_color=Color("b69661")
 bg.set_border_width_all(1)
 bg.set_content_margin_all(14)
 add_theme_stylebox_override("panel",bg)
 var scroll=ScrollContainer.new()
 scroll.custom_minimum_size=Vector2(1040,276)
 add_child(scroll)
 scroll.add_child(box)
 box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
func clear():
 for n in box.get_children():
  box.remove_child(n)
  n.queue_free()
func button(title,callback):
 var b=Button.new()
 b.text=title
 b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 b.custom_minimum_size.y=33
 b.pressed.connect(callback)
 box.add_child(b)
 return b
func prose(t):
 var label=RichTextLabel.new()
 label.text=t
 label.custom_minimum_size=Vector2(1030,153)
 label.add_theme_color_override("default_color",Color("efdfbe"))
 label.add_theme_font_size_override("normal_font_size",18)
 box.add_child(label)
 return label
