extends SceneTree
## 그리기 비용 측정: 정해진 자리에서 프레임 시간(ms)을 잰다. 소프트웨어 렌더(xvfb)라 절대값보다
## 바꾸기 전후 비교에 쓴다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 -s res://tests/perf.gd

const MAIN_SCENE := "res://src/app/main.tscn"
const SPOTS := [Vector2(-10, -10), Vector2(14, -8), Vector2(40, -24), Vector2(66, -18), Vector2(90, -52), Vector2(146, -94)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.contains("noocc"):
			EnvKit.occlusion = false   # 지도를 짓기 전에 꺼야 가림 처리 재질이 안 쓰인다
		if arg.contains("noprops"):
			MapView.dressing = false
		if arg.contains("noedges"):
			MapView.edges = false
		if arg.contains("noscatter"):
			MapView.scatter = false
		if arg.contains("nodark"):
			MapView.darkness = false
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	main.set("auto_graphics", false)
	root.add_child(main)
	while not bool(main.get("playing")):
		await process_frame
	await _frames(10)
	var world: World = main.get("world")
	var mode := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			mode = arg.substr(7)
	for lv in 3:
		if mode.contains("lvl%d" % lv):
			var wv: WorldView = main.get("view")
			wv.graphics.level = lv
			wv.apply_graphics()
	if mode.contains("novignette"):
		for n in root.find_children("*", "CanvasLayer", true, false):
			if (n as CanvasLayer).layer == -1:
				(n as CanvasLayer).visible = false
	if mode.contains("nolights"):
		for n in root.find_children("*", "OmniLight3D", true, false):
			(n as OmniLight3D).visible = false
	if mode.contains("noshadow"):
		for n in root.find_children("*", "DirectionalLight3D", true, false):
			(n as DirectionalLight3D).shadow_enabled = false
	if mode.contains("ortho"):
		for n in root.find_children("*", "DirectionalLight3D", true, false):
			(n as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			(n as DirectionalLight3D).directional_shadow_max_distance = 40.0
	if mode.contains("split2"):
		for n in root.find_children("*", "DirectionalLight3D", true, false):
			(n as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			(n as DirectionalLight3D).directional_shadow_max_distance = 45.0
	if mode.contains("plainground"):
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.3, 0.28, 0.25)
		for n in root.find_children("*", "MeshInstance3D", true, false):
			if (n as MeshInstance3D).material_override is ShaderMaterial:
				(n as MeshInstance3D).material_override = pm
	if mode.contains("nomodels"):
		for n in root.find_children("*", "MultiMeshInstance3D", true, false):
			(n as Node3D).visible = false
	if mode.contains("novoid"):
		for n in root.find_children("*", "MeshInstance3D", true, false):
			if (n as MeshInstance3D).mesh is PlaneMesh:
				(n as MeshInstance3D).visible = false
	if mode.contains("fxaa"):
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	if mode.contains("nomsaa"):
		root.msaa_3d = Viewport.MSAA_DISABLED
	if mode.contains("noglow"):
		for n in root.find_children("*", "WorldEnvironment", true, false):
			(n as WorldEnvironment).environment.glow_enabled = false
	if mode.contains("nofog"):
		for n in root.find_children("*", "WorldEnvironment", true, false):
			(n as WorldEnvironment).environment.fog_enabled = false
	if mode.contains("noreflect"):
		for n in root.find_children("*", "WorldEnvironment", true, false):
			var env := (n as WorldEnvironment).environment
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			env.background_mode = Environment.BG_COLOR
			env.sky = null
	if mode.contains("sky32"):
		for n in root.find_children("*", "WorldEnvironment", true, false):
			var sk := (n as WorldEnvironment).environment.sky
			if sk != null:
				sk.radiance_size = Sky.RADIANCE_SIZE_32
				sk.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	if mode.contains("bgrefl"):
		for n in root.find_children("*", "WorldEnvironment", true, false):
			var env2 := (n as WorldEnvironment).environment
			env2.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	if mode.contains("nofire"):
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var sm := mi.material_override as ShaderMaterial
			if sm != null and sm.shader != null and sm.shader.resource_path.contains("fire"):
				mi.visible = false
	if mode.contains("nospring"):
		for n in root.find_children("*", "SkeletonModifier3D", true, false):
			(n as SkeletonModifier3D).active = false
	print("mode=", mode)
	var total := 0.0
	var spots: Array = SPOTS
	if mode.contains("camp"):
		spots = [SPOTS[0]]   # 시작 화면(야영지)만
	for p: Vector2 in spots:
		world.player.place(p)
		await _frames(5)
		var t0 := Time.get_ticks_usec()
		await _frames(30)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 30.0
		total += ms
		var hud: Hud = main.get("hud")
		print("자리 %s  %.1f ms/프레임  우리 스크립트 %.1f · 그리기 준비 %.1f · GPU %.1f ms" % [p, ms, hud.cpu_ms, hud.draw_ms, hud.gpu_ms])
		print("    그리기 호출 %d  그린 물체 %d  삼각형 %dk  스크립트 %.1f ms  물리 %.1f ms" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	print("평균 %.1f ms" % (total / spots.size()))
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
