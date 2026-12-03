extends CharacterBody2D

const SPEED = 100.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var last_direction := "down"

const ACTIONS := {
	"ui_left": Vector2.LEFT,
	"ui_right": Vector2.RIGHT,
	"ui_up": Vector2.UP,
	"ui_down": Vector2.DOWN,
}
var held_actions: Array[String] = []

func _get_direction() -> Vector2:
	# add newly pressed keys to the end of the list
	for action in ACTIONS:
		if Input.is_action_just_pressed(action):
			held_actions.append(action)

	# drop keys that are no longer held
	held_actions = held_actions.filter(func(a): return Input.is_action_pressed(a))

	if held_actions.is_empty():
		return Vector2.ZERO
	return ACTIONS[held_actions.back()]  # most recent key wins


func _physics_process(delta: float) -> void:
	var direction := _get_direction()

	if direction != Vector2.ZERO:
		velocity = direction * SPEED
		_play_walk(direction)
	else:
		velocity = Vector2.ZERO
		_play_idle()

	move_and_slide()
const DIR_NAMES := {
	Vector2.LEFT: "left",
	Vector2.RIGHT: "right",
	Vector2.UP: "up",
	Vector2.DOWN: "down",
}

func _play_walk(direction: Vector2) -> void:
	last_direction = DIR_NAMES[direction]
	anim.play("walk_" + last_direction)


func _play_idle() -> void:
	var idle_name := "idle_" + last_direction
	if anim.sprite_frames.has_animation(idle_name):
		anim.play(idle_name)
	else:
		anim.play("idle")
