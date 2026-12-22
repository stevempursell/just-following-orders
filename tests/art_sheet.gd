extends Control
## Contact sheet of every ArtShapes kind, for eyeballing product art:
##   xvfb-run godot --path . res://tests/art_sheet.tscn
## Writes /tmp/art_sheet.png.

func _ready() -> void:
	get_window().size = Vector2i(1500, 1700)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var g := GridContainer.new()
	g.columns = 14
	add_child(g)
	for k in ArtShapes.KINDS:
		var v := VBoxContainer.new()
		v.add_child(ProductArt.new().setup({"art": {"kind": k, "color": "#3E7CB1", "color2": "#E9A23B"}, "retailer": "everythingnow"}, Vector2(92, 92)))
		var l := Label.new()
		l.text = k
		l.add_theme_font_size_override("font_size", 11)
		v.add_child(l)
		g.add_child(v)
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/art_sheet.png")
	get_tree().quit()
