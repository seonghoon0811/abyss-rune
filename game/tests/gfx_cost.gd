extends SceneTree
## 그래픽 단계마다 무엇이 무거운지(g1.3.196, 내장 그래픽 UHD 630에서 21fps): 한 자리에 서서 켜고 끄며 한 프레임 시간을 잰다.
## 소프트웨어 그리기라 절대값은 뜻이 없고 '몇 %가 줄었나'만 본다. 화소를 칠하는 비용의 비율은 내장 그래픽과 닮았다.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path game \
##     --rendering-driver vulkan --resolution 1280x720 -s res://tests/gfx_cost.gd -- --class=berserker --at=20,-10 --set=a,b --shot=/tmp/x

var _main: Node
var _shot := ""


func _initialize() -> void:
	_run.call_deferred()


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return def


func _run() -> void:
	WorldView.prewarm = false
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while _main.get("view") == null:
		await process_frame
	var wv: WorldView = _main.get("view")
	wv.graphics.level = int(_arg("level", "0"))
	while not bool(_main.get("playing")):
		await process_frame
	wv.apply_graphics()
	var w: World = _main.get("world")
	var at := _arg("at", "20,-10").split(",")
	var to := Vector2(float(at[0]), float(at[1])) if at.size() == 2 else Vector2.ZERO
	if at.size() == 1 and not wv.map_view.npcs.is_empty():   # --at=npc0 = 첫 사람 곁
		var cm := wv.map_view.npcs[int(_arg("at", "npc0").substr(3))]
		to = Vector2(cm.global_position.x + 1.6, cm.global_position.z + 1.6)
	w.player.place(w.nav.nearest_walkable(to, 20.0))
	w.auto_on = false
	w.player.hp_max = 1e7
	w.player.hp = 1e7
	var n_foe := int(_arg("foes", "0"))
	var kinds := {}
	for e: Enemy in w.enemies:   # 종류를 섞어 둘레에 세운다(걷는 모습·그림자 보기)
		if n_foe <= 0:
			break
		if int(kinds.get(e.kind, 0)) >= 2 or e.rank != "normal":
			continue
		kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
		e.pos = w.nav.nearest_walkable(w.player.pos + Vector2.from_angle(n_foe * 1.1) * (2.6 + n_foe % 3), 5.0)
		e.prev_pos = e.pos
		e.home = e.pos
		e.hp_max = 1e7
		e.hp = 1e7
		n_foe -= 1
	_shot = _arg("shot", "")
	if n_foe < int(_arg("foes", "0")) and _arg("burst", "") != "":   # --burst=30: 30프레임을 한 장씩(맞는 동작·걸음 보기)
		for i in int(_arg("burst", "30")):
			if i % 9 == 4:
				for e: Enemy in w.enemies:
					if e.hp_max > 1e6 and (e.id + i / 9) % 2 == 0:
						w.hit_enemy(e, 1.0, 0.6, (e.pos - w.player.pos).normalized(), "slash", &"slash")
			await process_frame
			root.get_texture().get_image().save_jpg("%s_b%02d.jpg" % [_shot, i], 0.9)
	for i in 20:
		await process_frame
	var base := await _measure("그대로")
	for v: String in _arg("set", "scale5,noshadow,nolights,noglow,nofog,nodecal,nocover,noprops,noground,noenemy").split(","):
		var undo := _apply(v, wv)
		if not undo.is_valid():
			print("모르는 것: ", v)
			continue
		var t := await _measure(v)
		undo.call()
		var after := await _measure("그대로")   # 다른 일로 느려진 몫을 거르려 앞뒤 '그대로'의 평균과 견준다
		print("   → %s: %+.0f%%" % [v, (t / ((base + after) * 0.5) - 1.0) * 100.0])
		base = after
	quit(0)


func _measure(name: String) -> float:
	for i in 3:
		await process_frame
	var ts: Array[float] = []
	for i in int(_arg("n", "7")):
		var t0 := Time.get_ticks_usec()
		await process_frame
		ts.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	ts.sort()
	print("%s · 가운데 %.0f ms · 가장 빠름 %.0f · 그리기 %d · 삼각형 %dK · %s" % [name, ts[ts.size() / 2], ts[0],
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		(_main.get("view") as WorldView).graphics.info(root)])
	if _shot != "":
		root.get_texture().get_image().save_jpg("%s_%s.jpg" % [_shot, name], 0.92)
	return ts[0]


func _hide(cls: String, keep: Callable) -> Callable:
	var hid: Array[Node3D] = []
	for n: Node in root.find_children("*", cls, true, false):
		if (n as Node3D).visible and keep.call(n):
			(n as Node3D).visible = false
			hid.append(n)
	return func() -> void:
		for n in hid:
			if is_instance_valid(n):
				n.visible = true


## 바꾸고, 되돌리는 함수를 준다.
func _apply(v: String, wv: WorldView) -> Callable:
	var env: Environment = wv.get("_env")
	var sun: DirectionalLight3D = wv.get("_sky_light")
	var mv: Node = wv.map_view
	if v.begins_with("scale"):
		var old := root.scaling_3d_scale
		root.scaling_3d_scale = float(v.substr(5)) / 10.0
		return func() -> void: root.scaling_3d_scale = old
	if v.begins_with("bias"):
		var old := sun.shadow_normal_bias
		sun.shadow_normal_bias = float(v.substr(4)) / 10.0
		return func() -> void: sun.shadow_normal_bias = old
	match v:
		"noblob":
			return _hide("MultiMeshInstance3D", func(n: Node) -> bool: return n is ContactShadows)
		"nolantern":
			var lan: OmniLight3D = wv.get("_lantern")
			lan.visible = false
			return func() -> void: lan.visible = true
		"bilinear":
			root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			return func() -> void: root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		"noshadow":
			sun.shadow_enabled = false
			return func() -> void: sun.shadow_enabled = true
		"noglow":
			env.glow_enabled = false
			return func() -> void: env.glow_enabled = true
		"nofog":
			env.fog_enabled = false
			return func() -> void: env.fog_enabled = true
		"nosky":
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			return func() -> void: env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		"nolights":
			return _hide("OmniLight3D", func(_n: Node) -> bool: return true)
		"nodecal":
			return _hide("Decal", func(_n: Node) -> bool: return true)
		"noprops":
			return _hide("MultiMeshInstance3D", func(_n: Node) -> bool: return true)
		"noground":
			return _hide("MeshInstance3D", func(n: Node) -> bool: return mv.is_ancestor_of(n))
		"noparticle":
			return _hide("CPUParticles3D", func(_n: Node) -> bool: return true)
		"noui":
			var hid: Array[CanvasLayer] = []
			for n: Node in root.find_children("*", "CanvasLayer", true, false):
				if (n as CanvasLayer).visible:
					(n as CanvasLayer).visible = false
					hid.append(n)
			return func() -> void:
				for n in hid:
					n.visible = true
		"all":
			(mv as Node3D).visible = false
			return func() -> void: (mv as Node3D).visible = true
	return Callable()
