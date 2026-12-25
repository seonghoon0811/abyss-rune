class_name Spawner
extends RefCounted
## 몹 무리 배치(g1.3.0). 지도 데이터에 무리 자리를 일일이 적지 않고 규칙으로 고른다 → 던전(시드마다 모양이 다름)에도 같은 규칙.
##  - 걷는 곳을 4m 간격으로 훑어 후보를 만들고, 시작점·야영지·등불(안전한 원)·출구 둘레는 뺀다.
##  - 무리끼리 min_gap 이상 떨어지게 앞에서부터 고른다(Q3 3-9 「빈손 걷기 5초 이하」 ↔ 무리 사이 약 20m).
##  - 구역 순서(지도 zones)가 뒤일수록 강한 조합(돌격 → 돌격 + 뛰어드는 자 → 거구 섞임).
##  - 보상 표식: 정예 상자 = 거구 + 망자 셋, 네임드 = 이름 있는 거구, 룬 제단 = 뛰어드는 자 셋, 보스 = 문지기.
## 규칙 난수(rng.sim)만 써서 같은 시드 = 같은 배치.

const STEP := 4.0
## 지도마다 제 보스와 호위(g1.3.129, 성훈 님 12-21 「보스 다 똑같이 생겼다」 — 예전엔 모든 보스가 감염자 몸 ×1.25였다).
## 몸·크기·색이 서로 다르다: 문지기 녹회 수의+비석(4.2m) · 모르크 잿불 호박 광부(3.6m) · 파수 거상 흰 금 고대 기계(5m) ·
## 균열의 어미 탁한 자주 다리 여섯(폭 5m) · 결정 포식자 흰 청빛 결정 짐승(6m). 기술 묶음은 전투 쪽(balance boss)이 지도별로.
const BOSS_BY_MAP := {
	"dungeon_01": [["gatekeeper", "boss"]],   # 망자를 막는 사람이라 곁에 망자가 없다(g1.3.241)
	"dungeon_02": [["morc", "boss"], ["miner", ""], ["miner", ""], ["crawler", ""]],
	"glim_02": [["lamp_eater", "boss"]],   # 등불을 통째로 삼키는 짐승(g1.3.672)
	"foundry_01": [["colossus_41", "boss"]],   # 나를 것을 못 받은 무쇠 짐꾼(g1.3.675)
	"cistern_01": [["ice_lord", "boss"]],   # 금을 손으로 메우는 일꾼 우두머리(g1.3.676)
	"tomb_01": [["bargon", "boss"]],   # 신하를 다 묻고 저만 눕지 못한 왕(g1.3.681)
	"shrine_02": [["shrine_priest", "boss"]],   # 등을 끄는 교단 사제장(g1.3.671)
	"aqueduct_01": [["aque_eater", "boss"]],   # 빛 도관을 물어뜯는 물짐승(g1.3.670)
	"fort_01": [["fort_lord", "boss"]],   # 짐 아홉을 세는 수비대장(g1.3.669)
	"cathedral_04": [["cathedral_guardian", "boss"]],   # 고리 셋을 떠받친 고대 장치(g1.3.661)
	"dungeon_03": [["colossus", "boss"]],   # 혼자 남아 일하는 기계(g1.3.244)
	"monastery_01": [["lampkeeper", "boss"]],   # 형제들은 둘째 단계에 그가 부른다(g1.3.247)
	"bulwark_top": [["gatebearer", "boss"]],
	"rift_01": [["rift_mother", "boss"]],   # 새끼는 싸우다 낳는다(g1.3.245)
	"rift_02": [["crystal_predator", "boss"]],
	"rift_04": [["swarm_mother", "boss"]],   # 봉인의 빛을 빠는 군체의 어미(g1.3.706)
	"seal_01": [["gate_warden", "boss"]],   # 빌린 창을 꼭 제자리에 돌려놓는 문지기(g1.3.738)
	"rift_03": [["ember_eater", "boss"]],   # 마을 수십 개의 저녁 불빛을 삼킨 것(g1.3.705)
	"spring_01": [["root_mother", "boss"]],   # 새끼 셋은 적이 아니라 싸움의 규칙이다(BossRules cfg.brood)
}

## 방 배치가 시드마다 달라 표식에 적을 수 없는 던전의 이름 있는 적(g1.3.231)
## 네임드 자리를 방마다 정해 놓은 지도. 등불·계단이 방마다 있어 입구 규칙을 그대로 쓰면 네임드가 거의 다 사라진다.
const PLACED_NAMED_MAPS: Array[String] = ["monastery_01", "monastery_02", "monastery_03", "bulwark_01", "bulwark_02", "bulwark_03"]
const NAMED_BY_MAP := {
	"dungeon_01": [["husk_priest", "named", "wax_priest"], ["husk", ""], ["husk", ""]],
}


const LEAD_SHARE := 0.4   ## 무리의 주인 종류가 차지하는 가장 작은 몫(구역의 비율이 더 크면 그 비율)
const BIG_KINDS := ["beast_alpha", "brute", "slaver"]   ## 몸이 큰 종류: 무리에 하나씩만 낀다


