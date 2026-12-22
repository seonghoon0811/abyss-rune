class_name AbyssRule
extends RefCounted
## 대심연 모래의 왕국의 규칙(기획서 20, 시트 12 「왕국_규칙」): 창을 끄면 그 거리에 이 나라의 첫 밤이 온다.
##  - 거리에 선 적의 SLEEP_SHARE가 하던 일을 놓고 앉아 잠든다(때리기 전에는 깨지 않고, 아무것도 남기지 않는다)
##  - 남은 적은 NIGHT_AGGRO m 안에 들어와야 알아챈다
##  - 이미 싸우는 중인 적은 그대로다(창은 싸움을 끊는 단추가 아니다)
## 아직 없는 것: 밤에만 다니는 것, 창지기(꺼진 창을 다시 켜는 정예).

const SLEEP_SHARE := 0.4
const NIGHT_AGGRO := 5.0


## 거리(구역 id 또는 area id)의 창을 껐다. 돌려줌 = 잠든 적 수.
static func window_off(w: World, street: String) -> int:
	var here: Array[Enemy] = []
	for e in w.enemies:
		if e.alive and e.state == Enemy.State.IDLE and _in_street(w.map, e.pos, street):
			here.append(e)
			e.aggro = minf(e.aggro, NIGHT_AGGRO)
	var want := roundi(here.size() * SLEEP_SHARE)
	var n := 0
	for i in here.size():
		# 앞에서부터 고르지 않고 고르게 솎는다(한 무리만 통째로 잠들지 않게)
		if floori((i + 1) * SLEEP_SHARE + 0.5) > n and n < want:
			var e := here[i]
			e.asleep = true
			e.wander_r = 0.0
			e.exp_value = 0
			n += 1
	return n


## 창은 area 하나(골목)를 재우지만, 같은 구역에 잇닿은 적도 그 밤 안에 든다.
static func _in_street(map: MapDef, p: Vector2, street: String) -> bool:
	var z := map.zone_at(p)
	return not z.is_empty() and (street in (z["areas"] as PackedStringArray) or str(z["id"]) == street)
