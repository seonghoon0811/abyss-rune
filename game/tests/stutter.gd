extends SceneTree
## 끊김 측정: 실제 게임을 띄워 들판을 걸어 다니고 던전에 들어가며 프레임마다 걸린 시간을 잰다.
## 평소 프레임보다 훨씬 긴 프레임(튐)이 몇 번, 얼마나 길게 나오는지 본다. 셰이더 첫 컴파일·지도 짓기 같은
## "한 번에 몰리는 일"을 찾는 용도라 해상도를 낮춰 기본 프레임 시간을 줄이고 잰다.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 \
##     --resolution 640x360 -s res://tests/stutter.gd

const MAIN_SCENE := "res://src/app/main.tscn"
const ROUTE := [Vector2(40, -26), Vector2(70, -40), Vector2(90, -62), Vector2(120, -80), Vector2(146, -94)]

var _main: Node
var _cmd := PlayerCmd.new()
var _times: Array[float] = []
var _labels: Array[String] = []
var _label := ""
var _last := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t_load := Time.get_ticks_usec()
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.set("auto_graphics", false)
	root.add_child(_main)
	while not bool(_main.get("playing")):
		await process_frame
	print("시작 준비 %.0f ms · 미리 그린 조합 %d" % [float(Time.get_ticks_usec() - t_load) / 1000.0,
		(_main.get("view") as WorldView).warm_count])
	var router: InputRouter = _main.get("router")
	router.override_cmd = _cmd
	_last = Time.get_ticks_usec()
	process_frame.connect(_tick)
	_label = "시작"
	await _frames(20)
	var world: World = _main.get("world")
	for p: Vector2 in ROUTE:
		_label = "걷기 %s" % p
		_cmd.cursor = p
		_cmd.move_pressed = true
		await _frames(2)
		_cmd.move_pressed = false
		var guard := 0
		while world.player.pos.distance_to(p) > 1.5 and guard < 900:
			await process_frame
			guard += 1
	_label = "던전 불러오기"
	world.load_map("dungeon_01")
	await _frames(3)
	while not bool(_main.get("playing")):   # 처음 들어가는 지도는 불러오는 화면 뒤에서 짓는다(g1.1.10)
		await process_frame
	_label = "던전 들어감"
	await _frames(3)
	_label = "던전 걷기"
	var first := world.map.spawn
	for a in world.map.areas:
		if a.id.begins_with("r1_"):
			first = a.bbox.get_center()
			break
	_cmd.cursor = first
	_cmd.move_pressed = true
	await _frames(2)
	_cmd.move_pressed = false
	await _frames(150)
	process_frame.disconnect(_tick)
	_report()
	quit(0)


func _tick() -> void:
	var now := Time.get_ticks_usec()
	_times.append(float(now - _last) / 1000.0)
	_labels.append(_label)
	_last = now


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _report() -> void:
	var sorted := _times.duplicate()
	sorted.sort()
	var med: float = sorted[sorted.size() / 2]
	var p95: float = sorted[int(sorted.size() * 0.95)]
	print("프레임 %d개 · 가운데 %.1f ms · 95%% %.1f ms · 최대 %.1f ms" % [_times.size(), med, p95, sorted[-1]])
	var spikes := 0
	for i in _times.size():
		if _labels[i] == "던전 불러오기":
			continue   # 불러오는 화면이 가린 동안은 멈춰도 보이지 않는다
		if _times[i] > maxf(med * 2.5, med + 40.0):
			spikes += 1
			print("  튐 %6.1f ms  (%s, %d번째)" % [_times[i], _labels[i], i])
	print("튐 %d번" % spikes)
