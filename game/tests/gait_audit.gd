extends SceneTree
## 걸음 점검(g1.3.219, 성훈 님 12-22 「몬스터가 걷는 모션도 없고 공중에도 붕~ 떠다니면서 이동해」): 모든 적 종류를
## 화면 없이 세우고·돌아다니게(쉬는 상태 배회)·쫓게(달리기) 해서, 실제 게임과 같은 EnemyView 동작 고르기를 거친 뒤
##   - 발이 땅에 닿는지: 몸에서 가장 낮은 점(발바닥 정점)의 높이 — 서기·걷기·뛰기마다 가장 낮을 때와 가운데값
##   - 디딘 발이 미끄러지는지: 땅에 닿아 있는 발 묶음의 수평 속도(0이 맞음, 몸 속도와 같으면 서서 미끄러짐)
##   - 걷기·뛰기 동작이 도는지: 움직이는 동안 튼 동작 이름·빠르기
## 를 잰다. 발 묶음 = 쉬는 자세(바인드)에서 가장 낮은 정점들을 뼈마다 묶은 것(사람·짐승·기계 다리 모두 같은 방법).
## 동작 1배 속도의 보폭(디딘 발이 몸 뒤로 가는 속도)도 재서 맞는 재생 빠르기를 알려 준다.
##   godot --headless --fixed-fps 60 --path game -s res://tests/gait_audit.gd -- [--kinds=a,b] [--json=/tmp/gait.json]
## 결과 한 줄 = GAIT {json}. 나는 적(fly)은 몸이 떠 있는 것이 맞으므로 땅 높이 대신 나는 높이와 날갯짓 동작만 본다.

const DT := 1.0 / 60.0
const CONTACT := 0.03     ## 발 묶음 가장 낮은 높이 + 이 값 안이면 「디딤」
const LOW_FRAC := 0.035   ## 바인드 자세 키의 이 비율 안쪽 가장 낮은 정점 = 발바닥 후보

var _kinds: PackedStringArray = []
var _json := ""
var _write := ""   ## --write=res://data/gait.json: 잰 보폭(몸 배율 1)을 게임이 읽는 표로 쓴다


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--kinds="):
			_kinds = arg.substr(8).split(",")
		elif arg.begins_with("--json="):
			_json = arg.substr(7)
		elif arg.begins_with("--write="):
			_write = arg.substr(8)
	_run.call_deferred()


func _run() -> void:
	var data := GameData.load_default()
	var cfg := data.section("enemies")
	var fx := CombatFx.new()
	root.add_child(fx)
	var kinds: Array[String] = []
	if _kinds.is_empty():
		for k: String in cfg.keys():
			if not k.begins_with("_") and k != "dummy":
				kinds.append(k)
	else:
		for k in _kinds:
			kinds.append(k)
	var rows: Array = []
	for k in kinds:
		var row: Dictionary = await _audit(k, cfg[k], fx)
		print("GAIT ", JSON.stringify(row))
		rows.append(row)
	if _json != "":
		var f := FileAccess.open(_json, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows, "  "))
	if _write != "":
		var tbl: Dictionary = {}
		if FileAccess.file_exists(_write):
			var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(_write))
			if old is Dictionary:
				tbl = old
		for r: Dictionary in rows:
			var sw := float(r["stride_walk"])
			var sr := float(r["stride_run"])
			if float(r["fly"]) > 0.0:
				tbl.erase(r["kind"])   # 나는 적은 보폭 대신 속도에 맞춘 날갯짓(EnemyView._drive_loco)
				continue
			if sw > 0.0 and sr > 0.0:
				var k := maxf(float(r["scale"]), 0.01)
				var st := float(r.get("stride_trot", -1.0))
				if st > 0.0:
					sw = st   # 속보 = 걷기 다리 트랙을 늦춘 것이라 보폭이 같다 — 결정 포식자는 걷기 잼이 비늘 조각에 흔들려 속보 값을 쓴다
				tbl[r["kind"]] = [snappedf(sw / k, 0.01), snappedf(sr / k, 0.01)] + ([snappedf(st / k, 0.01)] if st > 0.0 else [])
		var keys := tbl.keys()
		keys.sort()
		var lines: Array[String] = []
		for kk: String in keys:
			lines.append("  %s: %s" % [JSON.stringify(kk), JSON.stringify(tbl[kk])])
		var f2 := FileAccess.open(_write, FileAccess.WRITE)
		f2.store_string("{\n" + ",\n".join(lines) + "\n}\n")
	quit()