## plv = 주인공 레벨(g1.3.203): 낮으면 들판 일반 무리에 우두머리가 없고 무리가 작다(레벨이 오를수록 커짐).
static func packs_for(map: MapDef, nav: NavGrid, data: GameData, rng: Rng, plv: int = 99) -> Array[Dictionary]:
	var s := data.section("spawn")
	# g1.3.203 입구 둘레(성훈 님 12-22 「나오자마자 몹이 확 몰려와 바로 죽음」「입구 앞에 적이 와다다」): 시작점·지도 출구·
	# 야영지·거점 문·쉼터·등불 둘레 entrance_clear 안엔 무리를 두지 않고, entrance_near까지는 작고 약한 무리만(near_*).
	var entries := entrance_spots(map, nav)
	var e_clear := float(map.watch.get("clear", s.get("entrance_clear", 32.0)))   # 외성 보루(g1.3.339): 계단 여럿이 담 하나를 사이에 두고 모여 있어 32m면 병영이 통째로 빈다 → 한 화면
	var e_near := float(s.get("entrance_near", 64.0))
	# 「첫 구간」(작고 약한 무리)은 시작점 둘레 입구에서만 잰다. 거점 문·지하 굴까지 치면 들판 무리 39개 중 38개가 첫 구간이 된다(합친 판에서 잼).
	var first: Array[Vector2] = []
	for q in entries:
		if map.spawn != Vector2.INF and q.distance_to(map.spawn) < FIRST_R:
			first.append(q)
	var near_max := int(s.get("near_max", 3))
	if plv >= int(s.get("alpha_lv", 5)):
		e_near = minf(e_near, e_clear + float(s.get("near_grown", 14.0)))   # g1.3.218: 자란 뒤엔 입구 바로 둘레만 작은 무리(들판 끝까지 세 마리씩이던 것)
	var f_gap := float(s.get("faction_gap", 30.0))
	var alpha_lv := int(s.get("alpha_lv", 5))
	var lv_max := int(s.get("pack_base", 4)) + maxi(plv - 1, 0) * int(s.get("pack_per_lv", 1))
	if plv <= int(s.get("pack_low_lv", 0)):   # 처음 몇 레벨은 떼가 확 몰려오지 않게
		lv_max = mini(lv_max, int(s.get("pack_low_max", 8)))
	var gap := float(s.get("min_gap", 18.0))
	var mixes: Dictionary = s.get("mix", {})
	var mix_seen := {}   # 구역 → 지금까지 세운 종류별 마리 수
	var safe := float(s.get("safe_r", 12.0))
	var spawn_clear := float(s.get("spawn_clear", 30.0))
	var per_zone := int(s.get("per_zone", 4))
	# g1.3.178 지상 밀도(6단계 월드 설계 「지상 몹 밀도 +50%」): 지도에 적힌 구역별 무리 수·간격에 곱하는 배율 —
	# 구역마다 다른 밀도(거점은 촘촘, 길목은 성김)는 그대로 두고 전체를 함께 올린다. 들판만(던전은 방 구조가 정함)
	# g1.3.218 야영지 둘레 조용히(성훈 님 12-22 「왜 망자들이 바로 근처에 있고 바로 근처에 약탈꾼들이 있고」): 들판 시작점
	# (야영지)에서 camp_calm_r 안은 사람이 지키는 땅 — 약한 짐승(camp_calm_kinds)만 드문드문(무리 사이 camp_calm_gap,
	# 최대 camp_calm_max), 망자·약탈꾼·네임드·정예 표식은 두지 않는다(레벨과 상관없이). 세력 자리 자체는 지도·_mix가 정한다.
	var calm_r := float(s.get("camp_calm_r", 100.0)) if map.id == data.str_of("world.start_map") and map.spawn != Vector2.INF else 0.0   # 야영지가 있는 지도만(수도원·지하 들판도 kind는 field)
	var calm_max := int(s.get("camp_calm_max", 2))
	var calm_gap := float(s.get("camp_calm_gap", 24.0))
	var calm_kinds: Array = s.get("camp_calm_kinds", ["beast", "hound"])
	var pack_k := float(s.get("pack_k", 1.0)) if map.kind == "field" else 1.0
	var gap_k := float(s.get("gap_k", 1.0)) if map.kind == "field" else 1.0
	var out: Array[Dictionary] = []
	var taken: Array[Vector2] = []
	# 1) 보상 표식 둘레(정해진 자리)
	for mk in map.markers_of("reward"):
		var at := MapDef.marker_pos(mk)
		var kind := str(mk.get("reward", ""))
		var mobs: Array = _reward_faction(kind, _fac_at(map, at))
		if kind == "boss" and BOSS_BY_MAP.has(World.base_map_id(map.id)):   # 던전 보스는 아래층(_f2)에 있다
			mobs = BOSS_BY_MAP[World.base_map_id(map.id)]
		if mobs.is_empty():
			match kind:
				"elite_chest":
					mobs = [["brute", "elite"], ["husk", ""], ["husk", ""], ["husk", ""]]
				"named":
					mobs = [["brute", "named"], ["husk", ""], ["husk", ""]]
				"rune_altar":
					mobs = [["lunger", ""], ["lunger", ""], ["lunger", ""]]
				"boss":
					mobs = [["brute", "boss"], ["husk", ""], ["husk", ""], ["lunger", ""]]
		if kind == "named" and NAMED_BY_MAP.has(map.id):
			mobs = NAMED_BY_MAP[map.id]
		if mk.has("mobs"):
			mobs = mk["mobs"]   # 표식이 무리를 직접 정함(g1.3.178)
		if mobs.is_empty():
			continue
		var c := _near_free(nav, at + (Vector2.ZERO if mk.has("face") else Vector2(0, 3.0)), 6.0)
		if c == Vector2.INF:
			continue
		var ed := _dist_to(entries, c)
		var fd := _dist_to(first, c)
		if mk.has("need") or mk.has("flag") or (map.id in PLACED_NAMED_MAPS and (mobs[0] as Array).size() > 2):
			pass   # 이야기·조건이 걸린 무리와 방마다 이름이 정해진 네임드는 그대로 둔다(빠지면 보스 문이 안 열린다)
		elif ed < e_clear and kind != "boss":
			continue   # 입구 바로 앞 보상 무리는 두지 않는다(보스 방은 던전 맨 끝이라 해당 없음)
		elif kind != "boss" and c.distance_to(map.spawn) < calm_r and not map.zone_at(c).has("hold"):
			continue   # 야영지 둘레(camp_calm_r)엔 네임드·정예 표식 무리를 두지 않는다(g1.3.218, 거점은 제 자리)
		elif kind != "boss" and plv < alpha_lv and fd < float(s.get("reward_near", 90.0)):
			# 낮은 레벨: 입구에서 reward_near 안의 네임드·정예 표식 무리는 순위를 떼고 작게(통합판 봇 — 레벨 1이 1분 안에
			# 사슬 상인 네임드·석궁병 곁에서 쓰러짐). 레벨이 alpha_lv에 닿은 뒤 지도에 다시 들어오면 제 순위로.
			mobs = _soften(mobs, near_max + 1, true)
		elif fd < e_near and kind != "boss":
			mobs = _soften(mobs, near_max + 1, false)
		var rp := _pack(nav, rng, c, mobs, str(mk.get("name", "")))
		rp["faction"] = str(mk.get("faction", _fac_at(map, at)))
		if mk.has("stand"):
			_line_up(rp, nav, c, mk["stand"])
		if mk.has("face"):   # 지키는 쪽을 보고 선다(공방의 제7호)
			rp["mobs"][0]["facing"] = deg_to_rad(float(mk["face"]))
		for k: String in ["need", "flag", "foe_name", "ease", "end"]:   # foe_name = 이야기에서 정한 네임드 이름(g1.3.316) · g1.3.178: 조건이 켜져야 서는 무리 · 쓰러뜨리면 켜지는 조건
			if mk.has(k):
				rp[k] = str(mk[k])
		if mk.has("rush"):   # 서자마자 덤벼든다(결정을 덮자 몰려오는 짐승, 부탁 q_s27)
			rp["rush"] = true
		if mk.has("lv"):   # 낮은 땅에 다시 부른 이야기의 적: 그 막의 레벨로 선다
			rp["lv"] = int(mk["lv"])
		out.append(rp)
		taken.append(c)
	# 2) 구역마다 일반 무리
	var cands := _candidates(map, nav, rng)
	cands.append_array(_dense_candidates(map, nav))
	var avoid: Array[Vector2] = [map.spawn]
	var avoid_r: Array[float] = [spawn_clear]
	for t: String in ["lamp", "exit", "walk", "rest"]:
		for mk in map.markers_of(t):
			if t == "lamp" and str(mk.get("hold", "")) != "":
				continue   # g1.3.70: 약탈단이 지키는 등불(거점)은 안전한 원이 아니다 — 되찾은 뒤에야 켜진다
			avoid.append(MapDef.marker_pos(mk))
			avoid_r.append(safe)
	# g1.3.165(성훈 님 지적 1·19번 「사람 바로 곁에 적」): 우리에 갇힌 사람을 뺀 모든 사람(NPC) 둘레는 비운다 — 지하 피난민·광부 야영지도
	var npc_clear := float(s.get("npc_clear", 16.0))
	for at in npc_spots(map):
		avoid.append(at)
		avoid_r.append(npc_clear)
	for mk in map.markers_of("settle"):   # g1.3.201 거점: 등불 빛이 가장 넓어졌을 때 둘레까지 비운다
		avoid.append(MapDef.marker_pos(mk))
		avoid_r.append(float(mk.get("r_lit", mk.get("r", 8.0))) + 8.0)
	for at in entries:
		avoid.append(at)
		avoid_r.append(e_clear)
	if calm_r > 0.0:   # 첫 들판: 이름 있는 적과 싸울 때 곁의 무리가 끼어들지 않게(새 캐릭터가 첫 초소에서 봉화지기와 활잡이 무리를 한꺼번에 맞던 것)
		for mk in map.markers_of("reward"):
			if str(mk.get("reward", "")) == "named":
				avoid.append(MapDef.marker_pos(mk))
				avoid_r.append(float(s.get("named_clear", 24.0)))
	var count_by_zone: Dictionary = {}
	var placed := 0
	# 큰 들판은 후보가 4만 곳이라 싼 거르개부터(g1.3.290): 구역 번호는 찾아 둔 표로, 이미 놓은 무리는 16m 칸으로 묶어 둘레만 본다. 결과는 같다.
	var zone_i := {}
	for i in map.zones.size():
		zone_i[str(map.zones[i].get("id", ""))] = i
	var near_grid := {}
	for t2 in taken:
		_bucket(near_grid, t2)
	for p in cands:
		var z := map.zone_at(p)
		var zi := int(zone_i.get(str(z.get("id", "")), -1)) if not z.is_empty() else 1
		if _camp_zone(map, z):
			continue   # 야영지(들판 첫 구역·camp 표시 구역) 안에는 없음
		var n := int(count_by_zone.get(zi, 0))
		if n >= roundi(float(int(z.get("packs", per_zone)) if not z.is_empty() else per_zone) * pack_k):
			continue
		var bad := false
		var zsafe := float(z.get("safe", safe)) if not z.is_empty() else safe
		for i in avoid.size():
			if p.distance_to(avoid[i]) < minf(avoid_r[i], zsafe if avoid_r[i] == safe else avoid_r[i]):
				bad = true
				break
		if bad:
			continue
		# g1.3.69: 구역마다 무리 밀도(gap = 무리 사이 거리, packs = 무리 수)를 따로 적을 수 있다 —
		# 들판 새 지역은 좁아(목책 반지름 12m) 기본 20m 간격으로는 무리가 0~1개만 섰다. 거점·좁은 길목은 촘촘하게.
		var g := (float(z.get("gap", gap)) if not z.is_empty() else gap) * gap_k
		# 거점(hold — 무리를 다 쓰러뜨리면 풀려나는 목책·광산)은 제 세력 그대로: 거점 자리는 지도가 야영지에서 떨어뜨려 놓는다
		var calm := calm_r > 0.0 and p.distance_to(map.spawn) < calm_r and not z.has("hold")
		if calm:
			g = maxf(g, calm_gap)
		if _crowded(near_grid, p, g):
			continue
		if map.kind == "field" and _rival_near(out, group_of(str(z.get("faction", map.faction))), p, f_gap if map.watch.is_empty() else minf(f_gap, 14.0)):   # 보루는 징발군과 수비대가 맞붙은 곳이라 먼저 놓인 쪽이 상대 방을 비우지 않게(g1.3.339)
			continue
		count_by_zone[zi] = n + 1
		# 들판은 구역마다 순서대로, 던전(구역 하나에 몇 무리뿐)은 지도 전체 순서로 돌려 큰 떼만 몰리지 않게.
		# g1.3.61: 구역(또는 지도)에 적 집단(faction)이 적혀 있으면 그 집단의 조합 — 인간 약탈단·광산·룬 공방·작은 심연
		var fac := str(z.get("faction", map.faction)) if not z.is_empty() else map.faction
		var plan := _mix_faction(fac, n if map.kind == "field" else placed)
		if plan.is_empty():
			plan = _mix(zi, n) if map.kind == "field" else _mix(3, placed)
		placed += 1
		var mobs: Array = plan["mobs"]
		var mix_id := "%s.%s" % [map.id, z.get("id", "")]
		if mixes.has(mix_id) and not calm:
			mobs = _remix(mobs, mixes[mix_id], mix_seen.get_or_add(mix_id, {}))
		var near := _dist_to(first, p) < e_near
		if calm:
			mobs = _calm(mobs, calm_max, calm_kinds)
			fac = "beasts"
		elif map.kind == "field":
			if near:
				mobs = _soften(mobs, near_max, true)
			elif plv < alpha_lv or mobs.size() > lv_max:
				mobs = _soften(mobs, lv_max, plv < alpha_lv)
		var pk := _pack(nav, rng, p, mobs, "")
		pk["near"] = (near or calm) and map.kind == "field"
		pk["grow"] = not (map.kind == "field" and near) and not calm and not z.has("hold") and fac != "levy"   # 징발군은 조의 크기가 정해져 있다
		pk["wander"] = float(plan.get("wander", 0.0))
		pk["faction"] = fac
		if fac == "levy":
			pk["share"] = data.num("troops.share")
		out.append(pk)
		_bucket(near_grid, p)
	return _gathered(out, map, s, nav, rng, lv_max)


