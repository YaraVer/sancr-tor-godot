# Godot 4: повесьте на Node2D; папку assets скопируйте в res://assets, карту — в res://maps
extends Node2D
@export_file("*.json") var map_path := "res://maps/level1.json"

func _ready() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map_path))
	var w: float = m.tw
	var h: float = m.th
	for layer in m.layers:
		if not layer.on:
			continue
		var holder := Node2D.new()
		holder.name = layer.name
		holder.y_sort_enabled = true
		add_child(holder)
		var items: Array = layer.get("items", [])
		for key: String in layer.get("cells", {}):
			var c := key.split(",")
			items.append({"asset": layer.cells[key], "x": c[0].to_int(), "y": c[1].to_int()})
		for o: Dictionary in items:
			var x: float = o.x
			var y: float = o.y
			if x >= m.cols or y >= m.rows or (m.get("room") == null and "%d,%d" % [roundi(x), roundi(y)] in m.get("holes", [])) or o.asset == null:
				continue
			var s := Sprite2D.new()
			if m.get("pics", {}).has(o.asset):
				var parts: PackedStringArray = m.pics[o.asset].split(",")
				var img := Image.new()
				if "webp" in parts[0]:
					img.load_webp_from_buffer(Marshalls.base64_to_raw(parts[1]))
				else:
					img.load_png_from_buffer(Marshalls.base64_to_raw(parts[1]))
				s.texture = ImageTexture.create_from_image(img)
			else:
				s.texture = load("res://assets/" + o.asset)
			var k := 1.0
			if o.get("width", 0) > 0:
				k = o.width / s.texture.get_width()
			s.scale = Vector2(k, k)
			s.flip_h = o.get("flip", false)
			if m.mode == "iso":
				s.position = Vector2((x - y) * w / 2, (x + y) * h / 2 + h)
			else:
				s.position = Vector2(x * w + w / 2, y * h + h)
			# опора остаётся на клетке для Y-сортировки, высота Z только сдвигает картинку
			s.offset = Vector2(0, -s.texture.get_height() / 2.0 - o.get("z", 0) / k)
			if m.get("room") != null:
				s.position.y -= h / 2
				if o.get("kind", "") == "wall":
					s.offset.y += s.texture.get_height() / 2.0
			s.rotation_degrees = o.get("rot", 0)
			s.set_meta("data", o)
			holder.add_child(s)
