extends SceneTree

## Audio check for QA: moves a camera to a stream, a lake shore and open plain, waits for the
## ambient layers to fade, and prints the running-water layer's level at each.
##   <godot> --path . -s res://tools/capture/audio_check.gd -- scene=res://Scenes/deosai.tscn

var args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var scene := (load(args.get("scene", "res://Scenes/deosai.tscn")) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	_run.call_deferred(scene)


func _run(scene: Node) -> void:
	for i in 60:
		await process_frame
	var audio := scene.find_child("AmbientAudio", true, false)
	var terrain := scene.find_child("Terrain", true, false)
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.make_current()
	var spots := {"plain": Vector2(725, -153), "stream": Vector2(-498, 940)}
	if terrain:
		# Lake shore: walk west from the spawn until the ground is within 3 m of water
		for step in 400:
			var x := 725.0 - step * 5.0
			if terrain.ground_at(x, -153).b < 3.0:
				spots["lake shore"] = Vector2(x, -153)
				break
	for spot in spots:
		var p: Vector2 = spots[spot]
		var y: float = terrain.height_at(p.x, p.y) + 1.8 if terrain else 2.0
		cam.global_position = Vector3(p.x, y, p.y)
		for i in 360:
			await process_frame
		var water_d: float = terrain.ground_at(p.x, p.y).b if terrain else -1.0
		print("AUDIOCHECK %s water_dist=%.1fm level=%.2f" % [spot, water_d, audio.levels["water"]])
		var active := []
		for layer in audio.levels:
			if audio.levels[layer] > 0.01:
				active.append("%s=%.2f" % [layer, audio.levels[layer]])
		print("AUDIOCHECK %s layers: %s" % [spot, ", ".join(active)])
	quit()
