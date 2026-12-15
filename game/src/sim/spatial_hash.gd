class_name SpatialHash
extends RefCounted
## 공간 해시: 땅을 cell(m) 칸으로 나눠 칸마다 개체 목록을 둔다.
## 범위 판정·겹침 밀어내기에서 "근처 후보"만 뽑아 검사 횟수를 줄인다(몹 수백 마리 대비).
## 매 규칙 칸마다 clear() → insert()로 다시 채운다(개체 수에 비례, 단순하고 틀릴 일이 적음).

var cell: float
var _buckets: Dictionary = {}   ## Vector2i → Array[Entity]


func _init(cell_size: float = 2.0) -> void:
	cell = cell_size


func clear() -> void:
	_buckets.clear()


func insert(e: Entity) -> void:
	var k := _key(e.pos)
	if not _buckets.has(k):
		_buckets[k] = [] as Array[Entity]
	(_buckets[k] as Array[Entity]).append(e)


## 중심 c, 반지름 r 원에 몸이 걸칠 수 있는 개체 후보(몸 반지름 여유 max_body 포함).
func query(c: Vector2, r: float, max_body: float = 1.5) -> Array[Entity]:
	var out: Array[Entity] = []
	var reach := r + max_body
	var k0 := _key(c - Vector2(reach, reach))
	var k1 := _key(c + Vector2(reach, reach))
	for y in range(k0.y, k1.y + 1):
		for x in range(k0.x, k1.x + 1):
			var b: Variant = _buckets.get(Vector2i(x, y))
			if b != null:
				out.append_array(b as Array[Entity])
	return out


func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / cell), floori(p.y / cell))
