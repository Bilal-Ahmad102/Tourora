extends SceneTree

## Dev-only capture tool for QA evidence. Loads a map, sets the time of day and weather, optionally
## places a free camera, measures the frame rate, saves one PNG and quits. Not part of the game.
##
## Run windowed (never --headless, which skips rendering):
##   <godot> --path . --resolution 1280x720 -s res://tools/capture/capture.gd -- \
##     scene=res://Scenes/deosai.tscn out=production/qa/evidence/x.png time=19.2 weather=storm \
##     cam=-498,4.5,940 look=-400,2.7,700 warmup=240 measure=240
##
## time: hour 0-24 (time stays frozen there). weather: a WeatherManager preset name.
## cam/look: world positions; the player is moved under the camera so grass fills in around it.
## warmup: frames before measuring (lets weather, grass patches and shaders settle).
## measure: frames averaged for the FPS line printed before saving.
## hide: comma-separated node names to remove before measuring. shadows=off: no sun shadows.

var args := {}
var scene: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	# vsync=on keeps vsync, as the game runs; the default turns it off for steady measurements
	if args.get("vsync", "off") == "off":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	scene = (load(args.get("scene", "res://Scenes/deosai.tscn")) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var tod := scene.find_child("TimeOfDay", true, false)
	if tod and args.has("time"):
		tod.current_time = float(args["time"])
		tod.pause()
	var weather := scene.find_child("WeatherManager", true, false)
	if weather and args.has("weather"):
		weather.set_weather(args["weather"], 0.0)
	if args.has("cam"):
		_place_camera(_vec(args["cam"]), _vec(args.get("look", "0,0,0")))
	# hide=Grass,Rocks removes those nodes, to measure what each one costs
	for node_name in args.get("hide", "").split(",", false):
		var n := scene.find_child(node_name, true, false)
		if n:
			n.queue_free()
		else:
			print("CAPTURE hide: no node named ", node_name)
	# shadows=off turns off the sun's shadows, to measure their cost
	if args.get("shadows", "on") == "off":
		var sun := scene.find_child("SunLight", true, false) as DirectionalLight3D
		if sun:
			sun.shadow_enabled = false
	# scale3d=0.5 renders the 3D at half resolution: if fps scales with it, the cost is per pixel
	if args.has("scale3d"):
		root.scaling_3d_scale = float(args["scale3d"])
	# aniso=4 sets the anisotropic filtering level (0-4 = off, 2x, 4x, 8x, 16x), to measure its cost
	if args.has("aniso"):
		root.anisotropic_filtering_level = int(args["aniso"]) as Viewport.AnisotropicFiltering

	for i in int(args.get("warmup", "240")):
		await process_frame
	var frames := int(args.get("measure", "240"))
	var start := Time.get_ticks_usec()
	for i in frames:
		await process_frame
	var ms := (Time.get_ticks_usec() - start) / 1000.0 / frames
	print("CAPTURE frame_ms=%.2f fps=%.1f" % [ms, 1000.0 / ms])

	await RenderingServer.frame_post_draw
	var out: String = args.get("out", "capture.png")
	var err := root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://" + out))
	print("CAPTURE saved=%s err=%d" % [out, err])
	quit()


func _place_camera(pos: Vector3, look: Vector3) -> void:
	var player := scene.find_child("Player", true, false) as Node3D
	if player:
		player.global_position = Vector3(pos.x, pos.y + 2.0, pos.z)
		player.visible = false
	var cam := Camera3D.new()
	cam.far = 20000.0
	scene.add_child(cam)
	cam.look_at_from_position(pos, look)
	cam.make_current()


func _vec(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
