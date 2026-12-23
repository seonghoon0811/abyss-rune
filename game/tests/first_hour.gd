extends SceneTree
## 처음 1시간 점검 봇(g1.3.267, 성훈 님 12-22 「버그 투성이」): 새 캐릭터로 사냥 → 줍기 → 입기 → 상점·대장간 → 출구로 다른 지도 → 죽음 →
## 저장하고 다시 켜기를 되풀이하며, 매 칸 어긋난 상태(벽 속·숫자 깨짐·영영 못 움직임·사라진 물건·줄어든 경험치)를 잡는다.
##   godot --headless --path game -s res://tests/first_hour.gd -- --class=hunter [--minutes=60] [--seed=1]
## 결과: 찾은 것(종류마다 첫 자리와 횟수) + 지도마다 머문 시간·쓰러진 수. 하나라도 있으면 종료 코드 1.

var _cls := "berserker"
var _minutes := 60.0
var _seed := 1
var _bad: Dictionary = {}
var _w: World
var _data: GameData
var _cmd := PlayerCmd.new()
var _hand := (preload("res://tests/human_hand.gd")).new(1)   # 사람 손
var _deaths := 0
var _picked := 0
var _events: Dictionary = {}
var _t0 := 0.0   ## 다시 켜기 전까지 흐른 시간
var _maps: Dictionary = {}
var _done: Dictionary = {}
var _last_cmd := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--class="):
			_cls = arg.substr(8)
		elif arg.begins_with("--minutes="):
			_minutes = arg.substr(10).to_float()
		elif arg.begins_with("--seed="):
			_seed = arg.substr(7).to_int()
	Growth.open_all_default = false
	_data = GameData.load_default()
	_data.class_id = _cls
	_w = World.new(_data, _seed)
	_w.set_class(_cls)
	var rng := Rng.new(_seed + 77)
	var routes: Array = []   # 아직 안 가 본 출구부터
	var phase := 0
	while _t0 + _w.time < _minutes * 60.0 and phase < 400:
		phase += 1
		if OS.is_stdout_verbose() or phase % 5 == 1:
			print("  … %.1f분 %s 레벨 %d 처치 %d (%d ms)" % [(_t0 + _w.time) / 60.0, _w.map.id, _w.player.level, _w.kills, Time.get_ticks_msec()])
		_hunt(90.0)
		_loot_and_wear()
		if phase % 2 == 0:
			_town(rng)
		if phase % 3 == 0:
			_travel(rng, routes)
		if phase % 5 == 0:
			_reload()
		if phase % 11 == 0:
			_die()
	print("== %s 씨앗 %d · %.0f분 · 레벨 %d · 처치 %d · 주운 것 %d · 쓰러짐 %d · 지도 %s" % [_cls, _seed, (_t0 + _w.time) / 60.0, _w.player.level, _w.kills, _picked, _deaths, str(_maps)])
	print("   한 일 ", _done)
	for k: String in _bad:
		print("✗ %s — %d번, 처음: %s" % [k, _bad[k][0], _bad[k][1]])
	if _bad.is_empty():
		print("찾은 것 없음")
	quit(0 if _bad.is_empty() else 1)


func _flag(kind: String, detail: String) -> void:
	if not _bad.has(kind):
		_bad[kind] = [0, "%.1f분 %s (%.1f,%.1f) %s" % [(_t0 + _w.time) / 60.0, _w.map.id, _w.player.pos.x, _w.player.pos.y, detail]]
	_bad[kind][0] += 1


func _did(what: String) -> void:
	_done[what] = int(_done.get(what, 0)) + 1


