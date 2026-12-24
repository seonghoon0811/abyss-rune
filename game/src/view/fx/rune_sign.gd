class_name RuneSign
extends RefCounted
## 등불에서 기술에 건 룬이 그 기술의 으뜸 타격에 남기는 제 몸짓(폭발·연쇄·숨등은 RuneFx가 기술째 그린다).
## 룬마다 움직임이 다르다: 밀려 나감 / 앞질러 흐름 / 솟아 버팀 / 꿰뚫고 남음 / 되돌아옴 / 되울림 / 깨져 나옴 / 늦게 베임 / 스며 오름.
## 규칙은 안 건드린다 — 판정이 난 자리·쪽·넓이만 받는다.

const IDS := ["sweep", "gust", "endure", "hunt", "riposte", "echo", "awaken", "bladewind", "runelight"]
const EMBER := Color(1.0, 0.42, 0.1)
const PALE := Color(1.0, 0.8, 0.5)

var rune: RuneFx
var path: PathFx
var sh: ShieldFx


func _init(shield: ShieldFx) -> void:
	sh = shield
	rune = shield.rune
	path = shield.path


func _r(a: float, b: float) -> float:
	return rune._r(a, b)


## at = 판정 가운데, from = 주인공 발밑, r = 판정 넓이(m).
func strike(id: String, at: Vector3, from: Vector3, dir: Vector3, r: float) -> void:
	if not id in IDS or rune.quality <= 0:
		return
	var d := dir.normalized() if dir.length() > 0.1 else Vector3.RIGHT
	var side := d.cross(Vector3.UP)
	r = clampf(r, 2.0, 7.0)
	match id:
		"sweep":       # 땅거죽이 물결로 밀려 나간다: 판정 밖까지 흙더미가 구른다
			rune._wait(0.05, rune.volume.bind(RuneFx.Vol.SPREAD, at, d, Vector3(r * 1.35, 1.5, r * 1.35), 0.75, 2.12, 1.3, r * 3.2))
			rune._wait(0.05, rune.volume.bind(RuneFx.Vol.SPREAD, at, d, Vector3(r * 1.2, 1.1, r * 1.2), 0.6, 0.7, 0.5, r * 2.8))
			for k in 9:
				var o := d.rotated(Vector3.UP, lerpf(-1.5, 1.5, k / 8.0) + _r(-0.1, 0.1))
				rune._wait(0.06 + 0.03 * (k % 3), func() -> void:
					sh._rocks(at + o * r * 0.7, o, 2, 7.0, 0.2, 0.2)
					sh._dust(at + o * r * 0.9, 1, o, 1.5))
		"gust":        # 바람이 앞질러 달려 나가며 땅의 흙을 훑는다
			for k in 3:
				var o := d.rotated(Vector3.UP, (k - 1) * 0.34)
				rune._wait(0.04 * k, rune.volume.bind(RuneFx.Vol.BREATH, from + o * (r * 0.9 + 1.6), o, Vector3(r * 0.9 + 1.6, 1.7, 1.15), 0.8, 0.75, 0.8, 1.0))
			for k in 12:
				rune.fling(from + d * _r(0.5, 2.0) + side * _r(-1.6, 1.6) + Vector3(0, _r(0.1, 0.9), 0), d * _r(9.0, 16.0) + Vector3(0, _r(0.0, 2.0), 0), _r(0.05, 0.09), _r(0.3, 0.6), Color(0.62, 0.5, 0.36, 0.8), 5.0, 1.4, 0.03)
		"endure":      # 때린 자리를 둘러 돌이 솟아 한참 버틴다
			for k in 7:
				var o := d.rotated(Vector3.UP, TAU * k / 7.0 + _r(-0.2, 0.2))
				path.stone(at + o * r * _r(0.72, 0.9), _r(0.9, 1.7), -o * _r(0.15, 0.4), _r(2.0, 2.8), 0.05 + 0.02 * k)
				rune._wait(0.05 + 0.02 * k, sh._dust.bind(at + o * r * 0.8, 1, o))
			path.crack(at, d.rotated(Vector3.UP, _r(0, TAU)), r * 0.8, 0.16, 2.6, EMBER)
			rune._shake(0.2)
		"hunt":        # 맞은 몸마다 검은 룬 창이 꿰뚫고 남는다
			var n := 0
			for en: Enemy in rune.world.enemies:
				if n >= 6 or not rune.enemy_at.is_valid():
					break
				var q: Vector3 = rune.enemy_at.call(en.id)
				if q == Vector3.INF or Vector2(q.x - at.x, q.z - at.z).length() > r + 0.5:
					continue
				n += 1
				_spear(en.id, q, d.rotated(Vector3.UP, _r(-0.25, 0.25)), 0.03 * n)
		"riposte":     # 나간 힘이 끝에서 꺾여 되돌아온다
			for k in 3:
				var o := d.rotated(Vector3.UP, (k - 1) * 0.55)
				var far := at + o * r * 0.8
				rune._wait(0.16 + 0.03 * k, rune.volume.bind(RuneFx.Vol.JET, far.lerp(from, 0.4), from - far, Vector3(maxf(far.distance_to(from) * 0.5, 1.4), 1.5, 0.75), 0.42, 0.75, 0.4))
				for j in 5:
					var p := far + rune._flat() * _r(0.0, 1.0) + Vector3(0, _r(0.2, 1.0), 0)
					var t := _r(0.22, 0.34)
					rune.fling(p, (from + Vector3(0, 1.0, 0) - p) / t, _r(0.06, 0.1), t, Color(1.0, 0.42, 0.1, 1.1), 0.0, 0.0, 0.03, 0.16)
		"echo":        # 같은 자리가 북처럼 두 번 더 울린다. 갈수록 넓고 여리게
			for k in 2:
				var w := 0.2 * (k + 1)
				rune._wait(w, func() -> void:
					rune.volume(RuneFx.Vol.SPREAD, at, d, Vector3(r * (0.9 + 0.25 * k), 1.9 - 0.4 * k, r * (0.9 + 0.25 * k)), 0.65, 1.0 - 0.25 * k, 0.7, r * 2.4)
					for j in 7:
						sh._rocks(at + rune._flat() * r * _r(0.2, 0.9 + 0.2 * k), Vector3.ZERO, 1, 4.5 - 1.2 * k, 0.14, 0.05)
					rune._shake(0.16 - 0.05 * k))
		"awaken":      # 껍질이 깨지며 속에 있던 것이 갈래로 튀어나가 저마다 터진다
			for k in 4:
				var o := d.rotated(Vector3.UP, (k - 1.5) * 0.62)
				var to := at + o * r * _r(0.85, 1.1)
				var top := Vector3(0, 1.1, 0)
				for j in 5:
					rune.fling(at + top, (to - at) / 0.24 + Vector3(0, 1.4, 0) + rune._flat() * 0.8, _r(0.08, 0.14), 0.24, Color(1.0, 0.45, 0.12, 1.2), 12.0, 0.0, 0.04, 0.012 * j)
				rune._wait(0.24, func() -> void:
					rune.volume(RuneFx.Vol.BURST, to, o, Vector3(1.6, 2.2, 1.6), 0.7, 1.05, 0.7)
					rune.light(to + Vector3(0, 1.0, 0), EMBER, 6.0, 5.0, 0.3)
					path.crack(to, o, 1.4, 0.1, 1.4, EMBER)
					sh._rocks(to, o, 2, 5.0, 0.14))
		"bladewind":   # 반 박자 뒤, 벤 자리가 저절로 한 번 더 벌어진다
			for k in 3:
				var o := d.rotated(Vector3.UP, [0.9, -0.7, 0.1][k] as float)
				var a := at - o * r * _r(0.7, 0.95)
				var b := at + o * r * _r(0.7, 0.95)
				rune._wait(0.26 + 0.05 * k, func() -> void:
					path.rift(PackedVector3Array([a, a.lerp(b, 0.5) + o.cross(Vector3.UP) * 0.15, b]), 0.16, 0.04, 1.3, EMBER)
					rune.volume(RuneFx.Vol.JET, a.lerp(b, 0.5), b - a, Vector3(r * 0.95, 1.7, 0.95), 0.5, 1.0, 0.5)
					sh._dust(b, 1, o))
		"runelight":   # 땅속에서 엉긴 빛이 결정으로 돋아 천천히 식는다
			for k in 8:
				var o := d.rotated(Vector3.UP, TAU * k / 8.0 + _r(-0.3, 0.3))
				var p := at + o * r * _r(0.3, 0.95)
				rune.ice(p, _r(0.6, 1.3), o * 0.25, 0.08 + 0.025 * k, 1.8, k % 2 == 0)
			rune.light(at + Vector3(0, 1.0, 0), PALE, 5.0, r + 3.0, 1.4, 0.05)


## 몸을 꿰뚫은 룬 창: 들어온 쪽 위에서 비스듬히 꽂혀 그 몸을 따라다니다 부서진다.
func _spear(id: int, at: Vector3, d: Vector3, late: float) -> void:
	var y := (d * 0.42 - Vector3.UP * 0.9).normalized()
	var x := y.cross(Vector3.UP).normalized()
	var last := [at]
	sh.kit.add("blade", 1.3, func(t: float) -> Transform3D:
		var q: Vector3 = rune.enemy_at.call(id) if rune.enemy_at.is_valid() else Vector3.INF
		if q != Vector3.INF:
			last[0] = q
		var push := lerpf(-3.4, -1.7, clampf(t / 0.06, 0.0, 1.0))
		return Transform3D(Basis(y * 2.3, x * 1.5, y.cross(x) * 1.5), (last[0] as Vector3) + Vector3(0, 1.0, 0) + y * push), 1.0, 0.02, 0.35, late)
	rune._wait(late + 0.05, func() -> void:
		sh._rocks((last[0] as Vector3) + d * 0.4, d, 2, 6.0, 0.1))
