extends CanvasLayer
## Hidden frame-rate readout for testing on devices. Toggle by tapping the
## version number on the title screen five times.

var _label: Label
var _acc := 0.0
var _frames := 0
var _worst := 0.0

func _ready() -> void:
	layer = 128
	_label = Label.new()
	_label.position = Vector2(8, 4)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false
	set_process(false)

func toggle() -> void:
	visible = not visible
	set_process(visible)

func _process(delta: float) -> void:
	_acc += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _acc >= 0.5:
		var vp := get_viewport()
		_label.text = "%d fps  worst %d ms  %dx%d" % [roundi(_frames / _acc), roundi(_worst * 1000.0), vp.get_window().size.x if vp.get_window() else 0, vp.get_window().size.y if vp.get_window() else 0]
		_acc = 0.0
		_frames = 0
		_worst = 0.0
