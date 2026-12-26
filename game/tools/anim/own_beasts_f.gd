extends RefCounted
## 우두머리 싸움을 둘레에서 지켜보는 떼 짐승의 으르렁거림(_jeer, g1.3.913). 칸 = beast_moves.gd, as·home = own_beasts_d.gd.

const GAITS := {}
const CLIPS := {
	# 밤짐승: 머리를 낮게 깔고 이를 드러낸 채 좌우로 훑다 짧게 짖는다
	"beast_jeer": {"base": "idle", "still": true, "as": "beast", "home": 1.5, "keys": [{"t": 0.0}, {"t": 0.3, "up": -0.12, "neck": 24, "head": -10, "jaw": 22, "nyaw": 18, "ear": 40}, {"t": 0.7, "nyaw": -18, "jaw": 28}, {"t": 0.92, "fwd": 0.1, "neck": 4, "head": -18, "jaw": 50, "nyaw": 0}, {"t": 1.04, "jaw": 8, "fwd": 0.02}]},
	# 들개: 뒤로 물러났다 튀어 나가려는 시늉을 되풀이하며 짖는다
	"hound_jeer": {"base": "idle", "still": true, "as": "hound", "home": 1.25, "keys": [{"t": 0.0}, {"t": 0.16, "fwd": -0.12, "up": -0.14, "pitch": -4, "jaw": 10}, {"t": 0.28, "fwd": 0.12, "pitch": 4, "head": -14, "jaw": 48}, {"t": 0.4, "jaw": 6, "fwd": -0.1, "up": -0.16}, {"t": 0.56, "fwd": 0.14, "jaw": 50, "head": -16, "nyaw": 10}, {"t": 0.68, "jaw": 6}, {"t": 0.84, "tail": 20, "nyaw": -12, "jaw": 20}]},
	# 사슬 사냥개: 목의 사슬을 물고 털어 댄다
	"chain_hound_jeer": {"base": "idle", "still": true, "as": "chain_hound", "home": 1.4, "keys": [{"t": 0.0}, {"t": 0.24, "neck": 30, "head": 20, "jaw": 34}, {"t": 0.36, "nyaw": 30, "jaw": 8, "roll": 5}, {"t": 0.48, "nyaw": -30, "roll": -5}, {"t": 0.6, "nyaw": 28, "roll": 5}, {"t": 0.72, "nyaw": -24, "roll": -4}, {"t": 0.95, "neck": -6, "nyaw": 0, "roll": 0, "head": -12, "jaw": 40}]},
	# 뒤틀린 밤짐승: 등이 물결치듯 꺾이며 고개가 엉뚱한 쪽으로 돈다
	"rift_beast_jeer": {"base": "idle", "still": true, "as": "rift_beast", "home": 1.5, "keys": [{"t": 0.0}, {"t": 0.22, "arch": 22, "nyaw": 44, "hyaw": 20}, {"t": 0.42, "arch": -20, "nyaw": -30, "roll": -9, "jaw": 34}, {"t": 0.6, "arch": 18, "nyaw": 50, "hyaw": 26, "roll": 6}, {"t": 0.95, "arch": -8, "nyaw": 0, "hyaw": 0, "jaw": 52, "head": -20}]},
	# 우두머리: 앞발로 땅을 긁고 고개를 치켜들어 길게 운다
	"beast_alpha_jeer": {"base": "idle", "still": true, "as": "beast_alpha", "home": 2.2, "keys": [{"t": 0.0}, {"t": 0.24, "fl": [0.2, 0.12], "neck": 14}, {"t": 0.42, "fl": [-0.12, 0.0]}, {"t": 0.62, "fl": [0.2, 0.1]}, {"t": 0.8, "fl": [0.0, 0.0]}, {"t": 1.15, "neck": -40, "head": -30, "jaw": 40, "pitch": -6}, {"t": 1.75, "neck": -44, "jaw": 46}]},
	# 굴레 쓴 짐승: 머리에 씌운 것을 떨쳐 내려 앞발을 구르며 채어 올린다
	"bridled_jeer": {"base": "idle", "still": true, "as": "bridled", "home": 1.4, "keys": [{"t": 0.0}, {"t": 0.2, "head": 22, "neck": 16}, {"t": 0.36, "head": -30, "neck": -20, "pitch": -8, "f": [0.0, 0.14], "jaw": 30}, {"t": 0.52, "head": 20, "neck": 14, "pitch": 3, "f": [0.0, 0.0]}, {"t": 0.72, "head": -32, "nyaw": 18, "neck": -18, "jaw": 34}, {"t": 0.95, "nyaw": -14, "head": 6, "neck": 6, "jaw": 10}]},
}
