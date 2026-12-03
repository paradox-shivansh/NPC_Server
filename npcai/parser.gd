class_name NPCController
extends Node

@onready var npc: NPC = get_parent() as NPC
@onready var anim: AnimatedSprite2D = npc.get_node("AnimatedSprite2D")

#var _target_marker: Marker2D = null
var _arrival_anim: String = ""
var _last_dir_name: String = "down"
var _is_walking_to_target: bool = false
var _walk_time: float = 0.0

const ARRIVAL_THRESHOLD := 4.0
const MAX_WALK_TIME := 60.0


#func walk_to(destination: Marker2D, on_arrive_anim: String = "") -> void:
	#if not destination:
		#push_warning("walk_to called with null Marker2D")
		#return
	#_target_marker = destination
	#_arrival_anim = on_arrive_anim
	#_is_walking_to_target = true
	#_walk_time = 0.0
	#npc.current_state = NPC.State.WALKING
#
#
##func _physics_process(delta: float) -> void:
	##if not _is_walking_to_target or not _target_marker:
		##return
##
	### Safety: give up if stuck on an obstacle
	##_walk_time += delta
	##if _walk_time > MAX_WALK_TIME:
		##_is_walking_to_target = false
		##npc.velocity = Vector2.ZERO
		##npc.current_state = NPC.State.IDLE
		##_play_anim_safe("idle_" + _last_dir_name)
		##_log("walk TIMED OUT, back to IDLE", "red")
		##return
##
	##var diff := _target_marker.global_position - npc.global_position
##
	##if diff.length() <= ARRIVAL_THRESHOLD:
		##npc.global_position = _target_marker.global_position
		##npc.velocity = Vector2.ZERO
		##_is_walking_to_target = false
		##_on_arrived()
		##return
##
	##var move_dir := Vector2.ZERO
	##if absf(diff.x) > ARRIVAL_THRESHOLD:
		##move_dir.x = signf(diff.x)
		##_last_dir_name = "right" if move_dir.x > 0 else "left"
	##elif absf(diff.y) > ARRIVAL_THRESHOLD:
		##move_dir.y = signf(diff.y)
		##_last_dir_name = "down" if move_dir.y > 0 else "up"
##
	##npc.velocity = move_dir * npc.speed
	##npc.move_and_slide()
	##_play_anim_safe("walk_" + _last_dir_name)
##
##
###func _on_arrived() -> void:
	###match _arrival_anim.to_lower():
		###"work": npc.current_state = NPC.State.WORKING
		###"sleep": npc.current_state = NPC.State.SLEEPING
		###"eat": npc.current_state = NPC.State.EATING
		###"talk": npc.current_state = NPC.State.TALKING
		###_: npc.current_state = NPC.State.HOBBY if _arrival_anim in npc.hobbies else NPC.State.IDLE
###
	###_log("ARRIVED, state=%s" % NPC.State.keys()[npc.current_state], "orange")
###
	###if _arrival_anim != "" and anim.sprite_frames.has_animation(_arrival_anim):
		###anim.play(_arrival_anim)
	###else:
		###_play_anim_safe("idle_" + _last_dir_name)
#func _physics_process(delta: float) -> void:
	#if not _is_walking_to_target or not _target_marker:
		#return
#
	#var diff := _target_marker.global_position - npc.global_position
#
	## Arrived when BOTH axes are close enough
	#if absf(diff.x) <= ARRIVAL_THRESHOLD and absf(diff.y) <= ARRIVAL_THRESHOLD:
		#npc.global_position = _target_marker.global_position
		#npc.velocity = Vector2.ZERO
		#_is_walking_to_target = false
		#_on_arrived()
		#return
#
	## Safety: give up if stuck (obstacle, etc.)
	#_walk_time += delta
	#if _walk_time > MAX_WALK_TIME:
		#_is_walking_to_target = false
		#npc.velocity = Vector2.ZERO
		#npc.current_state = NPC.State.IDLE
		#_play_anim_safe("idle_" + _last_dir_name)
		#_log("walk TIMED OUT. pos=%s target=%s diff=%s" % [
			#npc.global_position, _target_marker.global_position, diff
		#], "red")
		#return
#
	#var move_dir := Vector2.ZERO
	#if absf(diff.x) > ARRIVAL_THRESHOLD:
		#move_dir.x = signf(diff.x)
		#_last_dir_name = "right" if move_dir.x > 0 else "left"
	#else:
		#move_dir.y = signf(diff.y)
		#_last_dir_name = "down" if move_dir.y > 0 else "up"
#
	#npc.velocity = move_dir * npc.speed
	#npc.move_and_slide()
	#_play_anim_safe("walk_" + _last_dir_name)
var _path: Array[Vector2] = []
var _path_i: int = 0


func walk_to(destination: Marker2D, on_arrive_anim: String = "") -> void:
	if not destination:
		push_warning("walk_to called with null Marker2D")
		return

	var nav: NavGrid = get_tree().get_first_node_in_group("nav_grid")
	if nav == null:
		_log("No NavGrid in scene!", "red")
		return

	var path := nav.get_path_global(npc.global_position, destination.global_position)
	if path.is_empty():
		_log("NO PATH to %s" % destination.name, "red")
		_log(nav.debug_path(npc.global_position, destination.global_position), "red")
		return
	# Finish exactly on the marker if it's on a walkable tile
	if nav.is_walkable_world(destination.global_position):
		path.append(destination.global_position)

	_path = path
	_path_i = 0
	_arrival_anim = on_arrive_anim
	_walk_time = 0.0
	_is_walking_to_target = true
	npc.current_state = NPC.State.WALKING
	_log("path found: %d waypoints" % path.size(), "gray")


