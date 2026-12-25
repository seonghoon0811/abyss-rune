extends SceneTree
## 구운 동작 묶음(.res)에서 값이 그대로인 열쇠를 걷어 낸다: 내내 같은 값인 줄은 열쇠 하나로, 앞뒤와 같은 가운데 열쇠는 뺀다.
## 굽는 도구가 뼈마다 장마다 열쇠를 찍어, 움직이지 않는 뼈가 묶음의 3/4이었다(boss_moves.res 472만 가운데 363만). 움직임은 똑같다.
## 그다음 앞뒤 열쇠를 이은 곧은 줄에서 거의 안 벗어나는 열쇠도 뺀다(thin: 회전 0.07°, 위치 0.6mm — 받기 파일 크기). 회전값은 고른 눈금에 맞춘다(round_keys).
##   godot --headless --path game -s res://tools/anim/trim_keys.gd [-- 파일 …]   (파일을 안 주면 아래 묶음 모두, 굽는 도구는 저장 앞에 trim()을 부른다)

const FILES: Array[String] = ["res://assets/characters/boss_moves.res", "res://assets/characters/beast/beast_moves.res", "res://assets/characters/animals/crow_moves.res",
	"res://assets/characters/hearth_moves.res", "res://assets/characters/lie_moves.res", "res://assets/characters/moves_sns.res",
	"res://assets/characters/moves_greataxe.res", "res://assets/characters/moves_dual_axe.res",
	"res://assets/characters/moves_dual_crossbow.res", "res://assets/characters/moves_heavy_crossbow.res"]

## 엔진의 눌린 꼴로 담는 묶음(받기 파일 크기). 눌린 동작은 열쇠를 고칠 수 없으니, 동작을 고치려면 다시 구울 것.
const PACK: Array[String] = ["res://assets/characters/boss_moves.res", "res://assets/characters/beast/beast_moves.res"]


func _initialize() -> void:
	var files: Array[String] = FILES
	if not OS.get_cmdline_user_args().is_empty():
		files.assign(OS.get_cmdline_user_args())
	for f: String in files:
		var lib := ResourceLoader.load(f) as AnimationLibrary
		var cut := trim(lib) + thin(lib)
		round_keys(lib)
		var kept := pack(lib) if f in PACK else 0
		print(f, " 뺀 열쇠 ", cut, " · 안 누른 동작 ", kept, " · 저장 ", error_string(ResourceSaver.save(lib, f, ResourceSaver.FLAG_COMPRESS)))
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


const THIN_ROT := 0.0012     ## 라디안(0.07°, 팔 길이 끝에서 1mm쯤)
const THIN_POS := 0.0006     ## m
const THIN_SCALE := 0.001
const GRAIN := 1.0 / 16384.0   ## 회전값의 눈금(0.004°). 끝자리 잡음을 없애 저장할 때 잘 눌린다(boss_moves.res 23.3 → 17.4MB)
const THIN_SPAN := 24        ## 한 번에 건너뛰는 열쇠 수의 끝

## 회전값을 GRAIN 눈금에 맞춘다. 눈금이 고정이라 되풀이해도 값이 더 흐르지 않는다.
static func round_keys(lib: AnimationLibrary) -> void:
	for nm: StringName in lib.get_animation_list():
		var an := lib.get_animation(nm)
		for t in an.get_track_count():
			if an.track_get_type(t) != Animation.TYPE_ROTATION_3D or an.track_is_compressed(t):
				continue
			for i in an.track_get_key_count(t):
				var q: Quaternion = an.track_get_key_value(t, i)
				an.track_set_key_value(t, i, Quaternion(snappedf(q.x, GRAIN), snappedf(q.y, GRAIN), snappedf(q.z, GRAIN), snappedf(q.w, GRAIN)))


