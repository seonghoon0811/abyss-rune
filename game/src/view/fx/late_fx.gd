class_name LateFx
extends Node3D
## 새 무기 기술의 마지막 단계가 남기는 것들의 모습(바위 폭풍·거신의 남은 팔·녹은 강·천둥 구름·내리누르는 방패·꽃밭·노을·찢긴 하늘·귀신의 행렬·남겨진 춤).
## 바닥에 무늬를 깔지 않는다: 저마다 돌·도끼·방패·그림자 몸·불이 그 시간 동안 살아 움직인다. 규칙은 안 건드리고 장판과 사건만 읽는다.

const ZONES := ["rock_storm", "giant_arm", "magma", "thunder_cloud", "press", "bloom_field", "long_dusk", "torn_sky", "ghost_march", "afterimage_dance"]
const EMBER := AxeFx.EMBER
const LAVA := Color(0.95, 0.36, 0.07)

var world: World
var player_view: ActorView
var axe: AxeFx
var twin: TwinFx
var sh: ShieldFx
var rune: RuneFx
var path: PathFx
var quality := 1
var _rng := RandomNumberGenerator.new()
var _zones: Dictionary = {}


func setup(w: World, pv: ActorView, axe_fx: AxeFx, twin_fx: TwinFx) -> void:
	world = w
	player_view = pv
	axe = axe_fx
	twin = twin_fx
	sh = axe_fx.sh
	rune = sh.rune
	path = sh.path
	_rng.seed = 1225


func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


static func owns(z: Dictionary) -> bool:
	return str(z["kind"]) in ZONES


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


# ------------------------------------------------------------------ 사건

func on_event(e: Dictionary) -> bool:
	match e["kind"]:
		&"zone_tick":
			if not _zones.has(int(e["id"])):
				return false
			var one: Vector2 = e.get("one", Vector2.INF)
			_beat(_zones[int(e["id"])], _v3(one) if one != Vector2.INF else Vector3.INF)
			return true
		&"delayed_strike":
			match str(e["sub"]):
				"arm_echo":   # 남은 팔이 내 공격을 따라 휘두른다
					for rec: Dictionary in _zones.values():
						if str(rec["kind"]) == "giant_arm":
							_arm_swing(rec, _v3(e["pos"]), _v3(e["dir"]).normalized())
							return true
				"shield_break":
					var at := _v3(e["center"])
					var r := float(e["radius"])
					for i in 6:
						sh._shatter(at + Vector3(0, 0.6, 0), PathFx._flat_at(TAU * i / 6.0), 4, 9.0)
					sh._burst(at, r * 0.75, 1.0)
					sh._cracks(at, r, 7, 0.22, 2.8)
					sh._rocks(at, Vector3.ZERO, 12, 8.0, 0.26)
					sh._dust(at, 8, Vector3.ZERO, 1.4)
					rune._shake(0.8)
					return true
	return false


## 장판이 한 번 때릴 때.
func _beat(rec: Dictionary, one: Vector3) -> void:
	var at: Vector3 = rec["pos"]
	var r: float = rec["r"]
	match str(rec["kind"]):
		"thunder_cloud":
			if one != Vector3.INF:
				rune.sky_bolt(one, 1.8, 0.9)
				rune.ground_forks(one, 1.6, 4)
				sh._rocks(one, Vector3.ZERO, 4, 5.0, 0.18, 0.1)
				sh._dust(one, 2)
				rune._shake(0.2)
			rec["flash"] = 1.0
		"bloom_field", "long_dusk":
			if one != Vector3.INF:
				twin._bloom(one, 2, sh._flat())
		"press":
			for i in 5:
				var o := PathFx._flat_at(TAU * i / 5.0 + _r(-0.4, 0.4))
				sh._dust(at + o * r * 0.9, 1, o, 1.2)
				sh._rocks(at + o * r * 0.8, o, 1, 4.0, 0.16, 0.6)
			rune._shake(0.15)
		"rock_storm":
			sh._rocks(at + sh._flat() * r * 0.9, Vector3.ZERO, 3, 4.0, 0.18, 0.2)
		"magma":
			var p := _along(rec)
			rune.boom.shell(p, _r(0.5, 0.9), LAVA, 0.4, 0.14, 0.6, 1.2, 1.5, 0.9, 0.3)
			sh._rocks(p, Vector3.ZERO, 3, 5.0, 0.14, 1.0)


