extends LimboHSM


@onready var idle: LimboState = $Idle
@onready var walk: LimboState = $walk
@onready var run: LimboState = $run

func _ready() -> void:
	add_transitions()
	initial_state = idle
	initialize(get_parent())
	set_active(true)


func add_transitions() -> void:
	add_transition(idle,walk,&"to_walk")
	add_transition(walk,idle,&"to_idle")
	add_transition(idle,run,&"to_run")
	add_transition(walk,run,&"to_run")
	add_transition(run,walk,&"to_walk")
	add_transition(run,idle,&"to_idle")
