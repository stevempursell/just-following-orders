class_name Cal
extends RefCounted
## Calendar and clock helpers. Time is stored as absolute minutes since
## Day 0 (Monday) at 00:00. Day 0 is "Mon, Dec 7".

const DAY_START := 9 * 60
const DAY_END := 17 * 60
const MIN_PER_DAY := 1440
const WEEKDAYS := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
const WEEKDAYS_LONG := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
const START_DATE := 7 # Dec 7
const MONTH := "Dec"

static func abs_time(day: int, minute: int) -> int:
	return day * MIN_PER_DAY + minute

static func day_of(t: int) -> int:
	return int(floor(float(t) / MIN_PER_DAY))

static func minute_of(t: int) -> int:
	return posmod(t, MIN_PER_DAY)

static func weekday(day: int) -> int:
	return posmod(day, 7)

static func is_business_day(day: int) -> bool:
	return weekday(day) < 5

static func next_business_day(day: int) -> int:
	var d := day + 1
	while not is_business_day(d):
		d += 1
	return d

## Add n business days to a day. add_business_days(Mon, 1) == Tue; (Fri, 1) == Mon.
static func add_business_days(day: int, n: int) -> int:
	var d := day
	for i in n:
		d = next_business_day(d)
	return d

## Business days from day a to day b (b > a). Used for lateness.
static func business_days_between(a: int, b: int) -> int:
	if b <= a:
		return 0
	var n := 0
	var d := a
	while d < b:
		d += 1
		if is_business_day(d):
			n += 1
	return n

static func fmt_clock(minute: int) -> String:
	var m := posmod(minute, MIN_PER_DAY)
	var h := m / 60
	var mm := m % 60
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mm, ampm]

## "Dec 14", "Jan 1": the calendar date of a day, across month ends.
static func fmt_date(day: int) -> String:
	var d := START_DATE + day
	return "%s %d" % [MONTH, d] if d <= 31 else "Jan %d" % (d - 31)

static func week_of(day: int) -> int:
	return int(floor(float(day) / 7.0))

static func fmt_day(day: int) -> String:
	return "%s, %s" % [WEEKDAYS[weekday(day)], fmt_date(day)]

static func fmt_day_long(day: int) -> String:
	return "%s, %s" % [WEEKDAYS_LONG[weekday(day)], fmt_date(day)]

static func fmt_abs(t: int) -> String:
	return "%s, %s" % [fmt_day(day_of(t)), fmt_clock(minute_of(t))]

## Short relative label used in shipping estimates: "Today 8 PM", "Wed Dec 9".
static func fmt_eta(t: int, now: int) -> String:
	var d := day_of(t)
	var nd := day_of(now)
	if d == nd:
		return "Today by " + fmt_clock(minute_of(t))
	if d == nd + 1:
		return "Tomorrow by " + fmt_clock(minute_of(t))
	return "%s by %s" % [fmt_day(d), fmt_clock(minute_of(t))]