func _audit(kind: String, c: Dictionary, fx: CombatFx) -> Dictionary:
	# 제 몸을 새로 지은 이름 있는 적은 동작 이름 앞머리가 저마다 다르다(rz_·hz_ …) — 규칙(BossManner)이 붙기 전이라 공격 동작 이름에서 가져온다
	var atk: Array = c.get("atk", [])
	if not c.has("loco") and CharacterModel.RIG_BODIES.has(str(c.get("body", ""))) and not atk.is_empty() and str(atk[0]).get_slice("_", 0).length() == 2:
		var pre := str(atk[0]).get_slice("_", 0)
		c = c.duplicate()
		c["loco"] = [pre + "_idle", pre + "_walk", pre + "_run"]
	var e := Enemy.new()
	e.setup(kind, c, Vector2.ZERO)
	var v := EnemyView.new()
	root.add_child(v)
	v.setup(e, c, fx)
	var groups := _contact_groups(v)
	var row := {"kind": kind, "body": v._body, "scale": snappedf(v.scale_k, 0.01), "fly": float(c.get("fly", 0.0)),
		"walk_speed": e.walk_speed, "run_speed": e.run_speed, "loco": Array(v._loco), "groups": groups.size()}
	# 1) 동작 1배 보폭: 제자리에서 걷기·뛰기를 1배로 틀고 디딘 발이 뒤로 가는 속도
	row["stride_walk"] = await _stride(v, groups, v._loco[1])
	row["stride_run"] = await _stride(v, groups, v._loco[2])
	row["stride_trot"] = await _stride(v, groups, "z_trot") if v.model.has_move("z_trot") else -1.0
	# 2) 게임과 같은 고르기로: 서기 · 쉬는 상태 배회(walk_speed×1.1) · 쫓기(run_speed)
	row["stand"] = await _scenario(v, e, groups, Enemy.State.IDLE, 0.0)
	row["wander"] = await _scenario(v, e, groups, Enemy.State.IDLE, e.walk_speed * 1.1)
	row["back"] = await _scenario(v, e, groups, Enemy.State.RETURN, e.walk_speed * 1.3)
	row["mid"] = await _scenario(v, e, groups, Enemy.State.CHASE, (e.walk_speed + e.run_speed) * 0.5)
	row["chase"] = await _scenario(v, e, groups, Enemy.State.CHASE, e.run_speed)
	v.queue_free()
	await process_frame
	return row


## 발바닥 묶음: 살갗 메시마다 바인드 자세에서 가장 낮은 정점들 → 가장 무게가 큰 뼈별로 묶는다(묶음마다 정점 최대 24개).
func _contact_groups(v: EnemyView) -> Array:
	var out: Array = []
	for n: Node in v.model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.skin == null or not mi.is_visible_in_tree():
			continue
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if sk == null:
			continue
		var lo := INF
		var hi := -INF
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for p in vs:
				lo = minf(lo, p.y)
				hi = maxf(hi, p.y)
		if hi <= lo:
			continue
		var cut := lo + (hi - lo) * LOW_FRAC
		var by: Dictionary = {}
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if arr[Mesh.ARRAY_BONES] == null or arr[Mesh.ARRAY_WEIGHTS] == null:
				continue
			var bones := PackedInt32Array(arr[Mesh.ARRAY_BONES])
			var wts := PackedFloat32Array(arr[Mesh.ARRAY_WEIGHTS])
			var per := int(bones.size() / maxi(vs.size(), 1))
			for i in vs.size():
				if vs[i].y > cut:
					continue
				var best := -1
				var bw := -1.0
				for j in per:
					if float(wts[i * per + j]) > bw:
						bw = float(wts[i * per + j])
						best = int(bones[i * per + j])
				if best < 0:
					continue
				var bn := sk.find_bone(mi.skin.get_bind_name(best)) if mi.skin.get_bind_name(best) != &"" else mi.skin.get_bind_bone(best)
				if bn < 0:
					continue
				var nm := sk.get_bone_name(bn).to_lower()
				if "tail" in nm or "cloth" in nm or "cape" in nm or "skirt" in nm or "robe" in nm:
					continue
				if not by.has(best):
					by[best] = {"mi": mi, "sk": sk, "bind": best, "bone": bn, "name": sk.get_bone_name(bn), "pts": PackedVector3Array()}
				var g: Dictionary = by[best]
				var ps: PackedVector3Array = g["pts"]
				if ps.size() < 24:
					ps.append(vs[i])
					g["pts"] = ps
		for key: int in by:
			out.append(by[key])
	return out


## 묶음의 세상 점들(지금 자세)
func _world_pts(g: Dictionary) -> PackedVector3Array:
	var mi: MeshInstance3D = g["mi"]
	var sk: Skeleton3D = g["sk"]
	var t: Transform3D = mi.global_transform * sk.get_bone_global_pose(int(g["bone"])) * mi.skin.get_bind_pose(int(g["bind"]))
	var out := PackedVector3Array()
	for p: Vector3 in g["pts"]:
		out.append(t * p)
	return out