func _step() -> void:
	var pl := _w.player
	var xp0 := pl.growth.xp + pl.level * 1.0e6
	var lv0 := pl.level
	var p0 := pl.pos
	var m0 := _w.map.id
	var act0 := pl.act
	var got: PlayerCmd = _hand.act(_w, _cmd)
	if got.move_pressed or got.attack_pressed:
		_last_cmd = "%.0f초 %s %s" % [_w.time, "이동" if got.move_pressed else "공격", got.cursor]
	_w.step(got)
	_cmd.clear_presses()
	_maps[m0] = snappedf(float(_maps.get(m0, 0.0)) + _w.dt / 60.0, 0.001)
	if is_nan(pl.pos.x) or is_nan(pl.hp) or is_nan(pl.rune):
		_flag("숫자 깨짐(NaN)", str(pl.pos))
	if _w.map.id == m0:
		if not _w.nav.walkable(pl.pos) and _w.nav.walkable(p0):
			_flag("주인공이 막힌 칸에 들어감", "%s → %s 동작 %s→%s 끌림·밀림 %s" % [p0, pl.pos, Player.Act.keys()[act0], Player.Act.keys()[pl.act], str(_w.events.list.map(func(x: Dictionary) -> String: return str(x["kind"]))) if "list" in _w.events else ""])
		if p0.distance_to(pl.pos) > 3.0 and act0 != Player.Act.DOWN and pl.act != Player.Act.DOWN:
			_flag("한 칸에 %dm 넘게 건너뜀" % 3, "%s → %s 동작 %s 까닭 %s · 곁 %s" % [p0, pl.pos, Player.Act.keys()[pl.act], str(_w.events.list.map(func(x: Dictionary) -> String: return str(x["kind"]))) if "list" in _w.events else "", str(_w.enemies.filter(func(x: Enemy) -> bool: return x.pos.distance_to(p0) < 8.0).map(func(x: Enemy) -> String: return "%s r%.1f %s %s" % [x.kind, x.radius, str(x.pos), Enemy.State.keys()[x.state]]))])
	if pl.level < lv0 or pl.growth.xp + pl.level * 1.0e6 < xp0:
		_flag("경험치·레벨이 줄어듦", "%d → %d" % [lv0, pl.level])
	if pl.hp > pl.hp_max + 0.5:
		_flag("생명이 최대를 넘음", "%.0f/%.0f" % [pl.hp, pl.hp_max])
	for e in _w.active:
		if e.state != Enemy.State.DEAD and (is_nan(e.pos.x) or not _w.nav.in_grid(_w.nav.cell_of(e.pos))):
			_flag("적이 지도 밖", e.name)
	for ev in _w.events.drain():
		var k := str(ev["kind"])
		_events[k] = int(_events.get(k, 0)) + 1
		if k == "player_down":
			_deaths += 1


func _walk_to(at: Vector2, near: float, limit: float) -> bool:
	var pl := _w.player
	var t := 0.0
	var m := _w.map.id
	var still := 0.0
	while t < limit and _w.map.id == m:
		if pl.pos.distance_to(at) <= near:
			return true
		_cmd.cursor = at
		_cmd.target_id = -1
		_cmd.attack_held = false
		_cmd.move_held = true
		if fmod(t, 0.5) < _w.dt:
			_cmd.move_pressed = true
		var p0 := pl.pos
		_step()
		t += _w.dt
		if pl.act == Player.Act.DOWN:
			still = 0.0
		still = still + _w.dt if pl.pos.distance_to(p0) < 0.003 and pl.act == Player.Act.FREE else 0.0
		if still > 2.0:
			var path := _w.nav.find_path(pl.pos, at)
			_flag("길이 있는데 걷다 멈춤" if not path.is_empty() else "길이 없음", "%.0f초 목표 %s 길점 %d · 하던 길 %d 말 %s 쓸 것 %d 주울 것 %d 노림 %d 얽힘 %.1f 누름 %s 손 %s/%s" % [_w.time, at, path.size(), pl.path.size(), _w.talking, _w.inter.want, _w.loot.want, pl.attack_target, pl.snare_t, _last_cmd, _hand.get("_btn"), _hand.get("_down")])
			_cmd.move_held = false
			return false
	_cmd.move_held = false
	return pl.pos.distance_to(at) <= near


func _hunt(secs: float) -> void:
	var pl := _w.player
	var t := 0.0
	var skip := {}
	var tid := -1
	var thp := 0.0
	var tt := 0.0
	while t < secs:
		var g := pl.growth
		if g.train_pts() > 0:
			for k: StringName in Player.SKILL_KEYS:
				if pl.skills.has(k) and (g.learn(k, pl.skills[k]) or g.rank_up(k)):
					break
		var e := _w.enemy_by_id(tid)
		if e == null or not e.targetable() or skip.has(tid):
			e = null
			var bd := INF
			for x in _w.enemies:
				if x.targetable() and not skip.has(x.id):
					var d := x.pos.distance_squared_to(pl.pos)
					if d < bd:
						bd = d
						e = x
			tid = e.id if e != null else -1
			tt = 0.0
			thp = e.hp if e != null else 0.0
		if e == null:
			return
		tt += _w.dt
		if e.hp < thp:
			thp = e.hp
			tt = 0.0
		if tt > 12.0:
			skip[tid] = true
			if pl.pos.distance_to(e.pos) < 3.0 and pl.act != Player.Act.DOWN:
				_flag("곁에서 12초 때려도 안 아픈 적", "%s %s 안전구역 %s" % [e.name, Enemy.State.keys()[e.state], _w.in_safe(e.pos)])
			continue
		_cmd.cursor = e.pos
		_cmd.target_id = e.id
		_cmd.move_held = false
		_cmd.attack_held = true
		_cmd.attack_pressed = pl.attack_target != e.id
		if pl.hp < pl.hp_max * 0.45 and pl.flask_charges > 0:
			_cmd.presses[&"flask"] = true
			_did("물약")
		if pl.pos.distance_to(e.pos) < 7.0:
			for k: StringName in Player.SKILL_KEYS:
				if pl._skill_ready(k):
					_cmd.presses[k] = true
					_did(str(k))
					break
		_step()
		t += _w.dt
	_cmd.attack_held = false


