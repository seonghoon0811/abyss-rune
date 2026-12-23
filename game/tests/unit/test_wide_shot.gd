extends TestCase
## 넓은 탄과 작은 막힘(12-24 이펙트 스레드 알림): 너비 7m 불의 성벽(form_wave)이 가운데 작은 말뚝 한 칸에 닿아 통째로 사라졌다.
## 너비 WIDE_SHOT m 넘는 탄은 너비를 가로질러 다섯 곳 가운데 셋 넘게 막혀야 벽 — 좁은 탄은 예전처럼 가운데 한 곳.


func _block(w: World, p: Vector2) -> void:
	var c := w.nav.cell_of(p)
	w.nav.walk[c.y * w.nav.w + c.x] = 0


func test_wide_shot_passes_small_prop() -> void:
	var w := World.new(default_data(), 7)
	var at := w.player.pos + Vector2(3.0, 0.0)
	var dir := Vector2.RIGHT
	check(w.nav.walkable(at), "시험 자리가 걷는 땅")
	_block(w, at)   # 가운데 말뚝 한 칸
	var thin := {"width": 0.5, "grow_w": 0.0, "range0": 14.0, "left": 10.0}
	var wide := {"width": 7.0, "grow_w": 0.0, "range0": 14.0, "left": 10.0}
	check(w.combat._walled(thin, at, dir), "좁은 탄은 말뚝 한 칸에 꽂힌다")
	check(not w.combat._walled(wide, at, dir), "7m 성벽은 말뚝 한 칸을 넘어간다")
	for k in range(-8, 9):   # 너비를 가로지르는 담
		_block(w, at + dir.orthogonal() * (0.5 * k))
	check(w.combat._walled(wide, at, dir), "너비를 가로막는 담에는 7m 성벽도 막힌다")