## 한 프레임: 묶음마다 [가장 낮은 높이, 수평 가운데(x,z)]
func _sample(groups: Array) -> Array:
	var s: Array = []
	for g: Dictionary in groups:
		var ps := _world_pts(g)
		var lo := INF
		var c := Vector2.ZERO
		for p in ps:
			lo = minf(lo, p.y)
			c += Vector2(p.x, p.z)
		s.append([lo, c / maxf(float(ps.size()), 1.0)])
	return s


func _stride(v: EnemyView, groups: Array, anim_name: String) -> float:
	if groups.is_empty() or not v.model.has_move(anim_name):
		return -1.0
	v.position = Vector3.ZERO
	v.rotation.y = 0.0
	v.model.play(anim_name, 0.0, 1.0)
	var frames: Array = []
	var n := int(maxf(v.model.anim.get_animation(anim_name).length * 2.0, 1.2) / DT)
	for i in n:
		await process_frame
		frames.append(_sample(groups))
	# 제자리에서 디딘 발이 뒤(−x)로 가는 속도 = 보폭 속도
	return snappedf(-_planted_speed(frames, groups.size(), 0.0), 0.01)


## 몸을 받치는 발(묶음의 가장 낮은 높이 + CONTACT 안이고 몸에 대해 뒤로 가는 발)의 평균 앞뒤 속도(세상 x, 몸은 +x로 감) — 부호 있음:
## 0 = 발이 땅에 붙음, + = 발이 몸 따라 앞으로 끌림(동작이 느림 · 서서 미끄러짐), − = 발이 뒤로 밀림(동작이 빠름 · 뒷걸음).
## 앞뒤로 고른 떨림은 서로 지워지고, 한쪽으로 쏠린 미끄러짐만 남는다.
func _planted_speed(frames: Array, ng: int, body_speed: float) -> float:
	var sum := 0.0
	var cnt := 0
	# 땅에 닿는 묶음만(발끝·발바닥) — 발목·정강이처럼 늘 떠 있는 묶음은 뺀다
	var ground := INF
	for f: Array in frames:
		for gi in ng:
			ground = minf(ground, float(f[gi][0]))
	for gi in ng:
		var floor_y := INF
		for f: Array in frames:
			floor_y = minf(floor_y, float(f[gi][0]))
		if floor_y > ground + 0.025:
			continue
		for i in range(1, frames.size()):
			var a: Array = frames[i - 1][gi]
			var b: Array = frames[i][gi]
			if float(a[0]) < floor_y + CONTACT and float(b[0]) < floor_y + CONTACT:
				var vx := ((b[1] as Vector2).x - (a[1] as Vector2).x) / DT
				if vx - body_speed < 0.0:   # 몸에 대해 뒤로 가는 발 = 몸을 받치는 발(끌리는 발·떼는 발은 뺌 — 감염자 끌기 걸음)
					sum += vx
					cnt += 1
	return sum / float(cnt) if cnt > 0 else 0.0


func _scenario(v: EnemyView, e: Enemy, groups: Array, st: Enemy.State, speed: float) -> Dictionary:
	e.teleport(Vector2.ZERO)
	e.facing = 0.0
	e.prev_facing = 0.0
	e.state = st
	var dir := Vector2(1, 0)
	var frames: Array = []
	var lows: Array[float] = []
	var anims: Dictionary = {}
	var rate := 0.0
	var settle := int(0.6 / DT)
	var n := settle + int(2.4 / DT)
	for i in n:
		e.save_prev()
		e.pos += dir * speed * DT
		e.speed_now = speed
		e.state = st
		EnemyView.world_time += DT
		v.render(1.0, DT, 5.0, Basis.IDENTITY)
		await process_frame
		if i < settle:
			continue
		var s := _sample(groups)
		frames.append(s)
		var lo := INF
		for g: Array in s:
			lo = minf(lo, float(g[0]))
		lows.append(lo)
		var cur := v.model.current
		anims[cur] = int(anims.get(cur, 0)) + 1
		rate = v.model.anim.speed_scale
	var out := {"speed": snappedf(speed, 0.01), "anim": _top(anims), "rate": snappedf(rate, 0.01)}
	if groups.is_empty():
		return out
	lows.sort()
	out["gap_min"] = snappedf(lows[0], 0.001)
	out["gap_med"] = snappedf(lows[lows.size() / 2], 0.001)
	# 디딘 발의 세상 앞뒤 속도(몸은 speed로 앞으로 감 — 디딘 발은 0이어야 함)
	out["slide"] = snappedf(_planted_speed(frames, groups.size(), speed), 0.02)
	return out


func _top(d: Dictionary) -> String:
	var best := ""
	var bn := -1
	for k: String in d:
		if int(d[k]) > bn:
			bn = int(d[k])
			best = k
	return best