func _along(rec: Dictionary) -> Vector3:
	var d: Vector3 = rec["dir"]
	return (rec["pos"] as Vector3) + d * float(rec["len"]) * _rng.randf() + d.cross(Vector3.UP) * _r(-0.5, 0.5) * float(rec["r"])


func _arm_swing(rec: Dictionary, at: Vector3, d: Vector3) -> void:
	rec["busy"] = 0.42   # 휘두르는 동안 어깨 위에 선 팔은 비운다
	rec["side"] = -float(rec.get("side", 1.0))
	var s: float = rec["side"]
	axe._sweep_axe(at, d, 7.0, 1.4 * s, -1.4 * s, 0.2, 1.2, 0.0, 1.0)
	axe._churn(at, 6.0, atan2(d.z, d.x) - 1.2 * s, 2.4 * s, 0.18, 0.7)
	rune.light(at + d * 3.5 + Vector3(0, 1.4, 0), EMBER, 5.0, 9.0, 0.22)
	rune._shake(0.2)


# ------------------------------------------------------------------ 사름(모든 무기가 쓰는 가장 큰 룬 기술)
# 예전엔 발밑과 터질 자리에 룬 그림 한 장이 노랗게 깔렸다 → 땅의 돌이 들리고, 터질 자리 위에 돌로 된 폭발의 룬이 서서 달아오르다 깨진다.

## 모으기: 발밑 땅이 뜯겨 돌들이 떠오르고, 칼이 떨어질 때 함께 떨어진다.
func sareum_charge(at: Vector3) -> void:
	for k in 11 if quality > 0 else 6:
		var o := PathFx._flat_at(TAU * k / 11.0 + _r(-0.25, 0.25))
		var far := _r(1.0, 2.5)
		var h := _r(0.35, 1.7)
		var s := _r(0.14, 0.42)
		var ax := Vector3(_r(-1, 1), _r(-1, 1), _r(-1, 1)).normalized()
		sh.kit.add("crag", 0.62, func(t: float) -> Transform3D:
			var up := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(0.54, 0.62, t))
			return Transform3D(Basis(ax, t * 2.2).scaled(Vector3(1.0, 1.25, 1.1) * s), at + o * far * (1.0 - 0.25 * up) + Vector3(0, lerpf(-0.3, h, up), 0)), 0.9, 0.03 * (k % 4), 0.08)
	for k in 14:
		var o2 := PathFx._flat_at(_r(0.0, TAU))
		rune.fling(at + o2 * _r(1.2, 2.6) + Vector3(0, 0.1, 0), -o2 * 1.2 + Vector3(0, _r(2.0, 4.0), 0), 0.07, 0.55, Color(1.0, 0.5, 0.16, 1.2), -2.0, 0.8, 0.07, 0.03 * k)
	path.shatter(at, 2.6, 5, 0.12, 1.4, EMBER, _r(0.0, TAU))
	rune.light(at + Vector3(0, 0.6, 0), EMBER, 3.6, 6.5, 0.7, 0.2)


## 내려치기: 앞으로 불이 뿜고 땅이 갈라져 나가며, 그 끝에 룬이 선다. wait = 터질 때까지 초.
func sareum_cut(at: Vector3, d: Vector3, length: float, spot: Vector3, r: float, wait: float) -> void:
	sh._fan(at, d, length, 70.0, 0.8)
	path.rift(path._line(at + d * 0.8, spot, 0.35), 0.42, 0.12, 2.4, LAVA)
	for s: float in [-1.0, 1.0]:
		var o := d.rotated(Vector3.UP, s * _r(0.35, 0.5))
		path.rift(path._line(at + d * 1.2, at + o * length * _r(0.65, 0.85), 0.3), 0.2, 0.16, 2.0, EMBER)
	sh._rocks(at + d * 2.0, d, 9, 8.0, 0.24, 0.4)
	rune.relic.show_rune("burst", spot, clampf(r * 0.42, 1.2, 1.9), wait, 1.6, 2.1)
	rune.light(spot + Vector3(0, 1.6, 0), EMBER, 5.0, r + 3.0, wait + 0.1, 0.25)


