extends SceneTree
## 단위 시험 실행기. tests/unit/test_*.gd의 test_* 함수를 모두 돌리고,
## 하나라도 실패하면 종료 코드 1(자동 배포가 멈춘다).
##   godot --headless --path game -s res://tests/run_tests.gd
##   godot --headless --path game -s res://tests/run_tests.gd -- --only=test_clock

const UNIT_DIR := "res://tests/unit"


func _initialize() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7)

	var files := _test_files()
	var total_checks := 0
	var total_tests := 0
	var all_failures: PackedStringArray = []
	var started := Time.get_ticks_msec()

	for path in files:
		if only != "" and not path.get_file().begins_with(only):
			continue
		var script: GDScript = load(path)
		if script == null:
			all_failures.append("%s: 불러오기 실패(문법 오류?)" % path)
			continue
		var suite: TestCase = script.new()
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			total_tests += 1
			suite.begin("%s.%s" % [path.get_file().get_basename(), name])
			suite.call(name)
		total_checks += suite.checks
		all_failures.append_array(suite.failures)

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
