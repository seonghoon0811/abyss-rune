extends SceneTree
## 구운 동작 묶음(.res)에서 값이 그대로인 열쇠를 걷어 낸다: 내내 같은 값인 줄은 열쇠 하나로, 앞뒤와 같은 가운데 열쇠는 뺀다.
## 굽는 도구가 뼈마다 장마다 열쇠를 찍어, 움직이지 않는 뼈가 묶음의 3/4이었다(boss_moves.res 472만 가운데 363만). 움직임은 똑같다.
##   godot --headless --path game -s res://tools/anim/trim_keys.gd [-- 파일 …]   (파일을 안 주면 아래 묶음 모두, 굽는 도구는 저장 앞에 trim()을 부른다)

const FILES: Array[String] = ["res://assets/characters/boss_moves.res", "res://assets/characters/beast/beast_moves.res",
	"res://assets/characters/hearth_moves.res", "res://assets/characters/lie_moves.res", "res://assets/characters/moves_sns.res",
	"res://assets/characters/moves_greataxe.res", "res://assets/characters/moves_dual_axe.res",
	"res://assets/characters/moves_dual_crossbow.res", "res://assets/characters/moves_heavy_crossbow.res"]


func _initialize() -> void:
	var files: Array[String] = FILES
	if not OS.get_cmdline_user_args().is_empty():
		files.assign(OS.get_cmdline_user_args())
	for f: String in files:
		var lib := ResourceLoader.load(f) as AnimationLibrary
		var cut := trim(lib)
		print(f, " 뺀 열쇠 ", cut, " · 저장 ", error_string(ResourceSaver.save(lib, f, ResourceSaver.FLAG_COMPRESS)))
	quit()


## 뺀 열쇠 수. 사이를 곧게 잇는 줄(위치·회전·크기)만 만진다.
static func trim(lib: AnimationLibrary) -> int:
	var cut := 0
	for nm: StringName in lib.get_animation_list():
		var an := lib.get_animation(nm)
		for t in an.get_track_count():
			var kind := an.track_get_type(t)
			if kind != Animation.TYPE_POSITION_3D and kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_SCALE_3D:
				continue
			if an.track_is_compressed(t) or an.track_get_interpolation_type(t) != Animation.INTERPOLATION_LINEAR:
				continue
			var n := an.track_get_key_count(t)
			var times: Array[float] = []
			var vals: Array = []
			var same := true
			for i in n:
				vals.append(an.track_get_key_value(t, i))
				times.append(an.track_get_key_time(t, i))
				same = same and vals[i] == vals[0]
			var keep: Array[int] = []
			for i in n:
				if i == 0 or (not same and (i == n - 1 or vals[i] != vals[i - 1] or vals[i] != vals[i + 1])):
					keep.append(i)
			if keep.size() == n:
				continue
			cut += n - keep.size()
			for i in range(n - 1, -1, -1):
				an.track_remove_key(t, i)
			for i: int in keep:
				an.track_insert_key(t, times[i], vals[i])
	return cut