## 룬이 깨지며 터짐.
func sareum_burst(at: Vector3, d: Vector3, r: float) -> void:
	rune.volume(RuneFx.Vol.BURST, at, d, Vector3(r * 0.85, 4.2, r * 0.85), 0.75, 1.0, 0.7)
	path.shatter(at, r, 7, 0.24, 2.6, LAVA, _r(0.0, TAU))
	sh._rocks(at, Vector3.ZERO, 14, 9.0, 0.3, 0.5)
	for k in 26 if quality > 0 else 10:
		var o := PathFx._flat_at(_r(0.0, TAU))
		rune.fling(at + o * _r(0.2, 1.2) + Vector3(0, _r(0.4, 1.8), 0), o * _r(4.0, 10.0) + Vector3(0, _r(4.0, 9.0), 0), 0.09, _r(0.6, 1.1), Color(1.0, 0.48, 0.14, 1.4), 11.0, 0.7, 0.07)
	rune.light(at + Vector3(0, 2.0, 0), Color(1.0, 0.62, 0.3), 13.0, r * 2.4, 0.6)


# ------------------------------------------------------------------ 장판

func _zone_on(z: Dictionary) -> Dictionary:
	var at := _v3(z["pos"])
	var d := _v3(z["dir"]).normalized() if (z["dir"] as Vector2).length() > 0.1 else Vector3.RIGHT
	var r := float(z["r"])
	var time := float(z["time"])
	var rec := {"kind": str(z["kind"]), "pos": at, "dir": d, "r": r, "len": float(z.get("length", 0.0)), "props": [], "light": -1, "vol": -1, "acc": 0.0, "t": 0.0, "flash": 0.0}
	match str(rec["kind"]):
		"rock_storm":   # 뜯겨 올라온 바위들이 몸 둘레를 빠르게 돈다: 크기·높이·빠르기가 다 다르다
			for k in 15 if quality > 0 else 8:
				var a0 := TAU * k / 15.0 + _r(-0.2, 0.2)
				var far := r * _r(0.6, 0.95)
				var h := _r(0.4, 2.3)
				var s := _r(0.3, 0.75) * (1.5 if k % 5 == 0 else 1.0)
				var spd := _r(3.6, 4.6)
				var ax := Vector3(_r(-1, 1), _r(-1, 1), _r(-1, 1)).normalized()
				var roll := _r(1.5, 4.0)
				rec["props"].append(sh.kit.add("crag" if k % 4 != 0 else "slab", -1.0, func(t: float) -> Transform3D:
					var up := smoothstep(0.0, 0.3, t)
					var o := PathFx._flat_at(a0 - t * spd)
					return Transform3D(Basis(ax, roll * t).scaled(Vector3(1.0, 1.3, 1.1) * s), (rec["pos"] as Vector3) + o * far * lerpf(0.8, 1.0, up) + Vector3(0, lerpf(-0.6, h, up) + 0.15 * sin(t * 4.0 + a0), 0)), 0.4, 0.05))
			rec["light"] = rune.light(at + Vector3(0, 0.8, 0), EMBER, 2.4, r + 3.0, 99.0, 0.2)
		"giant_arm":    # 거신의 도끼가 어깨 너머에 서서 기다린다
			rec["props"].append(sh.kit.add("real_axe", -1.0, func(t: float) -> Transform3D:   # 룬 도끼날만 세우면 검은 천막처럼 보인다 → 손에 든 것과 같은 도끼를 세 배로
				var f := _v3(Vector2.from_angle(world.player.facing) if world.player.act != Player.Act.SKILL else world.player.skill_dir).normalized()
				var side := f.cross(Vector3.UP)
				var hide := smoothstep(0.0, 0.12, float(rec.get("busy", 0.0)))
				var y := (Vector3.UP - f * 0.2 + side * 0.45).normalized()
				var x := f.cross(y).normalized().cross(y).normalized()
				var s := 1.7 * smoothstep(0.0, 0.2, t) * (1.0 - hide) + 0.001
				return Transform3D(Basis(x * s, y * s, x.cross(y) * s), (rec["pos"] as Vector3) - f * 1.2 + side * 1.5 + Vector3(0, 2.6 + 0.12 * sin(t * 2.4), 0)), 0.8, 0.1))
			rec["light"] = rune.light(at + Vector3(0, 1.8, 0), EMBER, 2.6, 7.0, 99.0, 0.15)
		"magma":        # 갈라진 골 속으로 녹은 바위가 흐른다
			var to: Vector3 = at + d * float(rec["len"])
			if float(rec["len"]) > 1.0:
				path.rift(path._line(at, to, 0.35), clampf(r * 0.32, 0.4, 0.9), 0.1, time, LAVA)
				var n := clampi(int(float(rec["len"]) / 4.0), 1, 4)
				for k in n:
					rune._wait(0.05 * k, rune.volume.bind(RuneFx.Vol.GROUND, at.lerp(to, (k + 0.5) / n), d, Vector3(float(rec["len"]) * 0.55 / n, 1.0, r * 0.5), time - 0.1 * k, 0.8, 0.35))
			else:
				path.shatter(at, r, 5, 0.3, time, LAVA)
			rec["light"] = rune.light(at.lerp(to, 0.5) + Vector3(0, 0.7, 0), LAVA, 4.0, float(rec["len"]) * 0.5 + 4.0, 99.0, 0.3)
		"thunder_cloud":
			rec["vol"] = rune.volume(RuneFx.Vol.CLOUD, at + Vector3(0, 4.4, 0), Vector3.RIGHT, Vector3(4.4, 1.3, 3.4), 1.0, 0.2, 0.7, 0.0, 0.0, true)
			rec["light"] = rune.light(at + Vector3(0, 3.6, 0), RuneFx.BOLT_L, 1.4, 11.0, 99.0, 0.7)
		"press":        # 집채만 한 방패가 땅에 엎어진 채 부르르 떨며 내리누른다
			rec["props"].append(sh.kit.add("real_shield", -1.0, func(t: float) -> Transform3D:
				var j := Vector3(sin(t * 71.0), 0, cos(t * 83.0)) * 0.05
				return PlateKit.face(at + j + Vector3(0, 0.35 - 0.2 * smoothstep(0.0, 1.0, t), 0), Vector3.DOWN, Vector3(r * 0.82, r * 0.7, 3.2), d), 0.9, 0.02))
			rec["light"] = rune.light(at + Vector3(0, 1.2, 0), ShieldFx.SUN_L, 4.0, r + 4.0, 99.0, 0.3)
		"bloom_field", "long_dusk":
			if str(rec["kind"]) == "bloom_field":   # 꽃 여섯이 땅에서 피어 3초 동안 서 있다: 겉꽃잎은 눕고 속꽃잎은 선다
				for i in 6 if quality > 0 else 3:
					_flower(rec, at + PathFx._flat_at(TAU * i / 6.0 + _r(-0.35, 0.35)) * r * _r(0.32, 0.72), _r(0.75, 1.15), 0.05 * i)
			rec["light"] = rune.light(at + Vector3(0, 3.0, 0), TwinFx.LIT, 2.6, r * 1.2 + 3.0, 99.0, 0.12)
		"torn_sky":     # 찢긴 자리가 벌어진 채 안에서 황혼빛이 샌다
			var end: Vector3 = at + d * maxf(float(rec["len"]), 1.0)
			path.rift(path._line(at + d * 0.8, end, 0.35), 0.24, 0.1, time, TwinFx.DUSK)
		"ghost_march", "afterimage_dance":
			rec["light"] = rune.light(at + Vector3(0, 1.4, 0), TwinFx.LIT, 2.4, r + 4.0, 99.0, 0.2)
	return rec


