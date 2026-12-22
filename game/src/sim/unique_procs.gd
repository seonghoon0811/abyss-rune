class_name UniqueProcs
extends RefCounted
## 고대 유물 고유 룬의 「기술 밖」 효과(g1.3.222, balance gear.uniques[].proc — 시트 04 장비_고유).
## 기술 모양을 바꾸는 것(단죄 한 바퀴·사방 열두 발 …)은 Gear.apply_mods가 기술 정의를 고친다. 여기는 때가 되면 터지는 것:
##   on = dash(회피) · kill(처치, dark = 빛 밖에서만) · hit(맞힘, every = 같은 적 n번째) · auto_hit(그릇 룬이 맞힘) ·
##        drink(플라스크) · skill_end(기술이 끝남, skill = 기술 id) · lethal(쓰러질 피해 — Player가 직접 봄)
##   do = zone(바닥, follow면 나를 따라옴) · strike(그 자리 판정) · fan(사방으로 쏨) · undying(Player)
##   cd = 다시 터지기까지(초). 고유 룬끼리 효과는 서로 다시 불러내지 않는다(src "unique"는 hit·kill 효과를 켜지 않음).
## 규칙만 — 그리기는 사건(unique_proc · delayed_strike sub "unique" · 바닥·탄은 ClassFx가 combat에서 읽음).

var w: World
var _cd: Dictionary = {}        ## 고유 id → 다시 터질 수 있는 시각
var _hits: Dictionary = {}      ## 적 id → 맞힌 수(측량대의 추)
var _dash_n := 0
var _drink_n := 0
var _end_n := 0
var _undying_n := 0
var _dmg_seen := 0.0            ## 지난 칸까지 준 피해 합(이름을 건 자의 숨: 버티는 동안 피해 → 생명)
var _procs: Array = []          ## 지금 낀 고유 룬 가운데 proc이 있는 것 [{id, proc}]
var _equip_sig := ""


func _init(world: World) -> void:
	w = world


func _refresh() -> void:
	var ids := w.player.growth.unique_ids()
	var sig := ",".join(ids)
	if sig == _equip_sig:
		return
	_equip_sig = sig
	_procs.clear()
	for id: String in ids:
		var u := w.player.growth.unique_on(id)
		if u.has("proc"):
			_procs.append({"id": id, "proc": u["proc"]})


func _ready(id: String, pr: Dictionary) -> bool:
	if w.time < float(_cd.get(id, -1.0)):
		return false
	_cd[id] = w.time + float(pr.get("cd", 0.0))
	return true


## 매 칸(World.step, 플레이어 움직인 뒤): 회피·플라스크·기술 끝·버티기 피흡을 본다.
func tick() -> void:
	var p := w.player
	_refresh()
	if p.undying_n != _undying_n:
		_undying_n = p.undying_n
		w.events.push(&"unique_proc", {"id": p.undying_id, "on": "lethal", "pos": p.pos})
	var total := 0.0
	for k: String in w.dmg_by:
		total += float(w.dmg_by[k])
	if p.undying_t > 0.0 and p.undying_leech > 0.0 and total > _dmg_seen:
		p.hp = minf(p.hp + (total - _dmg_seen) * p.undying_leech, p.hp_max)
	_dmg_seen = total
	if _procs.is_empty():
		_dash_n = p.dash_n
		_drink_n = p.drink_n
		_end_n = p.skill_end_n
		return
	if p.dash_n != _dash_n:
		_dash_n = p.dash_n
		_fire("dash", p.dash_from, {})
	if p.drink_n != _drink_n:
		_drink_n = p.drink_n
		_fire("drink", p.pos, {})
	if p.skill_end_n != _end_n:
		_end_n = p.skill_end_n
		_fire("skill_end", p.pos, {"skill": p.skill_end_id})


## 적을 맞힘(World.hit_enemy · strike_area · 평타). src "unique"는 무시.
func on_hit(e: Enemy, src: String) -> void:
	_refresh()
	if _procs.is_empty() or src == "unique":
		return
	if src == "auto":
		_fire("auto_hit", e.pos, {"enemy": e})
		return
	var n := int(_hits.get(e.id, 0)) + 1
	_hits[e.id] = n
	_fire("hit", e.pos, {"enemy": e, "n": n})


## 적이 쓰러짐(World._on_kill).
func on_kill(e: Enemy) -> void:
	_hits.erase(e.id)
	_refresh()
	if _procs.is_empty():
		return
	_fire("kill", e.pos, {"enemy": e})


func _fire(on: String, at: Vector2, ctx: Dictionary) -> void:
	_refresh()
	for pe: Dictionary in _procs:
		var pr: Dictionary = pe["proc"]
		if str(pr.get("on", "")) != on:
			continue
		if pr.has("skill") and str(pr["skill"]) != str(ctx.get("skill", "")):
			continue
		if pr.has("every") and int(ctx.get("n", 0)) % maxi(int(pr["every"]), 1) != 0:
			continue
		if bool(pr.get("dark", false)) and w.in_light(at):
			continue
		var id := str(pe["id"])
		if not _ready(id, pr):
			continue
		do_effect(id, pr.get("do", {}), at)


## 효과 하나(시험·화면 확인이 직접 부르기도 함).
func do_effect(id: String, d: Dictionary, at: Vector2) -> void:
	var key := StringName("u_" + id)
	var dir := Vector2.from_angle(w.player.facing)
	if d.has("zone"):
		var z: Dictionary = d["zone"]
		var zat := w.player.pos if bool(z.get("follow", false)) else at
		w.combat.add_zone(z, zat, "unique", key, dir)
	if d.has("strike"):
		var q: Dictionary = d["strike"]
		var res := w.strike_area(q, at, dir, "unique", key, {}, false)
		w.events.push(&"delayed_strike", {"key": key, "sub": "unique", "src": "unique", "pos": at, "dir": dir,
			"center": res["center"], "radius": res["r"], "shape": str(q.get("shape", "circle")), "hits": res["hits"],
			"kills": res["kills"], "from": at})
	if d.has("fan"):
		w.combat.fire_fan(at, dir, d["fan"], "unique", key)
	w.events.push(&"unique_proc", {"id": id, "pos": at})
