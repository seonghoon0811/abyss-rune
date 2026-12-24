extends TestCase
## 주인공 화살 겉모양(g1.3.555, 12-24 「갈래바람 촉 빛이 동그란 판이라 숟가락처럼 보임」):
## 화살을 쓰는 기술 모두(평타·갈래바람·맞바람·회오리·소나기·물수제비·매의 눈·자취·샛별·살, 메아리 그림자 화살)가
## ClassFx._make_proj 한 곳에서 지어진다 → 둥근 알(구) 빛이 없고, 가장 앞(+X)에 있는 꼭짓점이 뾰족한 뿔 끝인지 잰다.

const STYLES := ["arrow", "arrow_heavy", "arrow_rapid", "arrow_skip", "arrow_seek", "arrow_pierce", "arrow_whirl",
	"arrow_hawk", "arrow_spear", "shadow_arrow", "shadow_arrow_pierce"]


func _meshes(n: Node) -> Array:
	var out: Array = []
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		out.append(c)
	return out


func test_arrow_heads_are_pointed() -> void:
	var fx := ClassFx.new()
	for st: String in STYLES:
		var n: Node3D = fx._make_proj(st)
		var front := -INF
		var front_r := INF   # 가장 앞 꼭짓점 둘레 폭(뿔 끝이면 0)
		var spheres := 0
		for mi: MeshInstance3D in _meshes(n):
			if mi.mesh is SphereMesh:
				spheres += 1
			if mi.mesh is TorusMesh:
				continue   # 회오리 화살의 바람 고리(화살 둘레를 도는 것)
			var xf := mi.transform
			for v: Vector3 in mi.mesh.get_faces():
				var p := xf * v
				if p.x > front + 0.0005:
					front = p.x
					front_r = Vector2(p.y, p.z).length()
				elif absf(p.x - front) <= 0.0005:
					front_r = maxf(front_r, Vector2(p.y, p.z).length())
		check(spheres == 0, "%s: 둥근 알 빛 없음 (%d)" % [st, spheres])
		check(front_r < 0.002, "%s: 가장 앞이 뾰족한 한 점 (폭 %.3f m)" % [st, front_r])
		check(front > 0.3, "%s: 끝이 자루보다 앞 (%.2f m)" % [st, front])
		n.free()
	fx.free()