func _flower(rec: Dictionary, at: Vector3, k: float, late: float) -> void:
	var a0 := _r(0.0, TAU)
	for i in 9:
		var core := i >= 5
		var o := PathFx._flat_at(a0 + TAU * (i / 5.0 if not core else (i - 5) / 4.0 + 0.1) + _r(-0.12, 0.12))
		var s := k * (_r(0.62, 0.78) if not core else _r(0.42, 0.5))
		var lie := _r(1.05, 1.25) if not core else _r(0.4, 0.6)
		var x := o.cross(Vector3.UP)
		rec["props"].append(sh.kit.add("axe", -1.0, func(t: float) -> Transform3D:
			var u := 1.0 - exp(-t * 6.0)
			var a := lerpf(0.05, lie, u) + 0.05 * sin(t * 2.6 + a0 + i)
			var y := (Vector3.UP * cos(a) + o * sin(a)).normalized()
			return Transform3D(Basis(x * s * u * 0.68, y * s * u * 1.1, x.cross(y) * s * u), at + o * s * 0.55 * u + Vector3(0, 0.25 + 0.4 * cos(a) * s, 0)), 1.5 if core else 1.0, 0.08, 0.4, late))
	rune._wait(late + 0.1, rune.volume.bind(RuneFx.Vol.GROUND, at, Vector3.RIGHT, Vector3(0.62, 1.1, 0.62) * k, 2.7 - late, 0.95, TwinFx.DEEP + 0.3))   # 꽃술 자리에서 황혼빛 불이 탄다
	rune._wait(late, rune.volume.bind(RuneFx.Vol.BURST, at, Vector3.RIGHT, Vector3(1.0, 1.5, 1.0) * k, 0.6, 0.9, TwinFx.DEEP + 0.4))


