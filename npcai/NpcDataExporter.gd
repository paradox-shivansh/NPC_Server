class_name NPCDataExporter
extends Node


@onready var npc: NPC = get_parent() as NPC


func to_tick_payload() -> Dictionary:
	var schedule := {}
	for hour in npc.schedule:
		schedule[str(hour)] = npc.schedule[hour]

	var available_tasks: Array[String] = []
	for task in npc.hobbies:
		available_tasks.append(task)
	available_tasks.append_array(["sleep", "eat", "talk", "work"])

	var locations: Array[String] = []
	for loc in npc.location:
		locations.append(loc)

	return {
		"current_state": {
			"current_time": GameTime.hour + (GameTime.minute / 60.0),
			"energy": npc.energy,
			"social_energy": npc.social_energy,
			"hunger": npc.hunger,
			"state": NPC.State.keys()[npc.current_state],
			"relationship": npc.relationships,
			"personality": npc.personality,
			"important_locations": locations,
			"available_tasks": available_tasks,
		},
		"schedule": schedule,
	}


func to_tick_json() -> String:
	return JSON.stringify(to_tick_payload())