func _loot_and_wear() -> void:
	var tries := 0
	while not _w.loot.drops.is_empty() and tries < 12:
		tries += 1
		var g := _w.player.growth
		if g.bag.size() >= g.bag_size():
			break
		var best: Dictionary = {}
		for d in _w.loot.drops:
			if best.is_empty() or (d["pos"] as Vector2).distance_to(_w.player.pos) < (best["pos"] as Vector2).distance_to(_w.player.pos):
				best = d
		var id := int(best["id"])
		var at: Vector2 = best["pos"]
		if at.distance_to(_w.player.pos) > 90.0:
			break
		_walk_to(at, 1.5, 24.0)
		var n0 := g.bag.size()
		_cmd.move_held = false   # 걷던 손을 떼고 누른다(걷는 누름은 줍기를 물린다)
		_cmd.presses[&"interact"] = true
		for i in 120:   # 휘두르던 칼을 거두고 나서 줍는다
			_step()
			if _w.loot.index_of(id) < 0:
				break
		if _w.loot.index_of(id) >= 0 and _w.player.pos.distance_to(at) < 1.8 and _w.player.act != Player.Act.DOWN:
			_flag("곁에서 G를 눌러도 못 주움", "%s %s, 나 %s 거리 %.2f 짐 %d/%d 하는 일 %s 원함 %d 길점 %d 동작 %s 곁 물건 %s" % [str((best["item"] as Dictionary).get("name", "")), at, _w.player.pos, _w.player.pos.distance_to(at), g.bag.size(), g.bag_size(), _w.talking, _w.loot.want, _w.player.path.size(), Player.Act.keys()[_w.player.act], str(_w.inter.items.filter(func(x: Dictionary) -> bool: return (x["pos"] as Vector2).distance_to(at) < 5.0).map(func(x: Dictionary) -> String: return str(x["id"])))])
			break
		elif g.bag.size() > n0:
			_picked += 1
	_did("입기")
	var before := _w.player.hp_max
	_w.player.growth.auto_equip()
	_w.player.refresh_stats(false)
	if _w.player.hp_max <= 0.0 or is_nan(before):
		_flag("입은 뒤 최대 생명 이상", str(_w.player.hp_max))


## 거점 사람에게 말 걸어 상점·대장간 시키기(실제 규칙 함수 그대로).
func _town(rng: Rng) -> void:
	if _w.map.id != _data.str_of("world.start_map"):
		return
	if not _walk_to(_w.map.spawn, 4.0, 240.0):   # 큰 들판은 끝에서 야영지까지 2분 넘게 걸린다
		if _w.player.pos.distance_to(_w.map.spawn) > 4.0 and _w.map.id == _data.str_of("world.start_map"):
			_flag("4분에 야영지로 못 돌아옴", "남은 거리 %.0f" % _w.player.pos.distance_to(_w.map.spawn))
		return
	_did("야영지")
	for who: String in ["durgan", "masked", "sera"]:
		var g := _w.player.growth
		_w.start_talk(who, _w.player.pos)
		if _w.has_service("forge"):
			_did("대장간")
			if not g.bag.is_empty():
				var n := g.bag.size()
				_w.craft_salvage([rng.range_i(0, n - 1)])
				if g.bag.size() != n - 1 and not bool((g.bag[0] as Dictionary).get("locked", false)):
					_flag("부쉈는데 짐이 그대로", "%d → %d" % [n, g.bag.size()])
			for k: String in g.equip:
				if _w.craft_pour("equip:" + k, 0) == "":
					_did("빛 붓기")
		if _w.has_service("shop"):
			_did("상점")
			if not g.bag.is_empty():
				var s0 := g.shards
				var got := _w.sell(0)
				if got > 0 and g.shards != s0 + got:
					_flag("판 값이 안 맞음", "%d + %d ≠ %d" % [s0, got, g.shards])
				if got > 0 and _w.buy_back(0) != "":
					_flag("되사기 실패", "")
		_w.end_talk()
	if g_neg():
		_flag("빛 조각이 음수", str(_w.player.growth.shards))


func g_neg() -> bool:
	return _w.player.growth.shards < 0


