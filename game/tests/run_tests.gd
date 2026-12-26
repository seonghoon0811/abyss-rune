extends SceneTree
## 단위 시험 실행기. tests/unit/test_*.gd의 test_* 함수를 모두 돌리고,
## 하나라도 실패하면 종료 코드 1(자동 배포가 멈춘다).
##   godot --headless --path game -s res://tests/run_tests.gd
##   godot --headless --path game -s res://tests/run_tests.gd -- --only=test_core --verbose

const UNIT_DIR := "res://tests/unit"
const WATCHDOG_SEC := 900.0


func _initialize() -> void:
	GameData.wip_force = true   # 연출 전 기술(wip)도 규칙 시험은 돈다. 뺀 판은 test_wip.gd가 따로 본다
	# 시험 함수 안에서 실행 오류가 나면 그 함수만 멈추지만, 실행기 자체가 멈추면 영원히 기다리게 된다.
	# → 감시 타이머로 끝낸다(종료 코드 2).
	create_timer(WATCHDOG_SEC).timeout.connect(func() -> void:
		printerr("시험 시간 초과(%d초) — 실행기가 멈춤" % WATCHDOG_SEC)
		quit(2))
	_run.call_deferred()


func _run() -> void:
	World.spawn_default = false   # 이동·지도 시험은 몹 없이(전투 시험은 test_combat이 직접 놓는다)
	World.track_made = true
	World.auto_default = false    # 자동 스킬은 test_auto_skills가 켜서 본다(다른 전투 시험의 피해 계산이 섞이지 않게)
	var only := ""
	var fn := ""   # 그 이름으로 시작하는 시험 함수만(실패한 것만 다시 돌릴 때)
	var verbose := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7)
		elif arg.begins_with("--fn="):
			fn = arg.substr(5)
		elif arg == "--verbose":
			verbose = true

	var files := _test_files()
	var total_checks := 0
	var total_tests := 0
	var all_failures: PackedStringArray = []
	var started := Time.get_ticks_msec()
	var trap := ErrorTrap.new()
	OS.add_logger(trap)

	for path in files:
		if only != "" and not path.get_file().begins_with(only):
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			all_failures.append("%s: 불러오기 실패(문법 오류?)" % path)
			continue
		# 앞 파일이 바꾼 처음 값이 다음 파일로 새지 않게(새 캐릭터 시험이 기술을 잠가 두면 기술 시험이 헛돈다)
		Growth.open_all_default = true
		World.spawn_default = false
		World.auto_default = false
		var suite: TestCase = script.new()
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_") or (fn != "" and not name.begins_with(fn)):
				continue
			total_tests += 1
			suite.begin("%s.%s" % [path.get_file().get_basename(), name])
			if verbose:
				print("  · ", name)
			trap.take()
			suite.call(name)
			for broke in trap.take():
				all_failures.append("%s.%s: 도중에 끊김 — %s" % [path.get_file().get_basename(), name, broke])
			World.release_made()   # 시험 함수 하나가 끝날 때마다 그 안에서 지은 세계를 놓는다(파일 하나에 6GB까지 쌓였다)
		total_checks += suite.checks
		all_failures.append_array(suite.failures)
		NavGrid._cache.clear()   # 지도마다 60~140MB — 다음 파일은 제 지도를 다시 굽는다
		if verbose:
			print("  메모리 %d MB · %s" % [OS.get_static_memory_usage() / 1048576, path.get_file()])

	OS.remove_logger(trap)
	var ms := Time.get_ticks_msec() - started
	for f in all_failures:
		printerr("실패  " + f)
	print("시험 %d개 · 확인 %d번 · 실패 %d · %d ms" % [total_tests, total_checks, all_failures.size(), ms])
	quit(1 if (all_failures.size() > 0 or total_tests == 0) else 0)


func _test_files() -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := DirAccess.open(UNIT_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		# 내보낸 게임에서는 .gd가 .gdc/.remap일 수 있어 원본 이름으로 맞춘다.
		var file := f.trim_suffix(".remap")
		if file.begins_with("test_") and file.ends_with(".gd"):
			out.append(UNIT_DIR.path_join(file))
	out.sort()
	return out
