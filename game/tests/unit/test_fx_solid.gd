extends TestCase
## 코드로 빚은 속이 찬 조각은 겉이 앞면이어야 한다(g1.3.976). 감는 차례가 거꾸로면 카메라 쪽 면이 걸러져
## 돌이 속 빈 그릇처럼 안쪽만 보인다. 튀는 돌 조각이 그렇게 스무 판 넘게 나가 있었다.


func test_solid_chips_face_outward() -> void:
	var solids := {
		"사슬 고리": CannonFx._link_mesh(), "부서진 돌": SkillFx._rock_mesh(), "그늘 손": SpikeMesh.mesh("shade"),
		"거미 다리": SpikeMesh.mesh("leg"), "결정": SpikeMesh.mesh("splinter"), "뼈": SpikeMesh.mesh("bone"), "던진 룬돌": EnemyShots.stone_mesh(),
		"군체의 벌레": SwarmView._bug_mesh(), "돌 등잔": BargonView._dish(),
	}
	for layers: Array in SplatFx.KINDS.values():
		for d: Array in layers:
			var kind := str(d[0])
			if kind not in ["pane", "feather"]:   # 종이처럼 얇은 것은 앞뒤를 다 그린다
				solids[kind] = SplatFx._mesh(kind)
	for title: String in solids:
		check(_signed_volume(solids[title]) > 0.0, title + ": 겉이 앞면이다")


## Godot의 앞면은 시계 방향. 바깥을 보는 닫힌 모양이면 양수.
func _signed_volume(mesh: Mesh) -> float:
	var faces := mesh.get_faces()
	var sum := 0.0
	for i in range(0, faces.size(), 3):
		sum += faces[i].dot(faces[i + 2].cross(faces[i + 1]))
	return sum


## 그래픽 하·최하에서는 흙먼지가 화면 전체를 복사해 읽지 않는다(g1.3.985). 단계를 바꾸면 이미 선 재질도 함께 바뀐다.
func test_low_graphics_dust_skips_screen_copy() -> void:
	var dust := GroundImpact.puff_mat("dust")
	GroundImpact.plain_dust(true)
	check(dust.shader == GroundImpact.SMOKE_PLAIN, "낮은 단계: 가벼운 먼지")
	check(not GroundImpact.SMOKE_PLAIN.code.contains("FEEL_PLACE"), "가벼운 갈래는 화면을 읽지 않는다")
	GroundImpact.plain_dust(false)
	check(dust.shader == GroundImpact.SMOKE_SHADER, "높은 단계: 흙빛을 따르는 먼지")