func _travel(rng: Rng, routes: Array) -> void:
	var spots := _w.exit_spots()
	for mk in _w.map.markers_of("walk"):   # 이어진 들판 장은 문 없이 걸어서 넘는다(g1.3.354)
		spots.append({"id": str(mk["id"]), "at": MapDef.marker_pos(mk), "r": 0.0, "name": str(mk["to"]), "walk": true})
	if spots.is_empty():
		_flag("나가는 문이 없는 지도", "")
		return
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return routes.count(_w.map.id + str(a["id"])) < routes.count(_w.map.id + str(b["id"])))
	var sp: Dictionary = spots[0]
	routes.append(_w.map.id + str(sp["id"]))
	var m0 := _w.map.id
	if sp.has("walk"):
		_walk_to(sp["at"], 0.4, 240.0)
		if _w.map.id != m0:
			_did("걸어서 장 넘기")
			if not _w.nav.walkable(_w.player.pos):
				_flag("옮긴 자리가 막힌 칸", m0 + " → " + _w.map.id)
		return
	if not _walk_to(sp["at"], float(sp["r"]) + 0.8, 150.0):
		return
	var need0 := int(_events.get("locked", 0))
	for i in 3:
		_cmd.move_held = false   # 걷던 손을 떼고 누른다(걷는 누름은 줍기를 물린다)
		_cmd.presses[&"interact"] = true
		for j in 40:
			_step()
		if _w.map.id != m0:
			break
	if _w.map.id == m0:
		if int(_events.get("locked", 0)) == need0 and _w.player.act != Player.Act.DOWN and _w.player.pos.distance_to(sp["at"]) < float(sp["r"]) + 1.0:
			_flag("문 앞에서 G를 눌러도 안 넘어감", str(sp["id"]) + " " + str(sp["name"]))
		return
	_did("지도 옮기기")
	if not _w.nav.walkable(_w.player.pos):
		_flag("옮긴 자리가 막힌 칸", m0 + " → " + _w.map.id)
	var near := 0
	for e in _w.enemies:
		if e.targetable() and e.pos.distance_to(_w.player.pos) < 9.0 and _w.nav.line_clear(e.pos, _w.player.pos):
			near += 1
	if near > 0:
		_flag("문을 넘자마자 9m 안에 적", "%s → %s 적 %d" % [m0, _w.map.id, near])


func _die() -> void:
	var pl := _w.player
	if pl.act == Player.Act.DOWN:
		return
	var shards := pl.growth.shards
	var bag := pl.growth.bag.size()
	pl.iframe_t = 0.0
	pl.hp = 0.01
	var e := _w.add_enemy("husk", pl.pos + Vector2(1.2, 0))
	e.level = 90
	e.dmg = 9999.0
	e.wake()
	var t := 0.0
	var d0 := _deaths
	while _deaths == d0 and t < 10.0:
		_step()
		t += _w.dt
	if _deaths == d0:
		return
	_did("죽음")
	for i in int(12.0 / _w.dt):
		_step()
	if (pl.act == Player.Act.DOWN and pl.down_t > 6.0) or not pl.alive:   # 되살아난 뒤 또 쓰러진 것은 뺌
		_flag("쓰러진 뒤 12초가 지나도 못 일어남", "")
	if pl.growth.bag.size() < bag or pl.growth.shards < shards:
		_flag("쓰러지면 짐·빛 조각이 줄어듦", "짐 %d→%d 조각 %d→%d" % [bag, pl.growth.bag.size(), shards, pl.growth.shards])
	_w.remove_enemy(e)


## 저장 → 글로 → 새 세계에 불러오기(main.gd의 저장과 같은 두 묶음).
func _reload() -> void:
	var st := JSON.stringify({"world": _w.save_state(), "growth": _w.player.growth.to_dict()})
	var d: Dictionary = JSON.parse_string(st)
	var w2 := World.new(_data, _seed + int(_w.time))
	w2.set_class(_cls)
	w2.player.growth.load_dict(d["growth"])
	w2.load_state(d["world"])
	w2.player.rebuild_skills()
	w2.player.refresh_stats(true)
	var a := JSON.stringify(_w.player.growth.to_dict(), "", true)
	var b := JSON.stringify(w2.player.growth.to_dict(), "", true)
	if JSON.stringify(JSON.parse_string(a), "", true) != JSON.stringify(JSON.parse_string(b), "", true):
		var pa: Dictionary = JSON.parse_string(a)
		var pb: Dictionary = JSON.parse_string(b)
		var diff := []
		for k: String in pa:
			if JSON.stringify(pa[k], "", true) != JSON.stringify(pb.get(k), "", true):
				diff.append(k)
		_flag("저장하고 다시 켜면 달라짐", str(diff))
	if absf(w2.player.hp_max - _w.player.hp_max) > 1.0:
		_flag("다시 켜면 최대 생명이 달라짐", "%.0f → %.0f" % [_w.player.hp_max, w2.player.hp_max])
	if not w2.nav.walkable(w2.player.pos):
		_flag("다시 켠 자리가 막힌 칸", str(w2.player.pos))
	_t0 += _w.time
	w2.kills = _w.kills
	_w.combat = null
	_w.mods = null
	_w.places = null
	_w = w2
	_did("다시 켜기")
