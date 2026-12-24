class_name Prologue
extends RefCounted
## 게임 첫 5분(g1.3.363, 성훈 님 12-23 「왜 시작점이 야영지인지 개연성이 너무 부족」 → 「서쪽 땅을 새로 짓기」 「5분 이내」):
## 새 캐릭터는 들판 서쪽 끝(MAP)에서 시작해 잿불 야영지까지 걸어온다.
##  - 도는 동안 조건 ON이 켜져 있고, 야영지가 있는 장으로 넘어오면 꺼지고 DONE이 켜진다(옛 저장은 둘 다 없음 = 겪지 않음).
##  - 아직 야영지 불에 손을 대지 않았다: 등불이 켜지지 않고, 귀환도 안 되고, 쓰러지면 길에서 지나온 자리에서 일어난다.
## 자리 = 지도 표식 pro_*(revive가 붙은 것은 다시 일어나는 자리), 사건·대사는 이야기 쪽(Quests).

const MAP := "ash_10"
const ON := "pro_on"
const DONE := "pro_done"


static func active(w: World) -> bool:
	return w.flags.has(ON)


## 새 캐릭터를 서쪽 끝에 세운다.
static func begin(w: World) -> void:
	w.flags[ON] = true
	w.load_map(MAP)


static func finish(w: World) -> void:
	if not active(w):
		return
	w.flags.erase(ON)
	w.flags[DONE] = true
	if not w.data.prologue.is_empty():
		w.flags[PrologueTale.WAKE] = true   # 서쪽 문 앞에서 쓰러져 불가에서 깨어나는 장면이 남았다(g1.3.366)
	w.events.push(&"prologue_done", {})


## 수레를 되찾기 전에는 일행을 두고 야영지 쪽으로 넘어가지 않는다.
static func holds_road(w: World) -> bool:
	return active(w) and w.map.id == MAP and not w.data.prologue.is_empty() and not w.flags.has(PrologueTale.HELD)


## 다시 일어나는 자리: at까지 길에서 이미 지나온 것 가운데 가장 가까운 것(길은 서쪽에서 동쪽으로 간다). 프롤로그가 아니면 INF.
static func revive_spot(w: World, at: Vector2) -> Vector2:
	if not active(w) or w.map.id != MAP:
		return Vector2.INF
	var best := w.map.spawn
	for mk in w.map.markers_of("spot"):
		var p := MapDef.marker_pos(mk)
		if str(mk["id"]) == "pro_cart" and not w.flags.has(PrologueTale.HELD):
			continue   # 아직 병사들이 지키는 자리
		if bool(mk.get("revive", false)) and p.x <= at.x and p.x > best.x:
			best = p
	return best