## 적이 강한 곳일수록 무리가 크다(g1.3.395). 크기 = spawn.pack_grow의 base + per_lv × 구역 레벨(from_lv부터, cap까지).
## 먼저 같은 구역·같은 집단의 이웃 무리를 whole마리까지 모으고, 나머지는 보통 적을 더 세워 채운다. 더 세운 만큼 보통 적 한 마리의
## 몫(share: 경험치·장비·빛)을 나누므로 들판 전체에서 얻는 것은 그대로다. 던전(g1.3.400)은 방마다 서너 마리뿐이라 방 옆 무리(near 안)만
## 모으고, 무리 하나가 whole마리 몫까지 준다. 좁은 곳은 cap_by로 끝을 낮춘다. 주인공이 낮은 레벨로 들어오면 lv_max까지만 커진다.
## 입구 둘레·야영지 둘레·거점·이야기 무리·보상 무리는 모으지 않는다(grow 표시가 없음).
static func _gathered(packs: Array[Dictionary], map: MapDef, s: Dictionary, nav: NavGrid, rng: Rng, lv_max: int) -> Array[Dictionary]:
	var cfg: Dictionary = s.get("pack_grow", {})
	if cfg.is_empty():
		return packs
	var lvs: Dictionary = GameData.zone_levels().get(map.id, {})
	var base := World.base_map_id(map.id)
	var whole_map: Vector2i = GameData.map_levels().get(map.id, GameData.map_levels().get(base, Vector2i.ZERO))
	if map.id != base:
		whole_map.x = whole_map.y   # 아래층은 높은 쪽 레벨(World.map_lv_range)
	var deep := map.kind != "field"
	var cap := float(cfg["cap"])   # 좁은 곳은 끝을 낮춘다(cap_by: 지도 id의 앞머리 → 끝)
	for head: String in cfg.get("cap_by", {}):
		if map.id.begins_with(head):
			cap = minf(cap, float(cfg["cap_by"][head]))
	var reach := float(cfg["near"]) if lvs.is_empty() else INF   # 방으로 나뉜 곳은 옆 무리만 모은다(먼 방이 비지 않게)
	var out: Array[Dictionary] = []
	var used := {}
	for i in packs.size():
		if used.has(i):
			continue
		var pk := packs[i]
		var zid := str(map.zone_at(pk["at"]).get("id", ""))
		var band: Vector2i = lvs.get(zid, whole_map)
		var lv := (band.x + band.y) * 0.5
		if not bool(pk.get("grow", false)) or lv < float(cfg["from_lv"]):
			out.append(pk)
			continue
		var want := mini(roundi(minf(float(cfg["base"]) + float(cfg["per_lv"]) * lv, cap)), lv_max)
		var whole := mini(want, int(cfg["whole"]))
		var specs: Array = _specs_of(pk)
		while specs.size() < whole:
			var j := _nearest_kin(packs, used, i, zid, map, reach)
			var sum := specs.size() + ((packs[j]["mobs"] as Array).size() if j >= 0 else 0)
			if j < 0 or sum > want or sum - whole > whole - specs.size():   # 보태면 더 벗어난다
				break
			used[j] = true
			specs.append_array(_specs_of(packs[j]))
		var plain := specs.filter(func(m: Array) -> bool: return str(m[1]) == "")
		var extra := want - specs.size() if not plain.is_empty() else 0
		for k in extra:
			specs.append(plain[k % plain.size()])
		if specs.size() > (pk["mobs"] as Array).size():
			var big := _pack(nav, rng, pk["at"], specs, str(pk["label"]))
			_spread(nav, big["mobs"], pk["at"])
			big["near"] = false
			big["wander"] = 0.0   # 떼가 함께 서성이면 길을 막고 서로 얽힌다
			big["faction"] = pk["faction"]
			# 던전은 방마다 서너 마리뿐이라, 다 모은 열 마리 몫(whole)까지는 그대로 준다(기획 셈의 무리 하나 = 10마리 몫)
			var worth := maxi(plain.size(), whole - (specs.size() - extra - plain.size())) if deep else plain.size()
			big["share"] = minf(float(worth) / float(plain.size() + maxi(extra, 0)), 1.0)
			pk = big
		out.append(pk)
	return out


