class_name NPCAIBridge
extends Node

@export var api_url: String = "http://127.0.0.1:8000/tick"
@export var request_on_ready: bool = true
@export var request_interval_hour: int = 1
@export var request_timeout: float = 30.0
@export var max_stagger_seconds: float = 2.0

@onready var npc: NPC = get_parent() as NPC
@onready var exporter: NPCDataExporter = npc.get_node("NPCDataExporter")
@onready var controller: NPCController = npc.get_node("NPCController")
@onready var http: HTTPRequest = $HTTPRequest

var _is_request_in_flight: bool = false
var _sent_msec: int = 0


func _ready() -> void:
	http.timeout = request_timeout
	http.request_completed.connect(_on_request_completed)
	GameTime.minute_changed.connect(_on_minute_changed)

	if request_on_ready:
		_request_after_stagger()


func _on_minute_changed(hour: int, minute: int) -> void:
	if minute != 0:
		return
	if hour % request_interval_hour != 0:
		return
	if npc.current_state == NPC.State.WALKING:
		return
	_request_after_stagger()

# Small random delay so many NPCs don't hit the API at the same instant
func _request_after_stagger() -> void:
	await get_tree().create_timer(randf_range(0.1, max_stagger_seconds)).timeout
	request_npc_decision()


func request_npc_decision() -> void:
	if _is_request_in_flight:
		_log("skipped: previous request still waiting", "gray")
		return
	if npc.current_state == NPC.State.WALKING:
		return

	var payload: Dictionary = exporter.to_tick_payload()
	var s: Dictionary = payload["current_state"]
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json"
	])

	var err := http.request(api_url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		_log("FAILED to start request (error %d)" % err, "red")
		return

	_is_request_in_flight = true
	_sent_msec = Time.get_ticks_msec()
	_log("SENT  state=%s  energy=%d  social=%d  hunger=%d  time=%.2f" % [
		s["state"], s["energy"], s["social_energy"], s["hunger"], s["current_time"]
	], "cyan")


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_request_in_flight = false
	var latency := Time.get_ticks_msec() - _sent_msec

	if result != HTTPRequest.RESULT_SUCCESS:
		_log("NETWORK ERROR (result %d) after %d ms" % [result, latency], "red")
		return

	var text := body.get_string_from_utf8()
	if response_code != 200:
		_log("HTTP %d after %d ms: %s" % [response_code, latency, text.left(160)], "red")
		return

	_log("RECEIVED  HTTP 200 in %d ms" % latency, "lime")

	# The NPC started walking while we waited, so the reply is stale
	if npc.current_state == NPC.State.WALKING:
		_log("IGNORED reply (NPC already walking)", "gray")
		return

	var r: Dictionary = controller.apply_decision_from_json(text)
	if not r.get("ok", false):
		_log("PARSE ERROR: %s" % r.get("outcome", "?"), "red")
		return

	_log("REASON: %s" % str(r["reasoning"]).left(140), "white")
	_log("DECISION  interrupt=%d  dest=%s  task=%s  -> %s" % [
		r["interrupt"], r["destination"], r["task"], r["outcome"]
	], "yellow")


func _log(msg: String, color: String = "white") -> void:
	print("[%s] %s" % [npc.npc_name, msg])
	get_tree().call_group("debug_ui", "log_event", "[%s] %s" % [npc.npc_name, msg], color)
