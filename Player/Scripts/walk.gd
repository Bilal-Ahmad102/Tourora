extends LimboState

@export var animation_tree: AnimationTree


func _enter() -> void:
	animation_tree.set("parameters/Transition/transition_request", "walk")
