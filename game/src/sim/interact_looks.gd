class_name InteractLooks
extends RefCounted
## 상호작용 물건의 모양 표(그림 InteractView와 막힘 MapDef가 같이 본다 — 화면에 선 수레·선돌을 몸이 뚫고 지나가지 않게, g1.3.288).

## 모양 하나 = 조각 목록 [모델, x, z(앞 = +z), 높이(m), 돌림(도), 띄움(m)]. 같은 모델을 여러 번 써 더미를 만든다.
const LOOKS := {
	"raider_crate": [["crate", 0.0, 0.0, 0.7, 8.0, 0.0], ["crate", 0.08, -0.05, 0.5, -14.0, 0.7], ["barrel", 0.95, -0.25, 0.95, 0.0, 0.0],
		["sacks", -0.95, 0.15, 0.55, 30.0, 0.0], ["crate", 0.55, 0.75, 0.42, 40.0, 0.0]],
	"cart_pile": [["cart_wreck", 0.7, -0.9, 1.45, 18.0, 0.0], ["sacks", -0.55, 0.45, 0.55, -20.0, 0.0], ["crate", 0.15, 0.65, 0.55, 28.0, 0.0],
		["barrel", -1.25, -0.35, 0.85, 0.0, 0.0]],
	"cellar": [["barrel", 0.0, -0.3, 0.9, 0.0, 0.0], ["barrel", 0.75, -0.55, 0.8, 0.0, 0.0], ["sacks", -0.85, 0.2, 0.6, -25.0, 0.0],
		["crate", 0.45, 0.55, 0.5, 15.0, 0.0], ["ruin_beam", -0.2, -1.0, -2.4, 70.0, 0.0]],
	"traveler_pack": [["traveler_pack", 0.0, 0.0, 0.85, 0.0, 0.0], ["crate", 0.85, -0.45, 0.45, 25.0, 0.0],
		["firewood", -1.0, 0.35, 0.45, 60.0, 0.0], ["sacks", 0.3, 0.85, 0.45, -10.0, 0.0]],
	"coffin": [["sarcophagus", 0.0, 0.0, 1.05, 0.0, 0.0]],
	"ore_cart": [["mine_cart", 0.0, 0.0, 1.1, 10.0, 0.0], ["ore_pile", 1.05, 0.45, 0.6, -30.0, 0.0]],
	"rune_case": [["crate", 0.0, 0.0, 0.7, 0.0, 0.0], ["crate", 0.0, 0.0, 0.32, 0.0, 0.7], ["conduit_frag", 0.9, -0.5, 0.55, 30.0, 0.0]],
	"crystal_pack": [["traveler_pack", 0.0, 0.0, 0.6, 0.0, 0.0], ["crystal_cluster_b", 0.55, -0.35, 1.15, 20.0, 0.0],
		["crystal_cluster_b", -0.6, -0.15, 0.75, -40.0, 0.0]],
	"remains": [["ash_lying_a", 0.0, 0.3, 0.3, 0.0, 0.0], ["traveler_pack", 0.95, 0.55, 0.42, 70.0, 0.0]],
	"remains_kneel": [["ash_kneel", 0.0, 0.0, 1.05, 0.0, 0.0], ["traveler_pack", 0.75, 0.4, 0.4, 40.0, 0.0]],
	"remains_crystal": [["ash_kneel", 0.0, 0.0, 1.05, 0.0, 0.0], ["crystal_cluster_b", 0.5, -0.3, 0.9, 10.0, 0.0]],
	"clapper": [["nm_h_weight", 0.0, 0.0, 0.42, 25.0, 0.0]],   # 떼어 온 종추
	"stele": [["rune_stone", 0.0, 0.0, 1.95, 0.0, 0.0]],
	"stele_awaken": [["rune_stone_awaken", 0.0, 0.0, 1.95, 0.0, 0.0]],   # 비석마다 새긴 룬이 다르다(g1.3.675, stele_kit.py)
	"stele_bladewind": [["rune_stone_bladewind", 0.0, 0.0, 1.95, 0.0, 0.0]],
	"stele_comet": [["rune_stone_comet", 0.0, 0.0, 1.95, 0.0, 0.0]],   ## 글자 「살별」을 주는 비석
	"stele_hunt": [["rune_stone_hunt", 0.0, 0.0, 1.95, 0.0, 0.0]],
	"stele_riposte": [["rune_stone_riposte", 0.0, 0.0, 1.95, 0.0, 0.0]],
	"stele_runelight": [["rune_stone_runelight", 0.0, 0.0, 1.95, 0.0, 0.0]],
	"stele_menhir": [["rune_menhir_b", 0.0, 0.0, 1.85, 0.0, 0.0]],
	"stele_ledger": [["ledger_stone", 0.0, 0.0, -1.9, 0.0, 0.0]],   # 바닥에 박힌 판 — 너비 1.9m(g1.3.179: 높이 1.5로 맞춰 41m 판이 방을 덮던 것)
	"altar_field": [["rune_fountain", 0.0, 0.0, 1.0, 0.0, 0.0], ["rune_menhir", -1.15, -1.0, 1.55, 20.0, 0.0],
		["rune_menhir", 1.15, -1.0, 1.4, -20.0, 0.0]],
	"altar_crypt": [["rune_stone", 0.0, -0.4, 1.6, 0.0, 0.0], ["crypt_candles", 0.0, 0.35, 0.5, 0.0, 0.0]],
	"altar_vault": [["rune_fountain", 0.0, 0.0, 0.9, 0.0, 0.0], ["conduit_frag", 0.0, -1.3, 0.7, 0.0, 0.0]],
	"altar_rift": [["rune_menhir_b", 0.0, -0.3, 1.7, 0.0, 0.0], ["crystal_cluster_b", 0.8, 0.1, 0.9, 30.0, 0.0],
		["crystal_cluster_b", -0.75, 0.2, 0.7, -30.0, 0.0]],
	"rubble": [["rubble_b", 0.0, 0.0, -2.8, 0.0, 0.0], ["ruin_beam", 0.3, -0.3, 0.2, 35.0, 0.55], ["rubble_a", -0.7, 0.45, 0.55, 60.0, 0.0],
		["rubble_a", 0.8, 0.5, 0.4, 150.0, 0.0]],
	"rubble_mine": [["ore_pile", 0.0, 0.0, 0.95, 0.0, 0.0], ["mine_support", 0.0, -0.4, 1.4, 75.0, 0.0], ["rubble_a", 0.8, 0.35, 0.55, 20.0, 0.0]],
	"rubble_rift": [["crystal_cluster_a", 0.0, -0.2, 1.3, 0.0, 0.0], ["crystal_cluster_b", 0.7, 0.3, 0.8, 40.0, 0.0],
		["rubble_a", -0.6, 0.4, 0.55, 60.0, 0.0], ["crystal_cluster_b", -0.8, -0.3, 0.6, -30.0, 0.0]],
	"post": [["cn_anchor", 0.0, 0.0, 1.5, 0.0, 0.0]],   # 사람을 묶어 둔 사슬 말뚝(장부의 방)
	"cage": [["cage", 0.0, 0.0, 2.0, 0.0, 0.0]],
	"moss": [["glow_shrooms", 0.0, 0.0, 0.34, 0.0, 0.0], ["glow_shrooms", 0.55, 0.3, 0.22, 120.0, 0.0]],
	"reliquary": [["ab_reliquary", 0.0, 0.0, 2.2, 0.0, 0.0]],   # 오르엔의 등짐(g1.3.200)
	"bell": [["mine_support", 0.0, 0.0, 2.3, 0.0, 0.0], ["@bell", 0.0, 0.0, 0.62, 0.0, 1.32]],   # 틀에 매단 작은 종(묘소)
	"horn": [["ward_post", 0.0, -0.5, 1.25, 0.0, 0.0], ["ward_post", 0.0, 0.5, 1.45, 0.0, 0.0], ["@horn", 0.0, 0.0, 2.2, 0.0, 1.25]],   # 받침 둘에 얹은 교대 나팔(보루)
	# 읽을거리 제 물건: 조각의 일곱째 값 = 앞으로 눕힘(도). "@board" = 글 적힌 판자(InteractView._board), 여덟째 값 = 적힌 것(tally 셈 금 · text 글줄 · "" 없음)
	"signpost": [["@board", 0.0, 0.0, 1.6, 0.0, 0.0, -6.0, "text"]],
	"tally_board": [["@board", 0.0, 0.0, 2.0, 0.0, 0.0, -6.0, "tally"]],
	"door_leaf": [["@board", 0.0, 0.0, 1.9, 0.0, 0.0, -24.0, ""], ["ruin_beam", 0.2, 0.5, -1.6, 15.0, 0.0]],
	"ledger": [["crate", 0.0, 0.0, 0.55, 0.0, 0.0], ["@board", 0.0, 0.0, 0.8, 12.0, 0.36, -34.0, "text"]],
	"crook": [["lk_crook", 0.0, 0.0, 1.7, 0.0, 0.0, 9.0], ["rubble_a", 0.0, 0.05, 0.22, 40.0, 0.0]],
	"shovel": [["dirt_heap", 0.0, -0.7, 0.45, 20.0, 0.0], ["nm_h_shovel", 0.0, 0.0, 1.45, 10.0, -0.12, -10.0]],
	"ladder": [["ld_ladder", 0.0, 0.0, 1.9, 0.0, 0.0]],
	"fallen_flag": [["lv_standard", 0.0, -1.0, 2.4, 0.0, 0.12, 82.0]],
	"scales": [["st_wares", 0.0, 0.0, 0.62, 0.0, 0.0], ["sacks", 1.0, 0.4, 0.5, 30.0, 0.0]],
	"none": [],
}