func _tick(rec: Dictionary, z: Dictionary, dt: float) -> void:
	rec["t"] = float(rec["t"]) + dt
	rec["busy"] = maxf(float(rec.get("busy", 0.0)) - dt, 0.0)
	var at := player_view.position if bool(z.get("follow", false)) else _v3(z["pos"])
	var moved := at - (rec["pos"] as Vector3)
	rec["pos"] = at
	var li := int(rec["light"])
	if li >= 0 and moved != Vector3.ZERO:
		rune._lights[li].position += moved
	var r: float = rec["r"]
	var d: Vector3 = rec["dir"]
	rec["acc"] = float(rec["acc"]) + dt
	var every: float = {"rock_storm": 0.07, "giant_arm": 0.09, "magma": 0.05, "thunder_cloud": 0.06, "press": 0.05, "bloom_field": 0.028, "long_dusk": 0.05, "torn_sky": 0.05, "ghost_march": 0.2, "afterimage_dance": 0.16}[rec["kind"]]
	var fire := float(rec["acc"]) > every * (1.0 if quality > 0 else 3.0)
	if fire:
		rec["acc"] = 0.0
	match str(rec["kind"]):
		"thunder_cloud":
			rec["flash"] = maxf(float(rec["flash"]) - dt * 5.0, 0.0)
			rune.vol_move(int(rec["vol"]), at + Vector3(0, 4.4, 0))
			rune.vol_color(int(rec["vol"]), Color(0.2 + 1.2 * float(rec["flash"]), 0.7, 0.0, 0.0))
			if fire and _rng.randf() < 0.35:   # 구름 속을 기는 번개
				var a := at + Vector3(_r(-3.2, 3.2), _r(4.0, 5.0), _r(-2.0, 2.0))
				rune.bolt(a, a + sh._flat() * _r(1.0, 2.2), 0.3, 0.12, 1, 0, 0.7, 0.0, 1.0, 0.02)
		"rock_storm":
			if fire:
				var o := sh._flat()
				var go := Vector3(o.z, 0, -o.x)
				sh._dust(at + o * r * _r(0.6, 1.0), 1, go, 1.1)
		"giant_arm":
			if fire:
				rune.fling(at + sh._flat() * 0.8 + Vector3(0, _r(1.6, 3.0), 0), Vector3(_r(-0.5, 0.5), _r(-0.5, 0.6), _r(-0.5, 0.5)), _r(0.03, 0.06), _r(0.4, 0.8), Color(1.0, 0.5, 0.16, 1.3), 4.0, 0.6, 0.05)
		"magma":
			if fire:
				rune.fling(_along(rec) + Vector3(0, 0.1, 0), Vector3(_r(-0.6, 0.6), _r(1.0, 4.0), _r(-0.6, 0.6)), _r(0.04, 0.09), _r(0.5, 1.0), Color(1.0, 0.44, 0.1, 1.4), 5.0, 0.6, 0.05)
		"press":
			if fire:
				var o2 := sh._flat()
				rune.fling(at + o2 * r * 0.75 + Vector3(0, 0.12, 0), o2 * _r(3.0, 8.0) + Vector3(0, _r(0.5, 2.0), 0), _r(0.03, 0.07), _r(0.15, 0.35), Color(1.0, 0.56, 0.2, 1.4), 8.0, 1.2, 0.06)
		"bloom_field":   # 잿불로 식어 가는 꽃잎이 천천히 휘돌며 내린다
			if fire:
				var o3 := sh._flat()
				var p := at + o3 * r * sqrt(_rng.randf()) + Vector3(0, _r(0.4, 2.8), 0)
				var warm := _rng.randf() < 0.6
				rune.fling(p, Vector3(-o3.z, 0, o3.x) * _r(0.8, 2.0) + Vector3(0, _r(-0.5, 0.7), 0), _r(0.12, 0.22), _r(0.8, 1.4), Color(1.0, 0.42, 0.16, 1.4) if warm else Color(0.5, 0.26, 0.6, 1.2), 0.8, 0.7, 0.12, 0.0, 0.5, 0.5)
		"long_dusk":     # 지는 해의 빛: 온 둘레가 가라앉고, 그림자가 하나씩 스쳐 간다
			rune._gloom_t = maxf(rune._gloom_t, 0.2)
			if fire:
				var o4 := sh._flat()
				rune.fling(at + o4 * _r(2.0, r * 0.8) + Vector3(0, _r(0.1, 0.8), 0), Vector3(-o4.z, 0, o4.x) * _r(0.5, 1.5) + Vector3(0, _r(0.5, 1.6), 0), _r(0.04, 0.08), _r(0.6, 1.1), Color(0.95, 0.42, 0.18, 1.2), -0.5, 0.7, 0.05, 0.0, 0.3, 0.4)
				if _rng.randf() < 0.11:
					var go4 := Vector3(-o4.z, 0, o4.x)
					twin.shade(at + o4 * _r(3.5, 7.0), go4, 0.6, go4 * 6.0)
		"torn_sky":
			if fire:
				var p2 := _along({"pos": at, "dir": d, "len": rec["len"], "r": 0.3})
				rune.fling(p2 + Vector3(0, 0.1, 0), Vector3(_r(-0.3, 0.3), _r(1.0, 3.0), _r(-0.3, 0.3)), _r(0.04, 0.08), _r(0.4, 0.8), Color(0.9, 0.4, 0.2, 1.2) if _rng.randf() < 0.6 else Color(0.4, 0.2, 0.5, 1.0), -0.5, 0.8, 0.06, 0.0, 0.15)
				if _rng.randf() < 0.06:
					rune.volume(RuneFx.Vol.RIFT, p2, d, Vector3(1.8, 1.3, 0.6), 0.5, 0.7, TwinFx.DEEP + 0.35)
		"ghost_march":   # 그림자 몸들이 줄지어 걸으며 번갈아 벤다
			if fire:
				rec["n"] = int(rec.get("n", 0)) + 1
				var s := 1.0 if int(rec["n"]) % 2 == 0 else -1.0
				var side := d.cross(Vector3.UP)
				var p3 := at + side * s * _r(0.6, 1.8) + d * _r(-0.8, 0.8)
				twin.shade(p3, d, 0.8, d * 6.5)
				twin._cut(p3 + d * 0.6, d, 2.0, 2.3 * s, 0.7, int(rec["n"]) % 3 == 0)
		"afterimage_dance":   # 그 자리에 남은 그림자가 계속 돈다
			if fire:
				rec["n"] = int(rec.get("n", 0)) + 1
				var o5 := PathFx._flat_at(float(rec["t"]) * 7.0)
				var go5 := Vector3(-o5.z, 0, o5.x)
				twin.shade(at + o5 * 0.9, go5, 0.5, go5 * 3.0)
				if int(rec["n"]) % 2 == 0:
					twin._cut(at, o5, r * 0.85, 2.6, 0.75, int(rec["n"]) % 4 == 0)


