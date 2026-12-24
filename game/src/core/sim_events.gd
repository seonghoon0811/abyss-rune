class_name SimEvents
extends RefCounted
## 규칙 → 화면 한 방향 소식함. 규칙은 노드·화면을 모르고 소식만 넣는다(맞음·죽음·스킬 시작 등).
## 화면(WorldView·Hud·소리)이 매 프레임 drain()으로 꺼내 연출한다. 봇 판에서는 아무도 꺼내지 않아도 된다.

const LIMIT := 4096  # 아무도 꺼내지 않을 때 무한히 쌓이지 않게.

var _queue: Array[Dictionary] = []
var dropped: int = 0
var pushed: int = 0   ## 지금까지 넣은 사건 수(DeepLaws가 이번 틱에 새로 온 것만 듣는 데 씀)


func push(kind: StringName, data: Dictionary = {}) -> void:
	if _queue.size() >= LIMIT:
		dropped += 1
		return
	data["kind"] = kind
	_queue.append(data)
	pushed += 1


func drain() -> Array[Dictionary]:
	var out := _queue
	_queue = []
	return out


func peek(i: int) -> Dictionary:
	return _queue[i]


func size() -> int:
	return _queue.size()