func _physics_process(delta: float) -> void:
	if not _is_walking_to_target:
		return

	_walk_time += delta
	if _walk_time > MAX_WALK_TIME:
		_is_walking_to_target = false
		npc.velocity = Vector2.ZERO
		npc.current_state = NPC.State.IDLE
		_play_anim_safe("idle_" + _last_dir_name)
		_log("walk TIMED OUT", "red")
		return

	# Advance past waypoints we've reached
	var reach := maxf(2.0, npc.speed * delta)
	while _path_i < _path.size() and npc.global_position.distance_to(_path[_path_i]) <= reach:
		_path_i += 1

	if _path_i >= _path.size():
		npc.velocity = Vector2.ZERO
		_is_walking_to_target = false
		_on_arrived()
		return

	var diff := _path[_path_i] - npc.global_position
	if absf(diff.x) > absf(diff.y):
		_last_dir_name = "right" if diff.x > 0 else "left"
	else:
		_last_dir_name = "down" if diff.y > 0 else "up"

	npc.velocity = diff.normalized() * npc.speed
	npc.move_and_slide()
	_play_anim_safe("walk_" + _last_dir_name)
func _on_arrived() -> void:
	match _arrival_anim.to_lower():
		"work": npc.current_state = NPC.State.WORKING
		"sleep": npc.current_state = NPC.State.SLEEPING
		"eat": npc.current_state = NPC.State.EATING
		"talk": npc.current_state = NPC.State.TALKING
		_: npc.current_state = NPC.State.HOBBY if _arrival_anim in npc.hobbies else NPC.State.IDLE

	_log("ARRIVED, state=%s" % NPC.State.keys()[npc.current_state], "orange")
	_apply_task_effects(_arrival_anim)
	# 1) Try to play an animation named after the task
	var task_anim := _resolve_animation(_arrival_anim)
	if task_anim != "":
		anim.play(task_anim)
		_log("playing animation '%s'" % task_anim, "orange")
		return

	# 2) Fall back to idle
	_log("no animation for task '%s'. Available: %s" % [
		_arrival_anim, ", ".join(Array(anim.sprite_frames.get_animation_names()))
	], "red")

	var idle_name := "idle_" + _last_dir_name
	if anim.sprite_frames.has_animation(idle_name):
		anim.play(idle_name)
	elif anim.sprite_frames.has_animation("idle"):
		anim.play("idle")
	else:
		anim.stop()

func _apply_task_effects(task: String) -> void:
	match task.to_lower():
		"eat":
			npc.hunger = 100.0
		"talk":
			npc.social_energy = 100.0
		"sleep":
			npc.energy = 100.0
		_:
			return
	_log("stats updated by '%s': energy=%d social=%d hunger=%d" % [
		task, npc.energy, npc.social_energy, npc.hunger
	], "orange")
# Finds an animation matching the task name, ignoring upper/lower case.
# Returns "" if there isn't one.
func _resolve_animation(task: String) -> String:
	if anim.sprite_frames == null or task == "" or task == "none":
		return ""
	var frames := anim.sprite_frames
	if frames.has_animation(task):
		return task
	var wanted := task.to_lower()
	for n in frames.get_animation_names():
		if String(n).to_lower() == wanted:
			return String(n)
	return ""
func _play_anim_safe(anim_name: String) -> void:
	if anim.sprite_frames and anim.sprite_frames.has_animation(anim_name):
		if anim.animation != anim_name:
			anim.play(anim_name)


# Returns a summary dictionary: ok, reasoning, interrupt, destination, task, outcome
func apply_decision_from_json(json_string: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(json_string) != OK:
		return {"ok": false, "outcome": "JSON parse failed: %s" % json.get_error_message()}

	var data = json.data
	if not (data is Dictionary):
		return {"ok": false, "outcome": "response was not a JSON object"}

	var rel_data: Dictionary = data.get("relationship", {})
	for person_name in rel_data:
		npc.relationships[str(person_name)] = float(rel_data[person_name])

	var pers_data: Dictionary = data.get("personality", {})
	for trait_name in pers_data:
		npc.personality[str(trait_name)] = float(pers_data[trait_name])

	var output_data: Dictionary = data.get("output", {})
	var interrupt: int = int(output_data.get("Interrupt", 0))
	var destination: String = str(output_data.get("destinationLocation", "none"))
	var todo_task: String = str(output_data.get("todoTask", "none"))

	var result := {
		"ok": true,
		"reasoning": data.get("reasoning", ""),
		"interrupt": interrupt,
		"destination": destination,
		"task": todo_task,
		"outcome": "no change",
	}

	if interrupt == 1:
		if npc.location.has(destination):
			walk_to(npc.location[destination], todo_task)
			result["outcome"] = "walking to %s" % destination
		else:
			result["outcome"] = "UNKNOWN location '%s'" % destination

	return result


func _log(msg: String, color: String = "white") -> void:
	print("[%s] %s" % [npc.npc_name, msg])
	get_tree().call_group("debug_ui", "log_event", "[%s] %s" % [npc.npc_name, msg], color)
