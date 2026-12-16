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
	var placed := 0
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
		# 들판은 구역마다 순서대로, 던전(구역 하나에 몇 무리뿐)은 지도 전체 순서로 돌려 큰 떼만 몰리지 않게
		var plan := _mix(zi, n) if map.kind == "field" else _mix(3, placed)
		placed += 1
		var pk := _pack(nav, rng, p, plan["mobs"], "")
		pk["wander"] = float(plan.get("wander", 0.0))
		out.append(pk)
		taken.append(p)
	return out


## 구역 번호(1부터) · 그 구역 몇 번째 무리 → {"mobs": 구성, "wander": 배회 반지름(0 = 제자리)}.
## g1.3.27: 지상 앞 구역(1·2)의 일반 무리 = 밤짐승 떼(바이블 2 「지상 = 덜 뒤틀린 짐승」, 대조표 F-11).
## 룬 감염자는 지하에서 올라온 폐허·제단 둘레(보상 표식 무리)와 성벽·고원(3·4구역)·던전에 남는다.
## g1.3.38: 늘 3~4마리 무리만 서 있던 것(성훈 님 12-16 「무조건 4마리씩 뭉쳐 있다」) → 참고작처럼 크기를 섞는다:
##   큰 떼(6~8) · 보통 무리(3~4) · 둘이 함께 배회 · 혼자 배회. 구역 안 순서마다 돌아가며 고른다.
static func _mix(zi: int, n: int) -> Dictionary:
	var B := ["beast", ""]
	var H := ["husk", ""]
	var L := ["lunger", ""]
	if zi <= 1:
		match n % 5:
			0: return {"mobs": [B, B, B]}
			1: return {"mobs": [B], "wander": 9.0}
			2: return {"mobs": [B, B, B, B, B, B]}
			3: return {"mobs": [B, B], "wander": 8.0}
			_: return {"mobs": [B, B, B, B]}
	if zi == 2:
		match n % 5:
			0: return {"mobs": [B, B, B, B, B, B, B]}
			1: return {"mobs": [H, H, H, L]}
			2: return {"mobs": [H], "wander": 8.0}
			3: return {"mobs": [B, B], "wander": 9.0}
			_: return {"mobs": [B, B, B, B]}
	match n % 5:
		0: return {"mobs": [H, H, H, H, H, H, H, L]}
		1: return {"mobs": [["brute", "elite"], H, H]}
		2: return {"mobs": [L], "wander": 8.0}
		3: return {"mobs": [H, H, L, L]}
		_: return {"mobs": [H, H], "wander": 7.0}


static func _pack(nav: NavGrid, rng: Rng, c: Vector2, mobs: Array, label: String) -> Dictionary:
	var list: Array = []
	var face := rng.range_f(-PI, PI)
	for i in mobs.size():
		var spec: Array = mobs[i]
		var at := c
		if i > 0:
			# 안쪽 고리 5자리, 그 밖은 바깥 고리(큰 떼가 한 덩어리로 겹치지 않게)
			var ring := 0 if i <= 5 else 1
			var slots := mini(mobs.size() - 1, 5) if ring == 0 else mobs.size() - 6
			var k := (i - 1) if ring == 0 else (i - 6)
			var a := TAU * float(k) / float(maxi(slots, 1)) + rng.range_f(-0.4, 0.4) + float(ring) * 0.5
			var dist := rng.range_f(1.6, 2.8) if ring == 0 else rng.range_f(3.2, 4.2)
			var q := _near_free(nav, c + Vector2.from_angle(a) * dist, 2.0)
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
