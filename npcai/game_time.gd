extends Node

signal minute_changed(hour: int, minute: int)
signal hour_changed(hour: int)
signal day_changed(day: int)

## Real seconds it takes for 1 in-game minute to pass
@export var seconds_per_game_minute := 1.0

var day := 1
var hour := 6
var minute := 0
var paused := false
var total_seconds := 0.0   # real seconds since the game started

var _accumulator := 0.0


func _process(delta: float) -> void:
	if paused:
		return

	total_seconds += delta
	_accumulator += delta

	while _accumulator >= seconds_per_game_minute:
		_accumulator -= seconds_per_game_minute
		_advance_minute()


func _advance_minute() -> void:
	minute += 1
	if minute >= 60:
		minute = 0
		hour += 1
		hour_changed.emit(hour % 24)
		if hour >= 24:
			hour = 0
			day += 1
			day_changed.emit(day)
	minute_changed.emit(hour, minute)


func get_time_string() -> String:
	return "%02d:%02d" % [hour, minute]


func is_daytime() -> bool:
	return hour >= 6 and hour < 18


func set_time(new_hour: int, new_minute: int = 0) -> void:
	hour = new_hour
	minute = new_minute
