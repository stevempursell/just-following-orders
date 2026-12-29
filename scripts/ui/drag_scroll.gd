class_name DragScroll
extends ScrollContainer
## Vertical scroller tuned to feel like an iOS list on every platform:
## - drag anywhere (mouse or touch), including starting on a button; a drag
##   past the deadzone cancels the button press instead of clicking it
## - content tracks the finger 1:1, flicks carry iOS-rate momentum
##   (UIScrollView "normal" deceleration, 0.998 per ms)
## - rubber-band overscroll at both ends, with a damped spring back
## - touching a moving list stops it without clicking what's under the finger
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
const DECEL := 2.0              ## fling decay per second: ln(1/0.998) * 1000
const MIN_SPEED := 20.0         ## px/s below which a fling stops
const MAX_FLING := 9000.0
const VELOCITY_WINDOW := 0.1    ## s of recent finger motion used for flick speed
const STALE_RELEASE := 0.1      ## finger resting this long before lift = no flick
const RUBBER := 0.55            ## iOS rubber-band constant
const SPRING := 260.0           ## spring stiffness for bounce-back (1/s^2)
const WHEEL_EASE := 18.0        ## how fast wheel scrolling catches up (1/s)

var _pressing := false
var _dragging := false
var _caught := false            ## press stopped a moving list: never a tap
var _press_y := 0.0
var _press_pos := 0.0           ## unclamped position when the drag began
var _samples: Array = []        ## [[time_s, y], ...] recent pointer positions
var _pos := 0.0                 ## unclamped scroll position during physics
var _over := 0.0                ## visual overscroll (px, + = past the bottom)
var _velocity := 0.0            ## px/s, positive = content moves up (value grows)
var _wheel_target := -1.0       ## < 0 when no wheel animation is running
var _animating := false         ## wheel, fling or bounce in progress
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

## Visual position: clamped scroll value plus the rubber-band offset.
func _visual() -> float:
	return _bar().value + _over

func _set_over(o: float) -> void:
	if not is_equal_approx(o, _over):
		_over = o
		queue_sort()  # content offset is applied after the container sorts

## iOS rubber band: x px of finger travel past the end shows this much.
func _rubber(x: float) -> float:
	var d := maxf(size.y, 1.0)
	return signf(x) * (1.0 - 1.0 / (absf(x) * RUBBER / d + 1.0)) * d

## Shows an unclamped drag position: in range scrolls, past the ends stretches.
func _show_drag(p: float) -> void:
	var m := max_scroll()
	_set_value(p)
	if p < 0.0:
		_set_over(_rubber(p))
	elif p > m:
		_set_over(_rubber(p - m))
	else:
		_set_over(0.0)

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
	# Touching a list that is still flinging or bouncing catches it, like iOS:
	# it stops where it is and the touch doesn't count as a tap.
	_caught = _animating and _wheel_target < 0.0 and (absf(_velocity) > 150.0 or absf(_over) > 1.0)
	_velocity = 0.0
	_wheel_target = -1.0
	_animating = false
	_pending = -1  # the user took over
	set_process(false)
	_press_y = y
	_press_pos = _unrubber_pos()
	_samples = [[_now(), y]]
	if _caught:
		# Deferred: the button under the finger handles this press after us.
		propagate_notification.call_deferred(NOTIFICATION_SCROLL_BEGIN)

## Unclamped position matching what is on screen (inverts the rubber band).
func _unrubber_pos() -> float:
	var v := _bar().value
	if absf(_over) < 0.01:
		return v
	var d := maxf(size.y, 1.0)
	var o := clampf(absf(_over), 0.0, d * 0.99)
	var x := (1.0 / (1.0 - o / d) - 1.0) * d / RUBBER
	return v + signf(_over) * x

func _on_drag(y: float) -> void:
	if not _dragging:
		if absf(y - _press_y) < DEADZONE and not _caught:
			return
		if max_scroll() <= 0.0 and absf(_over) < 0.01:
			return
		_dragging = true
		_press_y = y  # start moving from here so the content doesn't jump
		_press_pos = _unrubber_pos()
		# Cancels any button press under the finger (BaseButton listens for this).
		propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		scroll_started.emit()
	_show_drag(_press_pos - (y - _press_y))
	var t := _now()
	_samples.append([t, y])
	while _samples.size() > 2 and t - _samples[0][0] > VELOCITY_WINDOW:
		_samples.pop_front()
	get_viewport().set_input_as_handled()

func _end_press() -> void:
	_pressing = false
	var was_dragging := _dragging
	_dragging = false
	_velocity = 0.0
	if was_dragging and _samples.size() >= 2:
		var a: Array = _samples[0]
		var b: Array = _samples[-1]
		var dt: float = b[0] - a[0]
		# Only flick if the finger was still moving when it lifted.
		if dt > 0.004 and _now() - b[0] < STALE_RELEASE:
			_velocity = clampf(-(b[1] - a[1]) / dt, -MAX_FLING, MAX_FLING)
	_caught = false
	if absf(_velocity) >= MIN_SPEED or absf(_over) > 0.5:
		_pos = _visual()
		_animating = true
		set_process(true)
	elif was_dragging:
		_set_over(0.0)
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
	_set_over(0.0)
	_pending = -1
	if _wheel_target < 0.0:
		_pos = _bar().value
	_wheel_target = target
	_animating = true
	set_process(true)
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _pending >= 0:
		_tick_restore()
	if _wheel_target >= 0.0:
		_pos = lerpf(_pos, _wheel_target, 1.0 - exp(-WHEEL_EASE * delta))
		if absf(_pos - _wheel_target) < 0.5:
			_pos = _wheel_target
			_wheel_target = -1.0
			_animating = false  # done: don't fall through to the fling physics
		_set_value(_pos)
	elif _animating:
		_step_physics(minf(delta, 0.05))
	if _wheel_target < 0.0 and not _animating and _pending < 0:
		set_process(false)

## Fling with exponential decay inside the range; past an end, a critically
## damped spring pulls back (so a fast flick overshoots a little and settles).
func _step_physics(dt: float) -> void:
	var m := max_scroll()
	var steps := maxi(1, ceili(dt / 0.008))  # small steps keep the spring stable
	var h := dt / steps
	for i in steps:
		var edge := 0.0 if _pos < 0.0 else (m if _pos > m else _pos)
		var o := _pos - edge
		if absf(o) > 0.0001:
			var damping := 2.0 * sqrt(SPRING)
			_velocity += (-SPRING * o - damping * _velocity) * h
		else:
			_velocity *= exp(-DECEL * h)
		_pos += _velocity * h
	var edge2 := 0.0 if _pos < 0.0 else (m if _pos > m else _pos)
	var over := _pos - edge2
	if absf(over) > 0.0001 and absf(over) < 0.5 and absf(_velocity) < MIN_SPEED * 2.0:
		_pos = edge2
		over = 0.0
		_velocity = 0.0
	_set_value(_pos)
	_set_over(over)
	if absf(over) < 0.0001 and absf(_velocity) < MIN_SPEED:
		_velocity = 0.0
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
	if what == NOTIFICATION_SORT_CHILDREN:
		if absf(_over) > 0.0001:
			for c in get_children():
				if c is Control and not (c is ScrollBar) and (c as Control).visible:
					(c as Control).position.y -= _over
		if _pending >= 0:
			_apply_pending.call_deferred()

func _apply_pending() -> void:
	if _pending >= 0 and is_inside_tree():
		_set_value(_pending)

func _tick_restore() -> void:
	_apply_pending()
	_pending_frames += 1
	if _pending_frames >= 4:
		_pending = -1
