extends TestCase
## 곱하기 섞기(blend_mul)는 가벼운 그래픽(호환 그리기)에서 판 전체가 검은 네모로 나온다(12-20 불 그림자, 12-22 발밑 그림자에서 두 번 겪음).


func test_no_multiply_blend() -> void:
	var bad: PackedStringArray = []
	_scan("res://src", bad)
	check(bad.is_empty(), "blend_mul을 쓰는 셰이더 없음 %s" % ", ".join(bad))


func _scan(dir: String, bad: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader") or f.ends_with(".gdshaderinc"):
			for line in FileAccess.get_file_as_string(dir + "/" + f).split("\n"):
				if line.strip_edges().begins_with("render_mode") and line.contains("blend_mul"):
					bad.append(f)
	for d in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + d, bad)
