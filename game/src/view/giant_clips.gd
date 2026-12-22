class_name GiantClips
extends RefCounted
## 보스 걸음 동작이 1배로 재생될 때 실제 빠르기(m/s, 몸 배율 1) = 한 바퀴 거리 ÷ 한 바퀴 시간.
## 값은 tools/anim/giant_clips.gd의 GAITS와 같아야 한다(시험 test_boss_manner가 맞춰 봄).
const SPEED := {"g_walk": 0.754, "g_run": 2.035, "g_back": 0.593, "g_side_l": 0.496, "g_side_r": 0.496,
	"gf_walk": 1.1, "gf_back": 0.857, "gf_side_l": 0.758, "gf_side_r": 0.758,
	"mr_walk": 0.833, "mr_run": 2.134, "mr_back": 0.64, "mr_side_l": 0.574, "mr_side_r": 0.574,
	"mf_walk": 1.25, "mf_back": 0.918, "mf_side_l": 0.822, "mf_side_r": 0.822,
	"cl_walk": 0.708, "cl_run": 1.63, "cl_back": 0.585, "cl_side_l": 0.533, "cl_side_r": 0.533,
	"rm_walk": 0.896, "rm_run": 2.96, "rm_back": 0.789, "rm_side_l": 0.958, "rm_side_r": 0.958,
	"cp_walk": 1.039, "cp_run": 2.947, "cp_back": 0.788, "cp_side_l": 0.741, "cp_side_r": 0.741,
	"lk_walk": 0.694, "lk_run": 1.905, "lk_back": 0.556, "lk_side_l": 0.536, "lk_side_r": 0.536, "lf_walk": 1.222, "lf_back": 0.957, "lf_side_l": 0.884, "lf_side_r": 0.884,
	"gt_walk": 0.893, "gt_run": 2.25, "gt_back": 0.69, "gt_side_l": 0.673, "gt_side_r": 0.673, "gb_walk": 1.261, "gb_back": 0.979, "gb_side_l": 0.909, "gb_side_r": 0.909}


static func gait_speed(nm: String) -> float:
	return float(SPEED.get(nm, 1.0))