## 좁은 방에 큰 무리를 세우면 벽에 막힌 자리들이 한 점으로 몰린다: 겹친 적을 가운데에서 바깥으로 돌아 나가며 빈 곳에 다시 세운다
## (가운데에서 곧장 보이는 곳만, 벽 너머 방으로는 안 넘어간다). 빈 곳이 없으면 선 자리 그대로 둔다.
static func _spread(nav: NavGrid, mobs: Array, c: Vector2) -> void:
	var put: Array[Vector2] = []
	for m: Dictionary in mobs:
		var at: Vector2 = m["at"]
		var k := 0
		while k < 90 and not _roomy(put, at):
			k += 1
			var q := c + Vector2.from_angle(float(k) * 2.4) * (0.9 * sqrt(float(k)))   # 해바라기 씨 차례, 90번째가 8.5m
			if nav.walkable(q) and nav.line_clear(c, q) and _roomy(put, q):
				at = q
		m["at"] = at
		put.append(at)


static func _roomy(put: Array[Vector2], p: Vector2) -> bool:
	for q in put:
		if p.distance_squared_to(q) < 1.0:
			return false
	return true


static func _specs_of(pk: Dictionary) -> Array:
	return (pk["mobs"] as Array).map(func(m: Dictionary) -> Array: return [m["kind"], m["rank"]])


## i번 무리와 같은 구역·같은 집단이면서 아직 안 모은 가장 가까운 무리(없으면 -1). 앞 번호는 이미 제자리를 잡았다.
static func _nearest_kin(packs: Array[Dictionary], used: Dictionary, i: int, zid: String, map: MapDef, reach: float) -> int:
	var best := -1
	var best_d := reach * reach
	for j in range(i + 1, packs.size()):
		var q := packs[j]
		if used.has(j) or not bool(q.get("grow", false)) or q["faction"] != packs[i]["faction"]:
			continue
		var d := (q["at"] as Vector2).distance_squared_to(packs[i]["at"])
		if d < best_d and str(map.zone_at(q["at"]).get("id", "")) == zid:
			best = j
			best_d = d
	return best


const NEAR_CELL := 16.0

static func _bucket(grid: Dictionary, p: Vector2) -> void:
	var k := Vector2i((p / NEAR_CELL).floor())
	if not grid.has(k):
		grid[k] = PackedVector2Array()
	var arr: PackedVector2Array = grid[k]
	arr.append(p)
	grid[k] = arr


