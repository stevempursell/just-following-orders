extends Control
## KnotTheory Games studio splash. Picks up where the engine boot splash
## (same image, same background) leaves off, holds briefly, then fades to the
## title screen. Any tap or key skips it.

const BG := Color("#2E2B28")
const HOLD := 1.4
const FADE := 0.35
const SPLASH := preload("res://assets/branding/splash_portrait_1080x1920.png")

var _leaving := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var tr := TextureRect.new()
	tr.texture = SPLASH
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	get_tree().create_timer(HOLD).timeout.connect(_leave)

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
		_leave()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed:
		_leave()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()

func _leave() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	if bool(G.settings.get("reduce_motion", false)):
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, FADE)
	tw.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/title.tscn"))
