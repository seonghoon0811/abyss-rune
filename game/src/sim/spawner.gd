class_name Spawner
extends RefCounted
## 몹 무리 배치(g1.3.0). 지도 데이터에 무리 자리를 일일이 적지 않고 규칙으로 고른다 → 던전(시드마다 모양이 다름)에도 같은 규칙.
##  - 걷는 곳을 4m 간격으로 훑어 후보를 만들고, 시작점·야영지·등불(안전한 원)·출구 둘레는 뺀다.
##  - 무리끼리 min_gap 이상 떨어지게 앞에서부터 고른다(Q3 3-9 「빈손 걷기 5초 이하」 ↔ 무리 사이 약 20m).
##  - 구역 순서(지도 zones)가 뒤일수록 강한 조합(돌격 → 돌격 + 뛰어드는 자 → 거구 섞임).
##  - 보상 표식: 정예 상자 = 거구 + 망자 셋, 네임드 = 이름 있는 거구, 룬 제단 = 뛰어드는 자 셋, 보스 = 문지기.
## 규칙 난수(rng.sim)만 써서 같은 시드 = 같은 배치.

const STEP := 4.0


static func packs_for(map: MapDef, nav: NavGrid, data: GameData, rng: Rng) -> Array[Dictionary]:
	var s := data.section("spawn")
	var gap := float(s.get("min_gap", 18.0))
	var safe := float(s.get("safe_r", 12.0))
	var spawn_clear := float(s.get("spawn_clear", 30.0))
	var per_zone := int(s.get("per_zone", 4))
	var out: Array[Dictionary] = []
	var taken: Array[Vector2] = []
	# 1) 보상 표식 둘레(정해진 자리)
	for mk in map.markers_of("reward"):
		var at := MapDef.marker_pos(mk)
		var kind := str(mk.get("reward", ""))
		var mobs: Array = []
		match kind:
			"elite_chest":
				mobs = [["brute", "elite"], ["husk", ""], ["husk", ""], ["husk", ""]]
			"named":
				mobs = [["brute", "named"], ["husk", ""], ["husk", ""]]
			"rune_altar":
				mobs = [["lunger", ""], ["lunger", ""], ["lunger", ""]]
			"boss":
				mobs = [["brute", "boss"], ["husk", ""], ["husk", ""], ["lunger", ""]]
			_:
				continue
		var c := _near_free(nav, at + Vector2(0, 3.0), 6.0)
		if c == Vector2.INF:
			continue
		out.append(_pack(nav, rng, c, mobs, str(mk.get("name", ""))))
		taken.append(c)
	# 2) 구역마다 일반 무리
	var cands := _candidates(map, nav, rng)
	var avoid: Array[Vector2] = [map.spawn]
	var avoid_r: Array[float] = [spawn_clear]
	for t: String in ["lamp", "exit", "rest"]:
		for mk in map.markers_of(t):
			avoid.append(MapDef.marker_pos(mk))
			avoid_r.append(safe)
	var count_by_zone: Dictionary = {}
	for p in cands:
		var z := map.zone_at(p)
		var zi := map.zones.find(z) if not z.is_empty() else 1
		if map.kind == "field" and zi <= 0:
			continue   # 야영지(첫 구역) 안에는 없음
		var bad := false
		for i in avoid.size():
			if p.distance_to(avoid[i]) < avoid_r[i]:
				bad = true
				break
		if bad:
			continue
		for t2 in taken:
			if p.distance_to(t2) < gap:
				bad = true
				break
		if bad:
			continue
		var n := int(count_by_zone.get(zi, 0))
		if n >= per_zone:
			continue
		count_by_zone[zi] = n + 1
		out.append(_pack(nav, rng, p, _mix(zi if map.kind == "field" else 3, n), ""))
		taken.append(p)
	return out


## 구역 번호(1부터) · 그 구역 몇 번째 무리 → 구성.
## g1.3.27: 지상 앞 구역(1·2)의 일반 무리 = 밤짐승 떼(바이블 2 「지상 = 덜 뒤틀린 짐승」, 대조표 F-11).
## 룬 감염자는 지하에서 올라온 폐허·제단 둘레(보상 표식 무리)와 성벽·고원(3·4구역)·던전에 남는다.
static func _mix(zi: int, n: int) -> Array:
	if zi <= 1:
		return [["beast", ""], ["beast", ""], ["beast", ""]] if n % 2 == 0 else [["beast", ""], ["beast", ""], ["beast", ""], ["beast", ""]]
	if zi == 2:
		if n % 2 == 0:
			return [["beast", ""], ["beast", ""], ["beast", ""], ["beast", ""]]
		return [["husk", ""], ["husk", ""], ["husk", ""], ["lunger", ""]]
	if n % 3 == 2:
		return [["brute", "elite"], ["husk", ""], ["husk", ""]]
	return [["husk", ""], ["husk", ""], ["lunger", ""], ["lunger", ""]]


static func _pack(nav: NavGrid, rng: Rng, c: Vector2, mobs: Array, label: String) -> Dictionary:
	var list: Array = []
	var face := rng.range_f(-PI, PI)
	for i in mobs.size():
		var spec: Array = mobs[i]
		var at := c
		if i > 0:
			var a := TAU * float(i) / float(mobs.size()) + rng.range_f(-0.4, 0.4)
			var q := _near_free(nav, c + Vector2.from_angle(a) * rng.range_f(1.6, 2.8), 2.0)
			if q != Vector2.INF:
				at = q
		list.append({"kind": spec[0], "rank": spec[1], "at": at, "facing": face + rng.range_f(-0.8, 0.8)})
	return {"at": c, "mobs": list, "label": label}


static func _candidates(map: MapDef, nav: NavGrid, rng: Rng) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var b := map.bounds
	var y := b.position.y + STEP * 0.5
	while y < b.end.y:
		var x := b.position.x + STEP * 0.5
		while x < b.end.x:
			var p := Vector2(x + rng.range_f(-1.2, 1.2), y + rng.range_f(-1.2, 1.2))
			# 벽에서 조금 떨어진 곳(무리가 둘러설 자리)
			if nav.walkable(p) and nav.walkable(p + Vector2(2.5, 0)) and nav.walkable(p - Vector2(2.5, 0)) \
					and nav.walkable(p + Vector2(0, 2.5)) and nav.walkable(p - Vector2(0, 2.5)):
				out.append(p)
			x += STEP
		y += STEP
	# 순서를 섞어 지도 위쪽부터 몰리지 않게(같은 시드 = 같은 순서)
	for i in range(out.size() - 1, 0, -1):
		var j := rng.range_i(0, i)
		var t := out[i]
		out[i] = out[j]
		out[j] = t
	return out


static func _near_free(nav: NavGrid, p: Vector2, r: float) -> Vector2:
	return p if nav.walkable(p) else nav.nearest_walkable(p, r)
