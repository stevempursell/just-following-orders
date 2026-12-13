class_name DragScroll
extends ScrollContainer
## Vertical scroller that behaves like a phone list on every platform:
## - drag anywhere (mouse or touch), including starting on a button; a drag
##   past the deadzone cancels the button press instead of clicking it
## - fling momentum after a drag
## - mouse wheel / trackpad scroll in fixed, smoothed steps (Godot's built-in
##   step is 1/8 page per unit of wheel factor, and browsers report a wheel
##   notch as factor ~3, so one notch jumped ~40% of the page)
## - restore(pos) applies a saved position as soon as layout allows, so a
##   rebuilt page doesn't flash at the top first.
##
## Input arrives through the gui_input signal of each descendant, so it only
## sees presses that actually land on this list (modal overlays block it).

const DEADZONE := 10.0          ## viewport px before a press becomes a drag
const WHEEL_NOTCH := 120.0      ## viewport px per mouse-wheel notch
const WHEEL_UNIT := 40.0        ## px per unit of wheel factor (trackpads)
const FRICTION := 4.0           ## fling decay per second (exponential)
const MIN_FLING := 60.0         ## px/s below which a fling stops
const MAX_FLING := 6000.0
const WHEEL_EASE := 18.0        ## how fast wheel scrolling catches up (1/s)

var _pressing := false
var _dragging := false
var _press_y := 0.0
var _press_value := 0.0
var _samples: Array = []        ## [[time_s, y], ...] recent pointer positions
var _velocity := 0.0            ## px/s, positive = content moves up (value grows)
var _wheel_target := -1.0       ## < 0 when no wheel animation is running
var _animating := false        ## wheel or fling motion in progress
var _pending := -1              ## restore() target waiting for layout
var _pending_frames := 0

func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Disable the engine's own touch drag; this script does it for all inputs.
	scroll_deadzone = 1 << 20
	set_process(false)

func _enter_tree() -> void:
	_hook(self)
	_hook_tree(self)
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is Control and is_ancestor_of(n) and _owner_scroll(n) == self:
		_hook(n)

func _hook_tree(n: Node) -> void:
	for c in n.get_children():
		if c is DragScroll:
			continue  # nested scroller handles its own subtree
		if c is Control:
			_hook(c)
		_hook_tree(c)

func _hook(c: Control) -> void:
	if c.has_meta(&"_drag_scroll"):
		return
	c.set_meta(&"_drag_scroll", true)
	c.gui_input.connect(_on_input.bind(c))

func _owner_scroll(n: Node) -> DragScroll:
	var p := n.get_parent()
	while p:
		if p is DragScroll:
			return p
		p = p.get_parent()
	return null

# ------------------------------------------------------------------ input

func _bar() -> VScrollBar:
	return get_v_scroll_bar()

func max_scroll() -> float:
	var b := _bar()
	return maxf(0.0, b.max_value - b.page)

func _set_value(v: float) -> bool:
	var b := _bar()
	var before := b.value
	b.value = clampf(v, 0.0, max_scroll())
	return not is_equal_approx(b.value, before)

## The event's position is local to the control that received it.
func _local_y(ev: InputEventMouse, from: Control) -> float:
	var g := from.get_global_transform_with_canvas() * ev.position
	return (get_global_transform_with_canvas().affine_inverse() * g).y

func _now() -> float:
	return Time.get_ticks_usec() / 1_000_000.0

func _on_input(ev: InputEvent, from: Control) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				_on_wheel(mb)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_begin_press(_local_y(mb, from))
		elif _pressing:
			_end_press()
	elif ev is InputEventMouseMotion and _pressing:
		_on_drag(_local_y(ev, from))

func _begin_press(y: float) -> void:
	# A second (duplicate, bubbled) press for the same touch is harmless.
	if _pressing:
		return
	_pressing = true
	_dragging = false
	_velocity = 0.0
	_wheel_target = -1.0
	_press_y = y
	_press_value = _bar().value
	_samples = [[_now(), _press_y]]
	_pending = -1  # the user took over
	_animating = false  # a touch stops a fling

