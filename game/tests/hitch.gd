extends SceneTree
## 끊김 찾기(g1.3.178): 실제 게임을 띄워 들판·던전을 돌며 싸우고, 유난히 긴 프레임마다 무엇을 했는지(HitchLog) 센다.
## 소프트웨어 그리기라 프레임 길이는 PC와 다르다 → 보는 것은 '규칙·화면 스크립트에서 튄 시간'과 '싸우는 중 새로 컴파일한 셰이더 수'.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 640x360x24" godot --path game \
##     --rendering-driver vulkan --resolution 320x180 --fixed-fps 30 -s res://tests/hitch.gd -- --class=berserker --frames=1500 --level=0 --map=field_01

var _main: Node
var _cmd := PlayerCmd.new()
var _tot: Dictionary = {}      ## 일 → [합 us, 최대 us, 튄 횟수(8ms↑)]
var _pipes0 := PackedInt64Array()
var _pipe_events: Array[String] = []
var _n := 0
var _spikes: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return def


func _run() -> void:
	_main = (load("res://src/app/main.tscn") as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while _main.get("view") == null:
		await process_frame
	var view: WorldView = _main.get("view")
	view.graphics.level = int(_arg("level", "0"))
	view.apply_graphics()
	while not bool(_main.get("playing")):
		await process_frame
	print("창 %s" % DisplayServer.window_get_size())
	print("미리 그린 조합 %d · 셰이더 %s" % [view.warm_count, _pipes()])
	(_main.get("router") as InputRouter).override_cmd = _cmd
	var world: World = _main.get("world")
	var frames := int(_arg("frames", "1500"))
	for m: String in _arg("map", "field_01").split(","):
		if world.map.id != m:
			world.load_map(m)
			for i in 3:
				await process_frame
			while not bool(_main.get("playing")):
				await process_frame
			print("지도 %s · 셰이더 %s" % [m, _pipes()])
		await _tour(world, frames)
	_report()
	quit(0)


## 무리에서 무리로 옮겨 다니며(가까운 곳부터) 스킬·평타로 싸운다. 죽지 않게 체력을 채운다.
func _tour(world: World, frames: int) -> void:
	_pipes0 = _raw()
	var goal: Enemy = null
	var keys: Array[StringName] = [&"skill_q", &"skill_w", &"skill_e", &"skill_r", &"ult"]
	var stay := 0
	for i in frames:
		var pl := world.player
		pl.hp = pl.hp_max
		if goal == null or not goal.targetable() or stay > 260:
			goal = null
			stay = 0
			var best := INF
			for e: Enemy in world.enemies:
				var d := e.pos.distance_to(pl.pos)
				if e.targetable() and d < best:
					best = d
					goal = e
			if goal != null and best > 30.0:   # 먼 무리는 걸어가지 않고 곁으로 옮겨 시간을 아낀다
				var at := world.nav.nearest_walkable(goal.pos + Vector2(12, 0), 8.0)
				if at != Vector2.INF:
					pl.place(at)
		if goal != null:
			stay += 1
			_cmd.cursor = goal.pos
			var near := goal.pos.distance_to(pl.pos) < 7.0
			_cmd.target_id = goal.id
			if i % 12 == 0:
				_cmd.attack_pressed = true
			_cmd.attack_held = true
			if near and i % 24 == 6:
				_cmd.presses[keys[(i / 24) % keys.size()]] = true
				for c: StringName in pl.skill_cd:
					pl.skill_cd[c] = 0.0
				pl.rune = pl.rune_max
			if near and i % 90 == 60:
				_cmd.presses[&"dash"] = true
		await process_frame
		_sample(world)


var _stat: Dictionary = {}   ## 이름 → [합, 최대]


func _st(name: String, v: float) -> void:
	var a: Array = _stat.get_or_add(name, [0.0, 0.0])
	a[0] += v
	a[1] = maxf(a[1], v)


func _sample(world: World) -> void:
	_n += 1
	_st("그리기 호출", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	_st("삼각형(만)", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 10000.0)
	_st("비디오 메모리 MB", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)
	_st("질감 MB", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0)
	_st("그물 MB", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0)
	_st("노드", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var vp := root.get_viewport_rid()
	_st("그리기 준비 ms", RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())
	for k: StringName in HitchLog.parts:
		var us := int(HitchLog.parts[k])
		var a: Array = _tot.get_or_add(k, [0, 0, 0])
		a[0] += us
		a[1] = maxi(a[1], us)
		if us > 8000:
			a[2] += 1
			_spikes.append("  %4d %s %.1fms %s %s" % [_n, k, us / 1000.0, HitchLog.counts, world.map.id])
	var now := _raw()
	var fresh := _fresh() if _n > 1 else _fresh().slice(0, 0)
	for i in now.size():
		if now[i] != _pipes0[i]:
			_pipe_events.append("       새로 보인 것: %s" % " / ".join(_fresh_last + fresh))
			_pipe_events.append("  %4d 셰이더 %s → %s · %s · %s" % [_n, _pipes0, now, world.zone_id, world.player.skill_key])
			break
	_pipes0 = now
	_fresh_last = fresh


var _seen_vis: Dictionary = {}
var _fresh_last: Array[String] = []


## 이번 프레임에 처음 보이게 된 그림들(그물·재질 종류마다 한 번) — 어떤 것이 셰이더를 새로 만들게 했는지 찾는다.
func _fresh() -> Array[String]:
	var out: Array[String] = []
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or (g is CPUParticles3D and not (g as CPUParticles3D).emitting):
			continue
		var mats: Array[Material] = []
		if g.material_override != null:
			mats.append(g.material_override)
		elif g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			for i in (g as MeshInstance3D).mesh.get_surface_count():
				mats.append((g as MeshInstance3D).get_active_material(i))
		elif g is CPUParticles3D and (g as CPUParticles3D).mesh != null:
			mats.append((g as CPUParticles3D).mesh.surface_get_material(0))
		if g.material_overlay != null:
			mats.append(g.material_overlay)
		var key := g.get_class()
		for m in mats:
			key += "|" + ("-" if m == null else ((m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else "std%d" % (m as BaseMaterial3D).transparency if m is BaseMaterial3D else m.get_class()))
		key += "|그림자%d" % g.cast_shadow
		if not _seen_vis.has(key):
			_seen_vis[key] = true
			out.append("%s@%s" % [key, g.get_parent().name if g.get_parent().get_script() == null else (g.get_parent().get_script() as Script).resource_path.get_file()])
	return out


func _raw() -> PackedInt64Array:
	var out := PackedInt64Array()
	for k: int in HitchLog.PIPE_KINDS:
		out.append(RenderingServer.get_rendering_info(k as RenderingServer.RenderingInfo))
	return out


func _pipes() -> String:
	return str(_raw())


func _report() -> void:
	print("프레임 %d" % _n)
	for k: StringName in _tot:
		var a: Array = _tot[k]
		print("  %-14s 평균 %.2fms · 최대 %.1fms · 8ms 넘음 %d번" % [k, float(a[0]) / _n / 1000.0, float(a[1]) / 1000.0, a[2]])
	for k: String in _stat:
		print("  [%s] 평균 %.1f · 최대 %.1f" % [k, float(_stat[k][0]) / _n, float(_stat[k][1])])
	print("스크립트 튐 %d번" % _spikes.size())
	for s: String in _spikes.slice(0, 60):
		print(s)
	print("도중 셰이더 새로 만듦 %d프레임" % _pipe_events.size())
	for s: String in _pipe_events.slice(0, 80):
		print(s)
