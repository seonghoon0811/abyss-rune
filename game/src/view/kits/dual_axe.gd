extends RefCounted
## 쌍도끼(dual_axe) 그림 묶음 — 칸 설명은 KitView. 모델 = tools/assets/kit_weapons.py, 동작 굽기 = tools/assets/forge/dual_axe.py → assets/characters/moves_dual_axe.res.
## 동작은 규칙 시각(balance windup·strikes[].t)에 맞춰 1배로 지었다 → warp는 모두 1배, hit = 첫 판정.
const W1 := [[9.0, 1.0]]
const DATA := {
	"model": {
		"main": {"scene": "res://assets/weapons/da_axe.glb", "side": "r", "edge": [Vector3(0.14, 0.22, 0), Vector3(0.235, 0.58, 0)], "rot": Vector3.ZERO, "off": Vector3.ZERO},
		"off": {"scene": "res://assets/weapons/da_axe.glb", "side": "l", "edge": [Vector3(0.14, 0.22, 0), Vector3(0.235, 0.58, 0)], "rot": Vector3.ZERO, "off": Vector3.ZERO},
	},
	"moves": "res://assets/characters/moves_dual_axe.res",
	"loco": {"idle": "da_idle", "walk": "da_walk", "run": "da_run"},
	"stops": {"da_run": [[0.059, "da_stop_l"], [0.59, "da_stop_r"]]},
	"combo": [
		{"anim": "da_c1", "from": 0.0, "hit": 0.21, "one_hand": true, "warp": W1, "until": 0.55},
		{"anim": "da_c2", "from": 0.0, "hit": 0.21, "one_hand": true, "warp": W1, "until": 0.53},
		{"anim": "da_c3", "from": 0.0, "hit": 0.34, "one_hand": true, "warp": W1, "until": 0.94},
	],
	"dash": {"anim": "da_dash", "from": 0.0, "hit": 0.0, "one_hand": true, "warp": W1, "until": 0.62},
	"skills": {
		&"mulre": {"anim": "da_mulre", "from": 0.0, "hit": 0.15, "one_hand": true, "warp": W1, "until": 1.76},
		&"gawi": {"anim": "da_gawi", "from": 0.0, "hit": 0.20, "one_hand": true, "warp": W1, "until": 0.91},
		&"nanjang": {"anim": "da_nanjang", "from": 0.0, "hit": 0.09, "one_hand": true, "warp": W1, "until": 1.40},
		&"ssonsal": {"anim": "da_ssonsal", "from": 0.0, "hit": 0.30, "one_hand": true, "warp": W1, "until": 0.78},
		&"jebi": {"anim": "da_jebi", "from": 0.0, "hit": 0.30, "one_hand": true, "warp": W1, "until": 0.96},
		&"bongsunga": {"anim": "da_bongsunga", "from": 0.0, "hit": 0.50, "one_hand": true, "warp": W1, "until": 1.09},
		&"ttakttaguri": {"anim": "da_ttakttaguri", "from": 0.0, "hit": 0.36, "one_hand": true, "warp": W1, "until": 1.46},
		&"talchum": {"anim": "da_talchum", "from": 0.0, "hit": 0.30, "one_hand": true, "warp": W1, "until": 1.10},
		&"bukchum": {"anim": "da_bukchum", "from": 0.0, "hit": 0.35, "one_hand": true, "warp": W1, "until": 1.14},
		&"sinbaram": {"anim": "da_sinbaram", "from": 0.0, "hit": 0.40, "one_hand": true, "warp": W1, "until": 1.24},
		&"saengchaegi": {"anim": "da_saengchaegi", "from": 0.0, "hit": 0.60, "one_hand": true, "warp": W1, "until": 1.18},
		&"noeul": {"anim": "da_noeul", "from": 0.0, "hit": 0.55, "one_hand": true, "warp": W1, "until": 1.46},
		&"jat": {"anim": "da_jat", "from": 0.0, "hit": 0.85, "one_hand": true, "warp": W1, "until": 1.26},
		&"salbyeol": {"anim": "da_salbyeol", "from": 0.0, "hit": 0.54, "one_hand": true, "warp": W1, "until": 1.14},
		&"sareum": {"anim": "da_sareum", "from": 0.0, "hit": 0.80, "one_hand": true, "warp": W1, "until": 1.50},
	},
	"thrown": {"jebi": "both"},
	"hurt": {"stagger": "da_stag", "knock": "da_knock", "rise": "da_rise"},
	"loops": ["da_idle", "da_walk", "da_run"],
	"stride": {"da_run": 7.57, "da_walk": 1.03},
}