## 들판 비석의 생김새: 자리(지도+이름)마다 늘 같은 하나.
const STELES := ["stele", "stele_awaken", "stele_bladewind", "stele_hunt", "stele_riposte", "stele_runelight"]


## 상호작용 항목 → LOOKS 이름.
static func key_of(it: Dictionary, map: MapDef) -> String:
	var what := str(it["what"])
	var look := str(it["look"])
	match what:
		"bell", "horn":
			return "none" if look == "none" else what   # 손잡이·손바퀴·명령판처럼 소품이 그리는 것(종 모양이 겹쳐 나왔다, 12-25)
		"door", "beacon", "cover":
			return "none"   # 문은 HallView, 큰 등불과 덮을 결정은 소품이 그린다(여기는 이름표·집기만)
		"cache", "altar", "vault":
			return look
		"remains":
			if look != "":
				return look
			return "remains_crystal" if map.theme == "rift" else ("remains_kneel" if map.theme == "crypt" else "remains")
		"stele":
			if look != "":
				return look
			return {"crypt": "stele_menhir", "vault": "stele_ledger", "rift": "stele_menhir"}.get(map.theme, STELES[(map.id + str(it.get("id", ""))).hash() % STELES.size()])
		"rubble":
			if look == "none":
				return "none"   # 부술 것을 소품이 그린다(잠재우는 룬)
			if map.theme == "rift":
				return "rubble_rift"
			return "rubble_mine" if map.theme == "mine" or look == "mine" else "rubble"
		"post":
			return "post"
		"cage":
			return "cage"
		"herb":
			return "moss"
	return look