func _on_drag(y: float) -> void:
	if not _dragging:
		if absf(y - _press_y) < DEADZONE or max_scroll() <= 0.0:
			return
		_dragging = true
		_press_y = y  # start moving from here so the content doesn't jump
		_press_value = _bar().value
		# Cancels any button press under the finger (BaseButton listens for this).
		propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		scroll_started.emit()
	_set_value(_press_value - (y - _press_y))
	var t := _now()
	_samples.append([t, y])
	while _samples.size() > 2 and t - _samples[0][0] > 0.1:
		_samples.pop_front()
	get_viewport().set_input_as_handled()

func _end_press() -> void:
	_pressing = false
	if not _dragging:
		return
	_dragging = false
	_velocity = 0.0
	if _samples.size() >= 2:
		var a: Array = _samples[0]
		var b: Array = _samples[-1]
		var dt: float = b[0] - a[0]
		# Only fling if the finger was still moving when it lifted.
		if dt > 0.005 and _now() - b[0] < 0.08:
			_velocity = clampf(-(b[1] - a[1]) / dt, -MAX_FLING, MAX_FLING)
	if absf(_velocity) >= MIN_FLING:
		_animating = true
		set_process(true)
	else:
		_finish_scroll()

func _on_wheel(mb: InputEventMouseButton) -> void:
	if max_scroll() <= 0.0:
		return
	var f := mb.factor if mb.factor > 0.0 else 1.0
	# Discrete wheels (factor >= ~0.9 on web, 1.0 native) get a fixed notch;
	# trackpads send many small factors and scroll proportionally.
	var amount := WHEEL_NOTCH if f >= 0.85 else f * WHEEL_UNIT
	amount = minf(amount, WHEEL_NOTCH)
	var dir := -1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
	var base := _wheel_target if _wheel_target >= 0.0 else _bar().value
	var target := clampf(base + dir * amount, 0.0, max_scroll())
	if is_equal_approx(target, _bar().value) and _wheel_target < 0.0:
		return  # at the end: let an outer scroller have it
	_velocity = 0.0
	_pending = -1
	_wheel_target = target
	_animating = true
	set_process(true)
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _pending >= 0:
		_tick_restore()
	if _wheel_target >= 0.0:
		var v := _bar().value
		var nv := lerpf(v, _wheel_target, 1.0 - exp(-WHEEL_EASE * delta))
		if absf(nv - _wheel_target) < 0.5:
			nv = _wheel_target
			_wheel_target = -1.0
		_set_value(nv)
	elif absf(_velocity) >= MIN_FLING:
		if not _set_value(_bar().value + _velocity * delta):
			_velocity = 0.0  # hit an end
		_velocity *= exp(-FRICTION * delta)
	if _wheel_target < 0.0 and absf(_velocity) < MIN_FLING and _pending < 0:
		_velocity = 0.0
		set_process(false)
		if _animating:
			_animating = false
			_finish_scroll()

func _finish_scroll() -> void:
	scroll_ended.emit()
	propagate_notification(NOTIFICATION_SCROLL_END)

## True while the user is dragging or the list is still moving.
func is_moving() -> bool:
	return _dragging or _animating

# ------------------------------------------------------------------ restore

## Scroll to pos once the content is laid out (no one-frame flash at the top).
## Layout settles over a few sorts, each of which may clamp the value, so the
## position is re-applied after every sort and for a few frames.
func restore(pos: int) -> void:
	_pending = pos
	_pending_frames = 0
	set_process(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN and _pending >= 0:
		_apply_pending.call_deferred()

func _apply_pending() -> void:
	if _pending >= 0 and is_inside_tree():
		_set_value(_pending)

func _tick_restore() -> void:
	_apply_pending()
	_pending_frames += 1
	if _pending_frames >= 4:
		_pending = -1
