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
## size: WxH offscreen render size, e.g. 1920x1080 (the window size is otherwise up to the window manager).
## player: x,y,z to move the player to, keeping its camera.
## locale: UI language (en, fr, es, ja). call: Node:method[:arg] calls to run first, separated by ";", e.g. weather_wheel:open.

var args := {}
var scene: Node
## What gets saved: the window, or an offscreen viewport when size= is given
var target: Viewport


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	# vsync=on keeps vsync, as the game runs; the default turns it off for steady measurements
	if args.get("vsync", "off") == "off":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# locale=ja picks that language in Settings (not saved), so menus show it as chosen
	if args.has("locale"):
		var settings := root.get_node_or_null("Settings")
		if settings:
			settings.language = args["locale"]
		TranslationServer.set_locale(args["locale"])
	scene = (load(args.get("scene", "res://Scenes/deosai.tscn")) as PackedScene).instantiate()
	target = root
	# size=1920x1080 renders offscreen at that size, for when the window manager resizes the window.
	# The UI is laid out at the project's 1152x648 base and stretched, as canvas_items does in the game.
	if args.has("size"):
		var wh: PackedStringArray = args["size"].split("x")
		var vp := SubViewport.new()
		vp.size = Vector2i(int(wh[0]), int(wh[1]))
		vp.size_2d_override = Vector2i(1152, 648)
		vp.size_2d_override_stretch = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_2X
		root.add_child(vp)
		target = vp
	target.add_child(scene)
	if target == root:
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
	# player=x,y,z moves the player there and keeps the game's own camera, e.g. to stand in a POI area
	if args.has("player"):
		var player := scene.find_child("Player", true, false) as Node3D
		if player:
			player.global_position = _vec(args["player"])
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

	# call=_open_settings or Node:method or Node:method:arg, separated by ";", to open a menu or panel.
	# Node is a node name or a script file name (weather_wheel), for nodes made in code; none = scene root.
	for c in args.get("call", "").split(";", false):
		var parts: PackedStringArray = c.split(":")
		var node: Node = scene if parts.size() == 1 else _find(parts[0])
		if node == null:
			print("CAPTURE call: no node named ", parts[0])
		elif parts.size() == 3:
			node.call(parts[1], str_to_var(parts[2]))
		else:
			node.call(parts[-1])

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
	var err := target.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://" + out))
	print("CAPTURE saved=%s err=%d" % [out, err])
	quit()


func _find(node_name: String) -> Node:
	var found := scene.find_child(node_name, true, false)
	if found:
		return found
	for n in scene.find_children("*", "", true, false):
		var script: Script = n.get_script()
		if script and script.resource_path.get_file().get_basename() == node_name:
			return n
	return null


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