## g 안에 이미 놓은 무리가 있나.
static func _crowded(grid: Dictionary, p: Vector2, g: float) -> bool:
	var a := Vector2i(((p - Vector2(g, g)) / NEAR_CELL).floor())
	var b := Vector2i(((p + Vector2(g, g)) / NEAR_CELL).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for q: Vector2 in grid.get(Vector2i(x, y), PackedVector2Array()):
				if p.distance_to(q) < g:
					return true
	return false


## 적 집단의 편(g1.3.218): 짐승 · 망자 · 약탈단 … 빈 집단(옛 구역 순서 규칙) = 망자.
static func group_of(fac: String) -> String:
	match fac:
		"beasts", "strays", "scavengers", "glade":
			return "beasts"
		"", "dead", "sunken", "post":
			return "dead"
	return fac


## 대사·이름을 고르는 집단 이름(들판 배치용으로 잘게 나눈 이름을 옛 이름으로).
static func voice_of(fac: String) -> String:
	match fac:
		"strays", "scavengers", "glade", "bridled":
			return "beasts"
		"dead", "sunken", "post":
			return ""
	return fac


## 다른 편 무리가 gap 안에 있나(g1.3.218, 성훈 님 12-22 「왜 망자들이 바로 근처에 있고 바로 근처에 약탈꾼들이 있고」).
static func _rival_near(packs: Array[Dictionary], group: String, p: Vector2, gap: float) -> bool:
	for pk in packs:
		if group_of(str(pk.get("faction", ""))) != group and p.distance_to(pk["at"] as Vector2) < gap:
			return true
	return false
const FIRST_R := 40.0   ## 시작점에서 이 안의 입구만 「첫 구간」을 연다


## 무리를 줄이고 순하게(g1.3.203): 최대 n마리, strip이면 정예·네임드 순위를 떼고 우두머리를 들개로.
## 우두머리는 strip이 아니어도 들개로(입구 가까운 보상 무리 — 순위는 남겨 보상은 그대로).
static func _soften(mobs: Array, n: int, strip: bool) -> Array:
	var out: Array = []
	for spec: Array in mobs:
		if out.size() >= maxi(n, 1):
			break
		var kind := str(spec[0])
		var rank := str(spec[1])
		if kind == "beast_alpha" and (strip or rank != "named"):   # 이름 있는 짐승은 제 몸을 지킨다
			kind = "hound"
		if strip and (rank == "elite" or rank == "named"):
			rank = ""
		out.append([kind, rank])
	return out


## 무리의 크기와 우두머리 자리는 그대로 두고 종류를 구역의 비율(spawn.mix)에 맞춘다. 가장 모자란 종류가 무리의 앞자리를 제 비율만큼 채우고 다음으로 모자란
## 종류가 나머지를 채워, 무리마다 주인이 다르고 구역 전체로는 비율이 맞는다. 우두머리 자리는 몸이 큰 종류가 먼저 갖는다.
static func _remix(mobs: Array, mix: Dictionary, seen: Dictionary) -> Array:
	var total := float(mobs.size())
	for k: String in seen:
		total += float(seen[k])
	var plain := 0
	for spec: Array in mobs:
		plain += int(str(spec[1]) == "")
	var out: Array = []
	var lead := ""
	var left := 0
	for spec: Array in mobs:
		var rank := str(spec[1])
		var kind := ""
		if rank == "":
			if left <= 0:
				lead = _lagging(mix, seen, total, lead)
				left = 1 if BIG_KINDS.has(lead) else maxi(1, roundi(plain * maxf(LEAD_SHARE, float(mix[lead]))))
			kind = lead
			left -= 1
		else:
			for k: String in mix:
				if BIG_KINDS.has(k):
					kind = k
			if kind == "":
				kind = _lagging(mix, seen, total, "")
		seen[kind] = float(seen.get(kind, 0.0)) + 1.0
		out.append([kind, rank])
	return out


## 비율보다 가장 모자란 종류. not_this = 방금 채운 종류(다른 종류가 있으면 이어서 고르지 않는다).
static func _lagging(mix: Dictionary, seen: Dictionary, total: float, not_this: String) -> String:
	var best := not_this
	var far := -INF
	for k: String in mix:
		var lack := float(mix[k]) * total - float(seen.get(k, 0.0))
		if lack > far and (k != not_this or mix.size() == 1):
			far = lack
			best = k
	return best


## 야영지 둘레 무리(g1.3.218): 최대 n마리, 약한 짐승 종류(kinds)가 아니면 첫 종류로 바꾸고 순위를 뗀다.
static func _calm(mobs: Array, n: int, kinds: Array) -> Array:
	var out: Array = []
	for spec: Array in mobs:
		if out.size() >= maxi(n, 1) or kinds.is_empty():
			break
		var kind := str(spec[0])
		if not kinds.has(kind):
			kind = str(kinds[0])
		out.append([kind, ""])
	return out


static func _dist_to(spots: Array[Vector2], p: Vector2) -> float:
	var best := INF
	for q in spots:
		best = minf(best, p.distance_to(q))
	return best


## 입구 자리(g1.3.203): 시작점 · 지도 출구(던전 입구·층 계단·지하 굴) · 쉼터 · 등불(지키는 거점 등불 빼고) ·
## 야영지·거점 문(camp_gate·gate 표지) · 야영지 구역(들판 첫 구역·camp 표시)이 바깥과 이어지는 틈.
static func entrance_spots(map: MapDef, nav: NavGrid) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if map.id.begins_with("test_"):
		return out   # 시험용 빈 지도(주인공이 시작점에 선 채 적을 바로 곁에 놓는 단위 시험들) — 입구 규칙은 시험에서 직접 놓는다
	if map.spawn != Vector2.INF:
		out.append(map.spawn)
	# 등불은 던전에서만 입구(밝힌 등불에서 다시 시작) — 들판 등불은 길가 쉼터라 safe_r로 충분하고, 입구로 치면 들판 대부분이 「첫 구간」이 된다
	for t: String in (["exit", "rest", "lamp"] if map.kind != "field" else ["exit", "rest", "walk"]):
		for mk in map.markers_of(t):
			if t == "lamp" and str(mk.get("hold", "")) != "":
				continue
			out.append(MapDef.marker_pos(mk))
	for lm: Dictionary in map.landmarks:
		var look := str(lm.get("look", ""))
		if look == "camp_gate" or look.contains("town_gate") or bool(lm.get("entrance", false)):
			var at: Array = lm.get("at", [])
			if at.size() == 2:
				out.append(Vector2(float(at[0]), float(at[1])))
	# 야영지 구역의 틈: 구역 안 걷는 자리 중 3m 옆이 걷는 바깥 자리 → 8m 안에 겹치면 하나로
	if map.kind == "field" and not map.zones.is_empty():
		# 야영지 구역 바닥을 두른 상자만 훑는다(칸 자리는 지도 전체를 훑던 것과 같게 2m 격자에 맞춤)
		var b := Rect2()
		for z in map.zones:
			if _camp_zone(map, z):
				for s in map.areas:
					if s.id != "" and (z["areas"] as PackedStringArray).has(s.id):
						b = s.bbox if b.size == Vector2.ZERO else b.merge(s.bbox)
		b.position = map.bounds.position + ((b.position - map.bounds.position) / 2.0).floor() * 2.0
		var y := b.position.y + 1.0
		while y < b.end.y:
			var x := b.position.x + 1.0
			while x < b.end.x:
				var p := Vector2(x, y)
				if nav.walkable(p) and _camp_zone(map, map.zone_at(p)):
					for d: Vector2 in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
						var q := p + d
						if nav.walkable(q) and not _camp_zone(map, map.zone_at(q)):
							if _dist_to(out, q) > 8.0:
								out.append(q)
							break
				x += 2.0
			y += 2.0
	return out


## 야영지 구역인가: camp 표시, 또는 무리 수(packs)를 적지 않은 들판 첫 구역.
## 새 들판의 여러 장은 첫 구역도 싸우는 땅이다(12-23: 바라크 거리·장인 거리·광석장 등 여섯 곳이 야영지로 잘못 읽혀 텅 비어 있었다).
static func _camp_zone(map: MapDef, z: Dictionary) -> bool:
	if z.is_empty():
		return false
	return bool(z.get("camp", false)) or (map.kind == "field" and not z.has("packs") and map.zones.find(z) == 0)


## 구역 번호(1부터) · 그 구역 몇 번째 무리 → {"mobs": 구성, "wander": 배회 반지름(0 = 제자리)}.
## g1.3.27: 지상 앞 구역(1·2)의 일반 무리 = 밤짐승 떼(바이블 2 「지상 = 덜 뒤틀린 짐승」, 대조표 F-11).
## 룬 감염자는 지하에서 올라온 폐허·제단 둘레(보상 표식 무리)와 성벽·고원(3·4구역)·던전에 남는다.
## g1.3.38: 늘 3~4마리 무리만 서 있던 것(성훈 님 12-16 「무조건 4마리씩 뭉쳐 있다」) → 참고작처럼 크기를 섞는다:
##   큰 떼(6~8) · 보통 무리(3~4) · 둘이 함께 배회 · 혼자 배회. 구역 안 순서마다 돌아가며 고른다.
static func _mix(zi: int, n: int) -> Dictionary:
	var B := ["beast", ""]
	var H := ["husk", ""]
	var L := ["lunger", ""]
	var D := ["hound", ""]          # g1.3.129 잿빛 들개(마른 들개 무리, 빠름)
	var C := ["carrion_crow", ""]   # g1.3.129 시체 까마귀(위에서 내리꽂음)
	if zi <= 1:
		match n % 6:
			0: return {"mobs": [D, D, D]}
			1: return {"mobs": [B], "wander": 9.0}
			2: return {"mobs": [D, D, B, B, B, B]}
			3: return {"mobs": [C, C], "wander": 8.0}
			4: return {"mobs": [B, B, B, B]}
			_: return {"mobs": [D, D], "wander": 9.0}
	if zi == 2:
		match n % 6:
			0: return {"mobs": [B, B, B, B, D, D, D]}
			1: return {"mobs": [H, H, H, L]}
			2: return {"mobs": [H], "wander": 8.0}
			3: return {"mobs": [C, C, C], "wander": 9.0}
			4: return {"mobs": [["beast_alpha", "elite"], D, D, B]}
			_: return {"mobs": [B, B, B, B]}
	var P := ["husk_priest", ""]   # g1.3.129 룬 사제 망자(뒤에서 꺼진 룬 덩이를 던짐)
	match n % 6:
		0: return {"mobs": [H, H, H, H, H, H, H, L]}
		1: return {"mobs": [["brute", "elite"], H, H, P]}
		2: return {"mobs": [L], "wander": 8.0}
		3: return {"mobs": [H, H, L, L, P]}
		4: return {"mobs": [P, P, H, H, H]}
		_: return {"mobs": [H, H], "wander": 7.0}


## 보상 표식 자리의 적 집단: 그 자리 구역의 faction → 없으면 지도의 faction.
static func _fac_at(map: MapDef, at: Vector2) -> String:
	var z := map.zone_at(at)
	if not z.is_empty() and str(z.get("faction", "")) != "":
		return str(z["faction"])
	return map.faction


## 보상 표식 무리를 적 집단에 맞춘다(g1.3.61): 약탈단 목책의 네임드 = 노예상 우두머리, 작은 심연 보스 = 뒤틀린 거구.
## 빈 배열 = 집단 없음(옛 규칙: 거구·망자·뛰어드는 자).
static func _reward_faction(kind: String, fac: String) -> Array:
	var tbl := {
		"beasts": {"elite_chest": [["beast_alpha", "elite"], ["hound", ""], ["hound", ""], ["beast", ""]],
			"named": [["beast_alpha", "named"], ["hound", ""], ["hound", ""], ["hound", ""], ["carrion_crow", ""]],
			"rune_altar": [["carrion_crow", ""], ["carrion_crow", ""], ["carrion_crow", ""], ["hound", ""]],
			"boss": [["beast_alpha", "boss"], ["hound", ""], ["hound", ""], ["beast", ""]]},
		"raiders": {"elite_chest": [["slaver", "elite"], ["raider", ""], ["xbow", ""], ["chain_hound", ""]],
			"named": [["slaver", "named"], ["xbow", ""], ["raider", ""], ["chain_hound", ""], ["thrall", ""]],
			"rune_altar": [["thrall", ""], ["thrall", ""], ["xbow", ""], ["raider", ""]],
			"boss": [["slaver", "boss"], ["raider", ""], ["raider", ""], ["thrall", ""]]},
		"miners": {"elite_chest": [["brute", "elite"], ["miner", ""], ["miner", ""], ["miner", ""]],
			"named": [["brute", "named"], ["miner", ""], ["crawler", ""], ["crawler", ""]],
			"rune_altar": [["crawler", ""], ["crawler", ""], ["crawler", ""]],
			"boss": [["brute", "boss"], ["miner", ""], ["miner", ""], ["crawler", ""]]},
		"vault": {"elite_chest": [["warden", "elite"], ["warden", ""], ["drone", ""], ["resonator", ""]],
			"named": [["warden", "named"], ["drone", ""], ["drone", ""], ["resonator", ""]],
			"rune_altar": [["drone", ""], ["drone", ""], ["resonator", ""]],
			"boss": [["warden", "boss"], ["warden", ""], ["husk", ""], ["husk", ""]]},
		"abbey": {"elite_chest": [["lamp_husk", "elite"], ["husk", ""], ["husk", ""], ["lunger", ""]],
			"named": [["brute", "named"], ["lamp_husk", ""], ["lamp_husk", ""], ["husk", ""], ["husk", ""]],
			"rune_altar": [["husk_priest", ""], ["lamp_husk", ""], ["husk", ""], ["husk", ""]]},
		"bridled": {"elite_chest": [["beast_alpha", "elite"], ["bridled", ""], ["bridled", ""], ["bridled", ""], ["bridled", ""]],
			"named": [["beast_alpha", "named"], ["bridled", ""], ["bridled", ""], ["bridled", ""], ["bridled", ""]],
			"rune_altar": [["bridled", ""], ["bridled", ""], ["bridled", ""], ["bridled", ""]]},
		"levy": {"elite_chest": _squad(4, 2, 1, 1, true),
			"named": [["levy_chief", "named"], ["levy_shield", ""], ["levy_shield", ""], ["levy_shield", ""], ["levy_shield", ""], ["levy_bow", ""], ["levy_bow", ""], ["levy_draw", ""]],
			"rune_altar": _squad(4, 3, 0, 2)},
		"garrison": {"elite_chest": [["faceless_shield", "elite"], ["garrison_husk", ""], ["garrison_husk", ""], ["garrison_husk", ""], ["garrison_archer", ""], ["garrison_archer", ""]],
			"named": [["faceless_shield", "named"], ["garrison_husk", ""], ["garrison_husk", ""], ["garrison_archer", ""]],
			"rune_altar": [["garrison_husk", ""], ["garrison_husk", ""], ["garrison_archer", ""]]},
		"crown": {"elite_chest": [["crown_shield", "elite"], ["crown_shield", ""], ["crown_spear", ""], ["crown_spear", ""], ["crown_bow", ""], ["crown_bow", ""]],
			"named": [["crown_spear", "named"], ["crown_shield", ""], ["crown_spear", ""], ["crown_spear", ""], ["crown_bow", ""]],
			"rune_altar": [["crown_shield", ""], ["crown_spear", ""], ["crown_bow", ""], ["crown_bow", ""]]},
		"rift": {"elite_chest": [["rift_brute", "elite"], ["shardling", ""], ["shardling", ""], ["rift_beast", ""]],
			"named": [["rift_brute", "named"], ["resonant", ""], ["rift_beast", ""], ["shardling", ""]],
			"rune_altar": [["resonant", ""], ["resonant", ""], ["rift_beast", ""], ["shardling", ""]],
			"boss": [["rift_brute", "boss"], ["shardling", ""], ["shardling", ""], ["rift_beast", ""], ["rift_beast", ""]]},
	}
	fac = "abbey" if fac.begins_with("abbey") else fac
	fac = "beasts" if group_of(fac) == "beasts" else fac
	if not tbl.has(fac):
		return []
	return (tbl[fac] as Dictionary).get(kind, []) as Array


## 적 집단별 조합(g1.3.61). 빈 사전 = 집단 없음(옛 구역 순서 규칙). 크기를 섞는 규칙(g1.3.38)은 같다.
## raiders = 룬을 악용하는 인간 약탈단(약탈자·노예상 + 룬 사슬에 묶인 노예) · miners = 무너진 광산(광부 망자·갱도를 기는 자) ·
## vault = 가라앉은 룬 공방(잠식된 파수병·룬 박힌 거구) · rift = 작은 심연(뒤틀린 짐승·결정 망자·뒤틀린 거구)
static func _mix_faction(fac: String, n: int) -> Dictionary:
	# g1.3.129: 집단마다 새 종류(들개·까마귀·우두머리 / 석궁수·사냥개 / 드론·공명 기계 / 공명체)를 섞어 6가지 짜임 —
	# 같은 짜임이 이웃 무리에 겹치지 않게 순서대로 돈다(참고작: 근접 떼 + 원거리 + 돌진 + 자폭이 섞인 무리).
	match fac:
		"strays":   # 야영지 가까운 들의 약한 짐승(g1.3.218) = 옛 첫 구역 짜임
			return _mix(1, n)
		"dead":     # 성벽 안 · 꺼진 화로 고원의 망자(g1.3.218) = 옛 3·4구역 짜임
			return _mix(3, n)
		"scavengers":   # 싸움이 지나간 빈 땅에 남은 것(g1.3.218): 까마귀와 굶은 들개 몇
			var SC := ["carrion_crow", ""]
			var SD := ["hound", ""]
			return {"mobs": [SC, SC, SC], "wander": 8.0} if n % 2 == 0 else {"mobs": [SD, SD, SC, SC], "wander": 7.0}
		"post":     # 첫 초소의 죽은 군사들(g1.3.353, 대본 q_m02b): 장창조와 활잡이 하나둘. 방패병은 외성 보루에만 있다
			var PH := ["garrison_husk", ""]
			var PA := ["garrison_archer", ""]
			match n % 4:
				0: return {"mobs": [PH, PH, PH, PA]}
				1: return {"mobs": [PH, PH, PH, PH], "wander": 5.0}
				2: return {"mobs": [PH, PH, PA, PA]}
				_: return {"mobs": [PH, PH, PH, PH, PA]}
		"sunken":   # 가라앉은 마을 사람들(g1.3.218): 우물가에 모인 떼 · 제 집을 찾아 서성이는 둘셋 · 룬을 붙든 사제
			var VH := ["husk", ""]
			var VL := ["lunger", ""]
			var VP := ["husk_priest", ""]
			match n % 5:
				0: return {"mobs": [VH, VH, VH, VH, VH, VL], "wander": 3.0}
				1: return {"mobs": [VH, VH, VH], "wander": 9.0}
				2: return {"mobs": [VP, VH, VH, VH, VH]}
				3: return {"mobs": [VH, VH, VL, VL], "wander": 5.0}
				_: return {"mobs": [["brute", "elite"], VH, VH, VP]}
		"beasts":
			var H := ["hound", ""]
			var B := ["beast", ""]
			var T := ["rift_beast", ""]
			var C := ["carrion_crow", ""]
			match n % 6:
				0: return {"mobs": [H, H, H, H, H]}
				1: return {"mobs": [C, C, C], "wander": 8.0}
				2: return {"mobs": [["beast_alpha", "elite"], B, B, H, H]}
				3: return {"mobs": [H, H], "wander": 9.0}
				4: return {"mobs": [B, B, B, T, T]}
				_: return {"mobs": [H, H, H, C, C]}
		"glade":   # 빛 결정 숲: 새는 빛을 마신 짐승. 결정이 돋은 놈이 무리의 앞에 서고, 결정 망자는 짐승이 물어 온 것
			var GH := ["hound", ""]
			var GB := ["beast", ""]
			var GR := ["rift_beast", ""]
			var GS := ["shardling", ""]
			match n % 6:
				0: return {"mobs": [GR, GB, GB, GB]}
				1: return {"mobs": [GH, GH, GH, GH, GR]}
				2: return {"mobs": [GS, GS, GS], "wander": 7.0}
				3: return {"mobs": [["beast_alpha", "elite"], GH, GH, GB]}
				4: return {"mobs": [GR, GR, GS, GS]}
				_: return {"mobs": [GB, GB, GB, GH, GH], "wander": 8.0}
		"bridled":   # 이벤이 굴레를 씌운 짐승: 줄에 매여 줄지어 다닌다(서성이는 폭이 좁다)
			var BC := ["bridled", ""]
			var BB := ["hound", ""]   # 굴레에 끌려온 야윈 개
			match n % 4:
				0: return {"mobs": [BC, BC, BC, BC], "wander": 3.0}
				1: return {"mobs": [["beast_alpha", "elite"], BC, BC, BB]}
				2: return {"mobs": [BB, BB, BB, BC, BC], "wander": 2.5}
				_: return {"mobs": [BC, BC, BB, BB, BB]}
		"raiders":
			var R := ["raider", ""]
			var T := ["thrall", ""]
			var X := ["xbow", ""]
			var D := ["chain_hound", ""]
			match n % 6:
				0: return {"mobs": [R, R, X, T, T]}
				1: return {"mobs": [["slaver", "elite"], D, D, T, R]}
				2: return {"mobs": [X, X, R], "wander": 6.0}
				3: return {"mobs": [D, D, R], "wander": 9.0}
				4: return {"mobs": [R, R, R, X]}
				_: return {"mobs": [T, T, T, R, X], "wander": 6.0}
		"levy":
			# 여섯째 징발군(g1.3.434): 어느 조나 방패가 앞줄, 조장이 하나. 짜임만 다르다 — 무리가 아니라 조로 읽히게
			match n % 5:
				0: return {"mobs": _squad(4, 3, 1, 1)}
				1: return {"mobs": _squad(5, 2, 2, 0)}
				2: return {"mobs": _squad(4, 2, 0, 1) + [["levy_clerk", ""]]}   # 뽑은 룬을 적는 조: 기록병이 옆 조로 달아난다
				3: return {"mobs": _squad(3, 5, 0, 0)}
				_: return {"mobs": _squad(5, 3, 1, 2)}
		"garrison":
			# 수비대(g1.3.336): 방패를 앞에, 장창과 활을 뒤에 둔 근무조. 나팔이 울리면 조째로 자리를 바꾼다
			var H := ["garrison_husk", ""]
			var A := ["garrison_archer", ""]
			var S := ["faceless_shield", ""]
			match n % 6:
				0: return {"mobs": [S, H, H, H, A, A]}
				1: return {"mobs": [H, H, H, H, H, H]}
				2: return {"mobs": [S, S, A, A, A]}
				3: return {"mobs": [H, H, H, A]}
				4: return {"mobs": [["faceless_shield", "elite"], S, H, H, H, A]}
				_: return {"mobs": [S, H, H, H, H, H, A]}
		"crown":
			# 잿빛 왕관(g1.3.660): 대성당을 지키는 사람들. 문짝 하나를 세워 길을 막고 그 옆으로 창살이 나온다. 활은 늘 뒤에 둘
			var D := ["crown_shield", ""]
			var P := ["crown_spear", ""]
			var B := ["crown_bow", ""]
			match n % 5:
				0: return {"mobs": [D, P, P, B, B]}
				1: return {"mobs": [D, D, P, P, P]}
				2: return {"mobs": [P, P, P, P, B, B]}
				3: return {"mobs": [D, D, D, B, B]}
				_: return {"mobs": [["crown_shield", "elite"], D, P, P, P, B]}
		"abbey":
			# 꺼진 등불 수도원 바깥(g1.3.211): 불빛을 찾아 헤매는 재 떼(10~12)를 돌아다니며 쓸어 버린다. 사이사이 버티는 무리
			var H := ["husk", ""]
			var L := ["lunger", ""]
			var K := ["lamp_husk", ""]
			var C := ["carrion_crow", ""]
			var A := ["ash_husk", ""]
			var R := ["ash_runner", ""]
			match n % 6:
				0: return {"mobs": [K, A, A, A, A, A, A, A, R, R], "wander": 5.0}
				1: return {"mobs": [C, C, C], "wander": 8.0}
				2: return {"mobs": [A, A, A, A, A, A, A, A, R, R, R, R]}
				3: return {"mobs": [K, L, L], "wander": 6.0}
				4: return {"mobs": [["brute", "elite"], H, A, A, A, A, A]}
				_: return {"mobs": [H, H, A, A, A, A, A, R], "wander": 7.0}
		"abbey_house":
			# 먹고 자던 방: 하던 일을 되풀이하는 수도자 떼. 등불지기가 곁에 서면 서두른다
			var H := ["husk", ""]
			var L := ["lunger", ""]
			var K := ["lamp_husk", ""]
			var A := ["ash_husk", ""]
			var R := ["ash_runner", ""]
			match n % 5:
				0: return {"mobs": [K, H, H, A, A, A, A, A]}
				1: return {"mobs": [L, L, R, R, R, R]}
				2: return {"mobs": [K, H, H], "wander": 5.0}
				3: return {"mobs": [["lamp_husk", "elite"], H, A, A, A, A]}
				_: return {"mobs": [A, A, A, A, A, A, A, R, R]}
		"abbey_rune":
			# 등불·룬을 다루던 자리: 룬을 던지는 수도자(원거리)를 등불지기가 받친다
			var H := ["husk", ""]
			var P := ["husk_priest", ""]
			var K := ["lamp_husk", ""]
			var L := ["lunger", ""]
			var A := ["ash_husk", ""]
			var R := ["ash_runner", ""]
			match n % 6:
				0: return {"mobs": [P, A, A, A, A, A, A, K]}
				1: return {"mobs": [K, K, L, L]}
				2: return {"mobs": [P, P, H, H]}
				3: return {"mobs": [["brute", "elite"], K, A, A, A, A]}
				4: return {"mobs": [A, A, A, A, A, A, R, R, R, P]}
				_: return {"mobs": [K, H, H], "wander": 6.0}
		"miners":
			var M := ["miner", ""]
			var C := ["crawler", ""]
			match n % 5:
				0: return {"mobs": [M, M, M, M, C]}
				1: return {"mobs": [C, C, C]}
				2: return {"mobs": [["brute", "elite"], M, M]}
				3: return {"mobs": [M], "wander": 7.0}
				_: return {"mobs": [M, M, C, C, C, M]}
		"vault":
			var W := ["warden", ""]
			var D := ["drone", ""]
			var Z := ["resonator", ""]
			var H := ["husk", ""]
			match n % 6:
				0: return {"mobs": [W, W, D]}
				1: return {"mobs": [["warden", "elite"], D, D, Z]}
				2: return {"mobs": [Z, Z, Z, W]}
				3: return {"mobs": [D, D], "wander": 6.0}
				4: return {"mobs": [W, W, Z, Z]}
				_: return {"mobs": [H, H, H, W, D]}
		"rift":
			var B := ["rift_beast", ""]
			var S := ["shardling", ""]
			var O := ["resonant", ""]
			match n % 6:
				0: return {"mobs": [B, B, B, B, B]}
				1: return {"mobs": [["rift_brute", "elite"], S, S, O]}
				2: return {"mobs": [O, O, O, S]}
				3: return {"mobs": [B, B], "wander": 9.0}
				4: return {"mobs": [S, S, O, O, B]}
				_: return {"mobs": [S, S, S], "wander": 6.0}
	return {}


static func _pack(nav: NavGrid, rng: Rng, c: Vector2, mobs: Array, label: String) -> Dictionary:
	var list: Array = []
	var face := rng.range_f(-PI, PI)
	for i in mobs.size():
		var spec: Array = mobs[i]
		var at := c
		if i > 0:
			# 안쪽 고리 5자리, 다음 고리 8자리, 그 밖은 셋째 고리(큰 떼가 한 덩어리로 겹치지 않게)
			var ring := 0 if i <= 5 else (1 if i <= 13 else (2 if i <= 25 else 3))
			var first: int = [1, 6, 14, 26][ring]
			var slots := mini(mobs.size() - first, [5, 8, 12, 99][ring])
			var k := i - first
			var a := TAU * float(k) / float(maxi(slots, 1)) + rng.range_f(-0.4, 0.4) + float(ring) * 0.5
			var dist := rng.range_f(1.6, 2.8) if ring == 0 else rng.range_f(3.2, 4.2) + 1.4 * float(ring - 1)
			var q := _near_free(nav, c + Vector2.from_angle(a) * dist, 2.0)
			if q != Vector2.INF:
				at = q
		list.append({"kind": spec[0], "rank": spec[1], "at": at, "facing": face + rng.range_f(-0.8, 0.8),
			"named": str(spec[2]) if spec.size() > 2 else ""})
	return {"at": c, "mobs": list, "label": label}


## 줄지어 선 무리(표식 stand = {cols 한 줄 사람 수, gap 간격, face 바라보는 쪽(도)}, g1.3.353). 건드리기 전에는 돌아보지 않는다.
## 징발군 한 조: 조장 하나 + 방패 · 석궁 · 포획 · 추출.
static func _squad(shields: int, bows: int, catchers: int, drawers: int, big := false) -> Array:
	var out: Array = [["levy_chief", "elite" if big else ""]]
	for pair: Array in [["levy_shield", shields], ["levy_bow", bows], ["levy_catch", catchers], ["levy_draw", drawers]]:
		for i in int(pair[1]):
			out.append([pair[0], ""])
	return out


static func _line_up(pk: Dictionary, nav: NavGrid, c: Vector2, st: Dictionary) -> void:
	var cols := int(st["cols"])
	var gap := float(st["gap"])
	var face := deg_to_rad(float(st["face"]))
	var list: Array = pk["mobs"]
	for i in list.size():
		var side := (float(i % cols) - float(cols - 1) * 0.5) * gap
		var back := float(floori(float(i) / float(cols))) * gap * 1.2
		var q := _near_free(nav, c + Vector2(-back, side).rotated(face), 2.0)
		if q != Vector2.INF:
			list[i]["at"] = q
		list[i]["facing"] = face
	pk["still"] = true


static func _candidates(map: MapDef, nav: NavGrid, rng: Rng) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var b := map.bounds
	var y := b.position.y + STEP * 0.5
	while y < b.end.y:
		var x := b.position.x + STEP * 0.5
		while x < b.end.x:
			var p := Vector2(x + rng.range_f(-1.2, 1.2), y + rng.range_f(-1.2, 1.2))
			# 벽에서 조금 떨어진 곳(무리가 둘러설 자리)
			if nav.walkable(p) and nav.walkable(p + Vector2(2.5, 0)) and nav.walkable(p - Vector2(2.5, 0)) \
					and nav.walkable(p + Vector2(0, 2.5)) and nav.walkable(p - Vector2(0, 2.5)):
				out.append(p)
			x += STEP
		y += STEP
	# 순서를 섞어 지도 위쪽부터 몰리지 않게(같은 시드 = 같은 순서)
	for i in range(out.size() - 1, 0, -1):
		var j := rng.range_i(0, i)
		var t := out[i]
		out[i] = out[j]
		out[j] = t
	return out


## 무리 밀도를 따로 적은 구역(gap)의 덧 후보(g1.3.69): 좁은 길·마당이라 기본 후보(사방 2.5m 비어야 함)가 거의 없다 →
## 3m 간격, 사방 1.5m만 비면 후보. 기본 후보 뒤에 붙여(난수를 쓰지 않음) 옛 구역의 배치는 그대로 둔다.
static func _dense_candidates(map: MapDef, nav: NavGrid) -> Array[Vector2]:
	if nav.has_meta(&"dense"):   # 뒤에서 미리 뽑아 둔 것(warm)
		return nav.get_meta(&"dense")
	var out: Array[Vector2] = []
	var b := map.bounds
	var y := b.position.y + 1.5
	while y < b.end.y:
		var x := b.position.x + 1.5
		while x < b.end.x:
			var p := Vector2(x, y)
			if nav.walkable(p) and nav.walkable(p + Vector2(1.5, 0)) and nav.walkable(p - Vector2(1.5, 0)) \
					and nav.walkable(p + Vector2(0, 1.5)) and nav.walkable(p - Vector2(0, 1.5)):
				var z := map.zone_at(p)
				if not z.is_empty() and z.has("gap"):
					out.append(p)
			x += 3.0
		y += 3.0
	return out


## 다음 장 미리 짓기: 무리 후보 자리를 뒤에서 뽑아 격자에 적어 둔다(넘어가는 순간의 일을 줄인다).
static func warm(map: MapDef, nav: NavGrid) -> void:
	map.zone_at(map.spawn)
	nav.set_meta(&"dense", _dense_candidates(map, nav))


## 적이 오지 않는 사람 자리(우리에 갇힌 사람 = until 은 뺌).
static func npc_spots(map: MapDef) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for pr: Dictionary in map.props:
		if str(pr.get("m", "")) != "npc" or pr.has("until") or pr.has("wild"):   # wild = 들판에 나와 있는 이야기 속 사람
			continue
		var at := Vector2(float(pr["at"][0]), float(pr["at"][1]))
		if pr.has("group"):   # 옮겨 다니는 사람은 온 자리에서만 비운다(Settlements._clear_camps)
			continue
		out.append(at)
	return out


static func _near_free(nav: NavGrid, p: Vector2, r: float) -> Vector2:
	return p if nav.walkable(p) else nav.nearest_walkable(p, r)