func _zone_off(rec: Dictionary, quiet := false) -> void:
	for p: Dictionary in rec["props"]:
		sh.kit.finish(p, 0.3 if str(rec["kind"]) != "press" else 0.04)
	rune._vol_end(int(rec["vol"]), 0.6)
	if int(rec["light"]) >= 0:
		path.staff._light_out(int(rec["light"]), 0.4)
	if quiet:
		return
	if str(rec["kind"]) == "rock_storm":   # 돌던 힘 그대로 흩어져 떨어진다
		for i in 9:
			var o := PathFx._flat_at(TAU * i / 9.0 + _r(-0.3, 0.3))
			sh._rocks((rec["pos"] as Vector3) + o * float(rec["r"]) * 0.8 + Vector3(0, 0.8, 0), Vector3(o.z, 0, -o.x), 2, 7.0, 0.32, 0.2)
			sh._dust((rec["pos"] as Vector3) + o * float(rec["r"]), 1, o, 1.2)


func render(dt: float) -> void:
	if world.combat == null or player_view == null:
		return
	var seen := {}
	for z: Dictionary in world.combat.zones:
		if not owns(z):
			continue
		var id := int(z["id"])
		seen[id] = true
		if not _zones.has(id):
			_zones[id] = _zone_on(z)
		_tick(_zones[id], z, dt)
	for id: int in _zones.keys():
		if not seen.has(id):
			_zone_off(_zones[id])
			_zones.erase(id)


func clear_all() -> void:
	for id: int in _zones.keys():
		_zone_off(_zones[id], true)
	_zones.clear()