## 두 열쇠를 곧게 이었을 때 사이 열쇠가 모두 위의 어긋남 안이면 사이를 뺀다.
static func thin(lib: AnimationLibrary) -> int:
	var cut := 0
	for nm: StringName in lib.get_animation_list():
		var an := lib.get_animation(nm)
		for t in an.get_track_count():
			var kind := an.track_get_type(t)
			var n := an.track_get_key_count(t)
			if n < 3 or not kind in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				continue
			if an.track_is_compressed(t) or an.track_get_interpolation_type(t) != Animation.INTERPOLATION_LINEAR:
				continue
			var times: Array[float] = []
			var vals: Array = []
			for i in n:
				times.append(an.track_get_key_time(t, i))
				vals.append(an.track_get_key_value(t, i))
			var keep: Array[int] = [0]
			while keep[-1] < n - 1:
				var s := keep[-1]
				var e := s + 1
				while e + 1 < n and e - s < THIN_SPAN and _straight(kind, times, vals, s, e + 1):
					e += 1
				keep.append(e)
			if keep.size() == n:
				continue
			cut += n - keep.size()
			for i in range(n - 1, -1, -1):
				an.track_remove_key(t, i)
			for i: int in keep:
				an.track_insert_key(t, times[i], vals[i])
	return cut


static func _straight(kind: int, times: Array[float], vals: Array, s: int, e: int) -> bool:
	for m in range(s + 1, e):
		var f := (times[m] - times[s]) / (times[e] - times[s])
		if kind == Animation.TYPE_ROTATION_3D:
			# 눈금에 맞춘 값은 길이가 꼭 1이 아니라 안쪽곱으로 재면 어긋남이 묻힌다 → 길이를 맞춰 거리로 잰다
			var q := (vals[s] as Quaternion).normalized().slerp((vals[e] as Quaternion).normalized(), f)
			var v := (vals[m] as Quaternion).normalized()
			if 2.0 * minf((q - v).length(), (q + v).length()) > THIN_ROT:
				return false
		elif (vals[s] as Vector3).lerp(vals[e], f).distance_to(vals[m]) > (THIN_POS if kind == Animation.TYPE_POSITION_3D else THIN_SCALE):
			return false
	return true


const PACK_PAGE := 1 << 22   ## 한 쪽에 다 담는다. 기본값(8192)이면 쪽이 갈리는 자리의 열쇠가 빠져 골반이 35cm까지 튄다(Godot 4.7.2)
const PACK_FPS := 1200       ## 때의 눈금. 1/24·1/25·1/30·1/60초가 모두 꼭 맞는다. 기본값(120)이면 빠른 팔이 9°까지 어긋난다
const PACK_ROT := 1.1       ## 도. 움직이는 뼈가 이보다 어긋나면 그 동작은 누르지 않는다(척추·머리가 0°를 지날 때 1° 안쪽이 0으로 눌린다)
const PACK_STILL := 1.0      ## 도. 내내 멈춘 뼈(1° 안쪽 회전은 0으로 눌린다)
const PACK_POS := 0.002      ## m


## 동작을 눌러 담는다. 원본과 재어 어긋나는 동작은 그대로 둔다. 그대로 둔 수를 돌려준다.
static func pack(lib: AnimationLibrary) -> int:
	var kept := 0
	for nm: StringName in lib.get_animation_list():
		var raw := lib.get_animation(nm)
		if raw.get_track_count() == 0 or raw.track_is_compressed(0):
			continue
		var small := raw.duplicate(true) as Animation
		small.compress(PACK_PAGE, PACK_FPS)
		if _same(raw, small):
			lib.remove_animation(nm)
			lib.add_animation(nm, small)
		else:
			kept += 1
	return kept


static func _same(a: Animation, b: Animation) -> bool:
	for t in a.get_track_count():
		var kind := a.track_get_type(t)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D:
			continue
		var far := PACK_STILL if a.track_get_key_count(t) == 1 else PACK_ROT
		for i in ceili(a.length * 60.0) + 1:
			var s := minf(i / 60.0, a.length)
			if kind == Animation.TYPE_POSITION_3D:
				if a.position_track_interpolate(t, s).distance_to(b.position_track_interpolate(t, s)) > PACK_POS:
					return false
			else:
				var p := a.rotation_track_interpolate(t, s).normalized()
				var q := b.rotation_track_interpolate(t, s).normalized()
				if rad_to_deg(2.0 * minf((p - q).length(), (p + q).length())) > far:
					return false
	return true
