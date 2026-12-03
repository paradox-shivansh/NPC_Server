class_name NPC
extends CharacterBody2D
enum State { IDLE, WALKING, WORKING, SLEEPING, EATING, TALKING, HOBBY }
var current_state = State.IDLE
@export var npc_name := "Bill"
@export var npc_state: State = State.IDLE
@export var speed := 100.0
@export var social_energy : float
@export var hunger : float
@export var energy : float
@export var relationships: Dictionary[String ,float] = {
	"Abigail" : 0.6,
}
@export var personality : Dictionary[String, float]= {
	"Openness" : 0.9, # his measures how eager a character is to try new things and think creatively. A high score means they are curious and adventurous, while a low score means they prefer familiar routines and traditional rules.
	"Conscientiousness" : 0.9, # A high score means they are reliable and plan ahead, while a low score means they are impulsive, messy, or easily distracted.
	"Extraversion" : 0.7, #•  A high score means they are outgoing, talkative, and bold, while a low score (introversion) means they are quiet, reserved, and prefer being alone.
	"Agreeableness" : 0.5, #A high score means they are trusting, helpful, and empathetic, while a low score means they are skeptical, competitive, or blunt.
	"Neuroticism" : 0.3 #•  A high score means they worry easily and react strongly to danger, while a low score means they stay calm, confident, and relaxed under pressure.

	
}
@export var schedule : Dictionary[float, String]= {
	7.0: "Breakfast",
	8.0 : "Working",
	13.0 : "Lunch",
	16.0 : "Working"
}
@export var hobbies: Array[String] = ["rugby", "exercise"]
@export var location : Dictionary[String, Marker2D]= {
	
}

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

@export var energy_decay_per_minute := 0.07
@export var social_decay_per_minute := 0.1
@export var hunger_decay_per_minute := 0.13


func _ready() -> void:
	# ...keep your existing _ready code here...
	add_to_group("npc")
	GameTime.minute_changed.connect(_decay_stats)


func _decay_stats(_hour: int, _minute: int) -> void:
	energy = clampf(energy - energy_decay_per_minute, 0.0, 100.0)
	social_energy = clampf(social_energy - social_decay_per_minute, 0.0, 100.0)
	hunger = clampf(hunger - hunger_decay_per_minute, 0.0, 100.0)
