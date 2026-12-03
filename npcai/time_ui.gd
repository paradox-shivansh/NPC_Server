extends CanvasLayer

const MAX_LINES := 10        # max messages on screen at once
const LIFETIME := 6.0        # real seconds a message stays visible
const FADE_TIME := 1.5       # last part of the lifetime is a fade-out
const FONT_SIZE := 5

@onready var label: Label = $Label

var _box: VBoxContainer
var _stats_label: RichTextLabel
var _log_label: RichTextLabel
var _entries: Array[Dictionary] = []   # {time, text, color, born}


func _ready() -> void:
	add_to_group("debug_ui")

	label.position = Vector2(8, 4)
	label.add_theme_font_size_override("font_size", 12)

	_box = VBoxContainer.new()
	_box.position = Vector2(8, 22)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)

	_stats_label = _make_label()
	_log_label = _make_label()
	_box.add_child(_stats_label)
	_box.add_child(_log_label)

	GameTime.minute_changed.connect(_on_minute_changed)
	_update_label()
	_update_stats()


func _make_label() -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size = Vector2(380, 0)
	l.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	return l


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		_box.visible = not _box.visible


func _process(_delta: float) -> void:
	if _entries.is_empty():
		if _log_label.text != "":
			_log_label.text = ""
		return

	var now := Time.get_ticks_msec() / 1000.0

	# Drop expired messages (oldest are always first)
	while not _entries.is_empty() and now - _entries[0]["born"] >= LIFETIME:
		_entries.pop_front()

	# Rebuild text with per-line fade
	var lines: Array[String] = []
	for e in _entries:
		var age: float = now - e["born"]
		var alpha := clampf((LIFETIME - age) / FADE_TIME, 0.0, 1.0)
		var c: Color = e["color"]
		c.a = alpha
		var gray := Color(Color.GRAY, alpha)
		lines.append("[color=#%s]%s[/color] [color=#%s]%s[/color]" % [
			gray.to_html(true), e["time"], c.to_html(true), e["text"]
		])
	_log_label.text = "\n".join(lines)


func _on_minute_changed(_hour: int, _minute: int) -> void:
	_update_label()
	_update_stats()


func _update_label() -> void:
	label.text = "Day %d  %s" % [GameTime.day, GameTime.get_time_string()]


func _stat(stat_name: String, value: float, urgent_below: float) -> String:
	var col := "red" if value < urgent_below else ("yellow" if value < urgent_below + 20.0 else "lime")
	return "%s:[color=%s]%d[/color]" % [stat_name, col, int(value)]


func _update_stats() -> void:
	var rows: Array[String] = []
	for n in get_tree().get_nodes_in_group("npc"):
		var npc := n as NPC
		if npc == null:
			continue
		rows.append("[color=white]%s[/color]  %s  %s  %s  [color=gray]%s[/color]" % [
			npc.npc_name,
			_stat("E", npc.energy, 40.0),
			_stat("S", npc.social_energy, 40.0),
			_stat("H", npc.hunger, 30.0),
			NPC.State.keys()[npc.current_state],
		])
	_stats_label.text = "\n".join(rows)


# Called by the bridge and controller via call_group("debug_ui", "log_event", ...)
func log_event(msg: String, color: String = "white") -> void:
	_entries.append({
		"time": GameTime.get_time_string(),
		"text": msg.replace("[", "[lb]"),   # keep [Bill] from being read as a BBCode tag
		"color": Color.from_string(color, Color.WHITE),
		"born": Time.get_ticks_msec() / 1000.0,
	})
	while _entries.size() > MAX_LINES:
		_entries.pop_front()
	_update_stats()
