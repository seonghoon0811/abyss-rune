extends RefCounted
## 대쇠뇌(heavy_crossbow) 그림 묶음 — 칸 설명은 KitView. 동작 굽기 = tools/assets/forge/crossbow_heavy.py → assets/characters/moves_heavy_crossbow.res.
## 동작 시간 = 규칙 시간 그대로 구움(빠르기 1). 살·포연·룬 그림 = src/view/fx/bolt_fx.gd · cannon_fx.gd.
const K := [[9.0, 1.0]]
const DATA := {
	"model": {"main": {"scene": "res://assets/weapons/heavy_crossbow.glb", "side": "r"}},
	"moves": "res://assets/characters/moves_heavy_crossbow.res",
	"loco": {"idle": "hv_idle", "walk": "hv_walk", "run": "hv_run"},
	"stops": {"hv_run": [[0.059, "hv_stop_l"], [0.5, "hv_stop_r"]]},
	"stride": {"hv_run": 6.56, "hv_walk": 1.03},
	"loops": ["hv_idle", "hv_walk", "hv_run"],
	"combo": [
		{"anim": "hv_atk1", "from": 0.0, "hit": 0.23, "warp": K},   # 배에 받친 채 골반으로 밀어 한 발
		{"anim": "hv_atk2", "from": 0.0, "hit": 0.2, "warp": K},    # 어깨로 올려 한 발 → 지렛대
		{"anim": "hv_atk3", "from": 0.0, "hit": 0.48, "warp": K},   # 깊이 앉아 큰 한 발 → 두 발이 밀림
	],
	"dash": {"anim": "hv_dash", "from": 0.0, "hit": 0.22, "warp": K},   # 포를 안고 앞으로 구름
	"skills": {
		&"ubak": {"anim": "hv_scatter", "from": 0.0, "hit": 0.35, "warp": K},        # 한 걸음에 한 발씩 네 번
		&"daemot": {"anim": "hv_spike", "from": 0.0, "hit": 0.45, "warp": K},        # 무릎 꿇고 어깨에 얹어
		&"dokkaebibul": {"anim": "hv_ghost", "from": 0.0, "hit": 0.4, "warp": K},    # 등을 젖혀 하늘로 토해 냄
		&"dwitgeoleum": {"anim": "hv_hop", "from": 0.0, "hit": 0.12, "warp": K},     # 폭발을 타고 날아 내리찍음
		&"geumul": {"anim": "hv_net", "from": 0.0, "hit": 0.45, "warp": K},          # 약통을 끼워 높이 흩뿌림
		&"hambaknun": {"anim": "hv_bombard", "from": 0.0, "hit": 0.5, "warp": K},    # 땅에 박아 하늘로 여섯
		&"sswaegi": {"anim": "hv_heart", "from": 0.0, "hit": 1.0, "warp": K},        # 숨을 죽여 한 발, 고동 셋을 기다림
		&"sanulrim": {"anim": "hv_dawn", "from": 0.0, "hit": 0.3, "warp": K},        # 버팀발을 뻗어 뿜음
		&"bulgama": {"anim": "hv_crucible", "from": 0.0, "hit": 0.5, "warp": K},     # 버티다 토해 냄
		&"bulbada": {"anim": "hv_doom", "from": 0.0, "hit": 0.4, "warp": K},         # 드러누워 쏘고 굴러 웅크림
		&"jaksal": {"anim": "hv_harpoon", "from": 0.0, "hit": 0.35, "warp": K},      # 자리를 옮기며 셋, 사슬을 밟고 버팀
		&"kkochi": {"anim": "hv_spear", "from": 0.0, "hit": 1.3, "warp": K},         # 온몸으로 당겨 놓음
	},
}
