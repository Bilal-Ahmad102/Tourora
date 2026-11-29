extends SceneTree

## Movement checks for QA. Run windowed (animations drive root motion):
##   <godot> --path . -s res://tools/capture/move_check.gd -- scene=res://Scenes/deosai.tscn
## Default: holds "move_forward" and reports the angle between where the player went and where
## the camera faces. mode=fly: flies forward fast for 4 s and reports average and worst frame time,
## to catch stutter from grass patches filling in. run=1 holds run too; vsync=on keeps vsync.

var args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	if args.get("vsync", "off") == "off":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var scene := (load(args.get("scene", "res://Scenes/deosai.tscn")) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	_run.call_deferred(scene)


func _run(scene: Node) -> void:
	for i in 240:
		await physics_frame
	var player := scene.find_child("Player", true, false) as CharacterBody3D
	var camera := player.get_node("Cam_pivot/SpringArm3D/Camera3D") as Camera3D
	if args.get("mode", "") == "fly":
		player.set_flying(true)
		player.fly_speed = float(args.get("speed", "15"))
		Input.action_press("move_forward")
		Input.action_press("run")
		var worst := 0.0
		var total := 0.0
		var frames := 0
		var start := player.global_position
		var t0 := Time.get_ticks_usec()
		var last := t0
		while Time.get_ticks_usec() - t0 < 4000000:
			await process_frame
			var now := Time.get_ticks_usec()
			var ms := (now - last) / 1000.0
			last = now
			worst = maxf(worst, ms)
			total += ms
			frames += 1
		print("MOVECHECK fly %.0fm avg=%.2fms worst=%.2fms" % [(player.global_position - start).length(), total / frames, worst])
		quit()
		return
	var forward := -camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var start := player.global_position
	if args.get("run", "") == "1":
		Input.action_press("run")
	Input.action_press("move_forward")
	for i in 120:
		await physics_frame
		if args.has("debug") and i % 20 == 0:
			var tree := player.get_node("AnimationTree") as AnimationTree
			print("DBG f=%d state=%s vel=%.2f pos=%s" % [i, tree.get("parameters/Transition/current_state"), Vector2(player.velocity.x, player.velocity.z).length(), player.global_position])
	Input.action_release("move_forward")
	var moved := player.global_position - start
	moved.y = 0.0
	var angle := rad_to_deg(forward.angle_to(moved.normalized())) if moved.length() > 0.01 else -1.0
	print("MOVECHECK moved=%.2fm angle_from_camera=%.1fdeg" % [moved.length(), angle])
	quit()
