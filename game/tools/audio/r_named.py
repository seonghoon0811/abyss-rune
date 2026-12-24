"""들판 짐승 여덟과 이름 있는 적 열다섯의 공격 소리 일흔다섯(g1.3.564). 짜는 법과 굽는 법은 r_bulwark.py.

한 사람의 공격들은 같은 물건 소리를 나눠 갖는다(톨 = 돌과 숨, 오드 = 심지와 화약, 조사대장 = 밧줄과 방울).
짐승은 몸집에 따라 목소리 높이를 달리하고, 치는 것이 이빨인지 뿔인지 발톱인지로 닿는 소리를 가른다.
"""
SWING, GROUND, RUB, HEAVY = "tell/swing", "tell/ground", "interact/rubble_hit", "interact/rubble_break"
METAL, STONE, WOOD, FLESH, HUSK, GLASS = ("hit/blade_" + m for m in ("metal", "stone", "wood", "flesh", "husk", "crystal"))
PAW, DRAG, CHAIN, ARMOR, BONE, ROBE = "enemy/step_paw", "enemy/move_drag", "enemy/move_chain", "enemy/move_armor", "enemy/move_bone", "enemy/move_robe"
BITE, CLAW, STEP, GRAVEL = "boss/move_cp_bite", "hero/hurt_claw", "enemy/warden/step", "hero/land_gravel"
FIRE, EMBER, BLAST, WICK = "mod/tree_fire", "camp/ember_offer", "mod/ember_burst", "mod/fire_link"
PAGE, HOLD, DRIP, STEAM = "world/record_read", "tell/rune_hold", "amb/one/water_plop", "amb/one/steam"


def vo(kind: str, what: str) -> str:
    return "enemy/%s/vo_%s" % (kind, what)


def gallop(a: float, b: float, semi: float = -2, step: float = 0.17) -> list:
    """a초부터 b초까지 점점 커지는 네 발 달리기."""
    n = max(int((b - a) / step), 1)
    return [(round(a + step * i, 2), PAW, round(0.5 + 0.4 * i / n, 2), semi) for i in range(n)]


HD, BA, BG, CR, CH = "hound", "beast_alpha", "beast", "carrion_crow", "chain_hound"
RD, BR, HP, AH, MN, GH, HK, TH, RB, SH, WD = "raider", "brute", "husk_priest", "ash_husk", "miner", "garrison_husk", "husk", "thrall", "rift_brute", "shardling", "warden"

N = {
    # 바르크: 무리를 부르는 사냥개
    "bq_pack": ("바르크 무리 부르고 함께 물기: 긴 울음 → 멀리서 받는 울음 → 여럿이 달려와 물어뜯음", [(.1, vo(HD, "spot"), 1, -2), (.9, "amb/one/howl", .5, 2), (1.3, vo(HD, "spot"), .5, 2)] + gallop(1.9, 2.9), [(-.1, vo(HD, "attack"), .9, -1), (0, BITE, .8, 1), (.12, vo(HD, "attack"), .6, 2)]),
    "bq_rush": ("바르크 송곳니 세우고 덮치기: 낮은 으르렁 → 달리는 발 → 한 번 묾", [(.1, vo(HD, "idle"), .8, -3)] + gallop(.8, 1.45), [(-.12, vo(HD, "attack"), 1, -1), (0, BITE, .9, 0), (.03, GROUND, .4, 1)]),
    "bq_weave": ("바르크 이쪽저쪽 물기: 옆으로 튀는 발마다 짧게 묾", [(.4, PAW, .7, 0), (1.25, PAW, .7, 0)], [(-.1, vo(HD, "attack"), .7, 1), (0, BITE, .8, 2)]),
    # 잿불 짐승: 털 속에 불씨가 산다
    "cn_graze": ("잿불 짐승 불붙은 채 스치기: 털에 불이 붙고 → 달리며 불길이 지나감", [(.2, EMBER, .7, -2), (.5, FIRE, .5, 1)] + gallop(1.1, 1.8), [(-.12, vo(BG, "attack"), .8, -1), (0, FIRE, .9, -1), (.02, CLAW, .5, 0)]),
    "cn_shed": ("잿불 짐승 불씨 털기: 몸을 부르르 떨고 → 불씨가 후드득 떨어져 탐", [(.2, vo(BG, "idle"), .6, -2), (.7, ROBE, .8, -4), (.95, ROBE, .8, -3), (1.2, ROBE, .7, -2)], [(0, EMBER, .8, 1), (.02, BLAST, .5, 3)]),
    "cn_spit": ("잿불 짐승 머금은 재 뱉기: 목에서 끓다가 → 뱉음 → 재가 퍽 터짐", [(.2, STEAM, .5, -5), (.9, vo(BG, "attack"), .8, -4)], [(-.3, SWING, .4, 2), (0, BLAST, .8, -3), (.04, GRAVEL, .6, -3)]),
    "cn_sweep": ("잿불 짐승 불씨 뿜으며 훑기: 길게 내뿜는 숨을 따라 불씨가 넷", [(.3, vo(BG, "spot"), .6, -3), (1.1, STEAM, .8, -2)], [(0, FIRE, .7, 2), (.02, EMBER, .5, 0)]),
    # 까마귀 떼
    "cr_drop": ("까마귀 그림자 위로 떨어지기: 날갯짓이 높이 멀어짐 → 고요 → 내리꽂힘", [(.1, "amb/one/wings", .9, -2), (.4, "enemy/fly_wings", .6, -1)], [(-.35, SWING, .7, 3), (-.08, vo(CR, "attack"), .9, -2), (0, GROUND, .6, 2), (.02, CLAW, .5, 2)]),
    "cr_flock": ("까마귀 떼 부르고 내리꽂기: 우는 소리에 여럿이 받음 → 날개가 한꺼번에 지나감", [(.1, vo(CR, "spot"), 1, -2), (.7, "amb/one/crow", .7, 1), (1.0, "amb/one/crow", .6, 3), (1.5, "amb/one/wings", .9, 0), (1.8, "amb/one/wings", .9, 2)], [(-.2, SWING, .7, 2), (0, vo(CR, "attack"), .9, 0), (.05, CLAW, .5, 3)]),
    "cr_plume": ("까마귀 깃 날리기: 날개를 접었다 떨침 → 깃 다섯이 땅에 박힘", [(.4, ROBE, .7, 1), (.85, "amb/one/wings", 1, 2)], [(-.18, SWING, .6, 6), (0, "hit/arrow_stone", .7, 3), (.05, "hit/arrow_stone", .6, 5), (.1, "hit/arrow_stone", .5, 4)]),
    "cr_wing": ("까마귀 두 날개로 몰아치기: 큰 날개가 바람을 두 번 침", [(.2, vo(CR, "attack"), .6, -2)], [(-.2, "amb/one/wings", 1, -4), (-.1, SWING, .8, -3), (0, FLESH, .5, 1)]),
    # 벼랑 짐승: 발굽과 뿔
    "cv_hops": ("벼랑 짐승 세 번 이어 튀기: 바위를 차는 발굽 → 떨어지며 들이받음, 셋", [(.6, STONE, .5, 2)], [(-.45, STONE, .5, 3), (-.08, vo(BG, "attack"), .6, 1), (0, STONE, .9, -3), (.02, GROUND, .6, 0)]),
    "cv_horn": ("벼랑 짐승 서서 뿔 내리찍기: 뒷발로 섬 → 뿔이 돌에 박힘", [(.2, vo(BG, "spot"), .7, -2), (.5, STONE, .4, 2)], [(-.18, SWING, .8, -2), (0, STONE, 1, -4), (.03, RUB, .7, 0)]),
    "cv_leap": ("벼랑 짐승 뛰어내리듯: 발굽이 땅을 차고 → 뜬 사이 바람 → 네 발로 떨어짐", [(.3, vo(BG, "idle"), .5, 0), (.75, STONE, .7, 1)], [(-.4, SWING, .5, -1), (0, GROUND, 1, -2), (.02, STONE, .8, -2), (.08, RUB, .5, 2)]),
    "cv_stamp": ("벼랑 짐승 발굽으로 바위 깨기: 바위가 쩍 갈라지고 → 조각이 셋 떨어짐", [(.3, vo(BG, "attack"), .7, -3)], {"bite": [(-.15, SWING, .6, -3), (0, HEAVY, 1, -2), (.02, GROUND, .8, -3)], "*": [(0, RUB, .7, 2)]}),
    # 굴의 어미: 크고 무거운 앞발
    "dn_drive": ("굴의 어미 바닥 치고 몰아내기: 앞발로 바닥을 두 번 침 → 온몸으로 밀고 옴", [(.4, GROUND, .8, -3), (.85, GROUND, .9, -4), (.9, vo(BA, "spot"), .9, -5)] + gallop(1.4, 2.1, -5, .2), [(0, vo(BA, "attack"), .9, -5), (.02, GROUND, 1, -4)]),
    "dn_maul": ("굴의 어미 서서 후려치기: 일어서는 숨 → 앞발 셋이 좌우로 떨어짐", [(.1, vo(BA, "spot"), .7, -5)], [(-.18, SWING, .8, -5), (0, CLAW, .9, -4), (.02, FLESH, .6, -5)]),
    "dn_press": ("굴의 어미 온몸으로 누르기: 몸이 기울며 끌리는 소리 → 깔아뭉갬", [(.3, vo(BA, "idle"), .8, -6), (.8, DRAG, .5, -3)], [(-.12, vo(BA, "attack"), .8, -6), (0, GROUND, 1, -6), (.03, "enemy/fall_big", .8, -2)]),
    "dn_hurl": ("굴의 어미 돌을 끌어안아 던지기: 돌을 뜯어 올림 → 던지는 숨 → 부서짐", [(.3, RUB, .8, -5), (.6, DRAG, .7, -4), (1.05, vo(BA, "attack"), .9, -5), (1.1, SWING, .6, -5)], [(0, HEAVY, 1, -4), (.03, GROUND, .8, -4)]),
    # 귀 큰 사냥꾼: 가볍고 빠름
    "er_dig": ("귀 큰 짐승 파헤쳐 뿌리기: 흙을 빠르게 긁다가 → 흙덩이가 흩어짐", [(.3, GRAVEL, .6, 3), (.5, GRAVEL, .6, 4), (.7, GRAVEL, .7, 3), (.9, GRAVEL, .7, 4), (1.1, GRAVEL, .8, 2)], [(-.3, SWING, .4, 3), (0, GRAVEL, 1, -1), (.06, RUB, .5, 5)]),
    "er_heel": ("귀 큰 짐승 뒤꿈치 물고 빠지기: 숨죽인 발 → 짧게 묾 → 달아나는 발", [(.5, PAW, .3, 3), (.9, PAW, .35, 3), (1.3, PAW, .4, 3)], [(-.08, vo(CH, "attack"), .8, 3), (0, BITE, .8, 4), (.25, PAW, .6, 2), (.4, PAW, .5, 2), (.55, PAW, .4, 2)]),
    "er_twice": ("귀 큰 짐승 돌다가 두 번 스치기: 둘레를 도는 발 → 스치고 지나감, 두 번", gallop(.5, 1.8, 2, .2) + gallop(2.4, 3.2, 2, .2), [(-.1, SWING, .6, 4), (0, vo(CH, "attack"), .7, 2), (.02, CLAW, .5, 4)]),
    # 갈대밭 긴 턱: 진흙과 물
    "rd_jaw": ("갈대밭 긴 턱으로 훑기: 물을 가르며 → 턱이 덜컥 닫힘, 두 번", [(.2, vo(BA, "idle"), .6, -7)], [(-.25, DRIP, .8, -5), (-.12, SWING, .7, -5), (0, BITE, 1, -5), (.02, BONE, .6, -4)]),
    "rd_mud": ("갈대밭 진흙 후려 뿌리기: 꼬리로 진흙을 침 → 철퍽 떨어짐, 두 번", [(.5, DRIP, .9, -7), (.8, vo(BA, "attack"), .6, -7)], [(-.35, SWING, .5, -5), (0, DRIP, 1, -8), (.03, FLESH, .7, -7)]),
    "rd_roll": ("갈대밭 엎드렸다 구르며 파고들기: 배를 끌다가 → 굴러 들이받음", [(.3, DRAG, .7, -5), (.9, vo(BA, "spot"), .7, -7), (1.2, GROUND, .5, -2), (1.5, GROUND, .6, -2)], [(0, GROUND, .9, -4), (.02, FLESH, .8, -6), (.06, DRIP, .7, -6)]),
    "rd_whip": ("갈대밭 긴 꼬리로 둘레 쓸기: 꼬리가 채찍처럼 한 바퀴", [(.2, vo(BA, "attack"), .6, -7), (.55, SWING, .8, -7)], [(-.05, SWING, .6, -3), (0, FLESH, .5, -6)]),
    # 소금 짐승: 이마와 뒷발
    "st_butt": ("소금 짐승 이마로 받아 올리기: 콧김 → 짧게 달려 받아 올림", [(.1, STEAM, .5, -4), (.3, vo(BA, "attack"), .6, -4)] + gallop(.6, 1.0, -4), [(0, STONE, .9, -6), (.02, FLESH, .7, -4), (.15, SWING, .5, -3)]),
    "st_kick": ("소금 짐승 돌아서 뒷발로 차기: 몸을 돌리는 발 → 두 뒷발이 한꺼번에", [(.3, PAW, .7, -4), (.55, PAW, .8, -4)], [(-.12, SWING, .8, -2), (0, FLESH, .9, -3), (.03, STONE, .7, -3), (.12, GRAVEL, .6, -1)]),
    "st_wall": ("소금 짐승 들이받고 또 받기: 발을 구르고 달려 받음, 물러섰다 또", [(.1, STEAM, .5, -4), (.4, GROUND, .5, 0)] + gallop(.7, 1.3, -4) + [(1.9, STEAM, .6, -4)] + gallop(2.2, 2.85, -4), [(0, STONE, 1, -6), (.02, GROUND, .8, -3), (.05, RUB, .6, 0)]),
    "st_slam": ("소금 짐승 이마로 바닥 가르기: 이마가 바닥을 찍고 → 금이 앞으로 달려 나감", [(.2, vo(BA, "spot"), .7, -5)], {"bite": [(-.15, SWING, .6, -4), (0, STONE, 1, -7), (.02, "world/crack_spread", .8, -2)], "*": [(0, GLASS, .5, -4), (.02, RUB, .6, 1)]}),
    # 손바닥 문지기: 허가증을 달라
    "palm_ask": ("손바닥 문지기 허가증을 내라는 손: 낮은 물음 → 손이 뻗어 나감 → 바닥을 침", [(.1, vo(WD, "spot"), .8, -3), (.3, PAGE, .4, -2)], {"rush": [(-.2, SWING, .8, -4), (0, FLESH, .8, -5)], "*": [(-.18, SWING, .6, -5), (0, STONE, .8, -6), (.02, GROUND, .9, -3)]}),
    "palm_bar": ("손바닥 문지기 차단봉 내리기: 사슬이 풀리며 봉이 떨어짐 → 옆으로 쓸어 냄", [(.3, CHAIN, .8, -3), (.6, CHAIN, .8, -1)], {"slam": [(0, METAL, 1, -10), (.02, WOOD, .8, -6), (.04, GROUND, .7, -2)], "*": [(-.28, SWING, 1, -5), (0, METAL, .6, -7)]}),
    "palm_shut": ("손바닥 문지기 문 앞 막기: 무거운 발 둘 → 두 손바닥이 땅을 덮음", [(.4, STEP, .8, -2), (.85, STEP, .9, -2), (1.0, vo(WD, "attack"), .7, -4)], [(-.12, SWING, .6, -6), (0, GROUND, 1, -5), (.02, "world/door_close", .8, -4)]),
    # 외상 받는 하드
    "hard_dust": ("하드 모래 한 줌: 모래를 움켜 뿌림 → 그 틈에 찌름", [(.4, GRAVEL, .5, 4), (.5, vo(RD, "attack"), .5, 0)], {"erupt": [(-.15, SWING, .5, 5), (0, GRAVEL, .9, 3)], "*": [(-.15, SWING, .8, 2), (0, METAL, .7, 0)]}),
    "hard_debt": ("하드 외상 쪽지 뿌리기: 쪽지 묶음을 훑어 넘김 → 한 장씩 날아가 터짐", [(.1, PAGE, .9, 2), (.4, vo(RD, "spot"), .6, -1), (.8, PAGE, .7, 4)], [(-.25, PAGE, .6, 6), (0, "tell/rune_cut", .6, 2), (.02, RUB, .5, 2)]),
    "hard_spike": ("하드 연달아 찌르기: 짧은 숨마다 하나, 마지막은 길게", [(.2, vo(RD, "attack"), .5, 1), (1.8, vo(RD, "attack"), .7, -1)], [(-.12, SWING, .7, 4), (0, METAL, .7, 2)]),
    # 관 메는 이
    "coffin_swing": ("관 메는 이 뚜껑 휘두르기: 두꺼운 널이 바람을 밀며 두 번", [(.2, "amb/one/wood_creak", .8, -3), (.4, vo(BR, "attack"), .6, -3)], [(-.32, SWING, 1, -7), (0, WOOD, 1, -6), (.03, "amb/one/creak", .4, -2)]),
    "coffin_drop": ("관 메는 이 뚜껑 덮기: 뚜껑이 삐걱 열림 → 쾅 덮임", [(.2, "world/coffin_open", .9, 0), (.8, vo(BR, "attack"), .6, -4)], [(-.15, SWING, .6, -6), (0, WOOD, 1, -9), (.02, GROUND, .9, -4), (.1, "world/door_close", .5, -5)]),
    "coffin_fall": ("관 메는 이 등으로 깔아뭉개기: 비틀거리는 발 → 관째 넘어감", [(.4, STEP, .8, -1), (.8, STEP, .8, -2), (.95, "amb/one/creak", .8, -4)], [(-.1, vo(BR, "attack"), .7, -5), (0, WOOD, 1, -8), (.02, "enemy/fall_big", 1, -2), (.05, GROUND, .9, -5)]),
    # 탑의 이온: 이름을 적는 자
    "ion_write": ("이온 이름 적기: 펜촉이 돌을 긁어 세 줄을 그음", [(.1, PAGE, .7, 0), (.3, vo(HP, "idle"), .6, 1)], [(-.2, "interact/stele_start", .5, 4), (0, "tell/rune_cut", .9, 1), (.02, STONE, .5, 4)]),
    "ion_ink": ("이온 먹물 털기: 젖은 붓을 떨침 → 먹이 넷 떨어져 지글거림", [(.4, DRIP, .7, -1), (.75, SWING, .6, 3)], [(0, DRIP, 1, -4), (.05, DRIP, .8, -2), (.08, STEAM, .5, 2)]),
    "ion_strike": ("이온 이름 지우기: 길게 그어 지움 → 책을 덮어 내려침", [(.1, vo(HP, "spot"), .7, 0), (1.2, PAGE, .8, -3)], {"swipe": [(-.2, SWING, .7, 2), (0, "tell/rune_cut", .8, -3)], "*": [(-.15, SWING, .5, -2), (0, WOOD, .9, -4), (.02, "mod/shatter", .6, -4), (.03, GROUND, .7, -1)]}),
    # 재 푸는 하르
    "har_rake": ("하르 재 긁어 오기: 갈퀴가 돌바닥을 긁음 → 긁힌 줄에서 재가 터짐", [(.3, DRAG, .7, 2), (.5, vo(AH, "attack"), .5, 0)], {"swipe": [(-.25, DRAG, .8, 3), (-.15, SWING, .7, -1), (0, METAL, .6, 1)], "*": [(0, BLAST, .7, -2), (.03, GRAVEL, .7, -2)]}),
    "har_pour": ("하르 재 항아리 붓기: 항아리가 기울며 재가 흘러내림 → 덩이 넷이 떨어짐", [(.3, "amb/one/pebble", .8, -2), (.7, GRAVEL, .7, -4)], [(-.1, GRAVEL, .5, -3), (0, BLAST, .6, -1), (.02, EMBER, .6, -2)]),
    "har_stoke": ("하르 묻힌 불 들추기: 부지깽이로 쑤심 → 묻힌 불이 차례로 솟음", [(.3, METAL, .4, 3), (.6, GRAVEL, .5, 0), (.85, vo(AH, "spot"), .5, -1)], [(-.12, METAL, .3, 4), (0, FIRE, 1, -3), (.02, HEAVY, .5, 0)]),
    # 철길의 마지막 광부
    "rail_two": ("철길 메: 쇠메가 레일을 때려 길게 욺 → 옆으로 쓸어 침", [(.2, vo(MN, "attack"), .6, -2), (.5, ARMOR, .5, 0)], {"slam": [(-.2, SWING, .8, -4), (0, METAL, 1, -5), (.02, STONE, .8, -4), (.06, METAL, .5, -12)], "*": [(-.28, SWING, 1, -4), (0, METAL, .7, -6)]}),
    "rail_wheel": ("광차 바퀴 굴리기: 바퀴를 굴려 보냄 → 덜컹덜컹 튀며 멀어짐", [(.3, DRAG, .7, 3), (.6, vo(MN, "attack"), .6, -1)], [(0, METAL, .8, -4), (.01, STONE, .6, 0), (.05, RUB, .5, 1)]),
    "rail_golf": ("돌더미 쳐 날리기: 메를 뒤로 크게 뺐다 침 → 돌 셋이 떨어짐", [(.3, vo(MN, "spot"), .6, -2), (.85, SWING, 1, -4), (1.05, HEAVY, .9, 0), (1.06, METAL, .6, -4)], [(0, RUB, 1, -3), (.02, GROUND, .6, 0)]),
    # 성채의 로엔: 갑옷에 먹힌 자
    "roen_thrust": ("로엔 세 번 찌르기: 갑옷이 삐걱이며 한 발마다 창끝이 나감", [(.2, ARMOR, .7, -3), (.4, vo(GH, "attack"), .5, -3)], [(-.3, STEP, .6, 0), (-.15, SWING, .9, 0), (0, METAL, .8, -3)]),
    "roen_knock": ("로엔 문 두드리기: 갑옷 주먹으로 바닥을 세 번 → 울림이 고리로 번짐", [(.3, vo(GH, "spot"), .6, -5)], {"slam": [(0, WOOD, .9, -7), (.01, METAL, .7, -7), (.02, GROUND, .7, -3)], "*": [(0, METAL, .9, -10), (.02, HOLD, .6, -6), (.03, GROUND, .6, -4)]}),
    "roen_bar": ("로엔 빗장 휘두르기: 긴 쇠빗장이 낮게 두 번 쓸고 감", [(.2, METAL, .4, -8), (.4, ARMOR, .6, -2)], [(-.3, SWING, 1, -6), (0, METAL, .9, -8), (.03, ARMOR, .5, -3)]),
    # 그물 던지는 나루지기
    "ferry_row": ("나루지기 노 젓기: 노가 물을 뜨듯 세 번 크게 돎", [(.2, "amb/one/wood_creak", .7, 0), (.4, vo(HK, "attack"), .4, -3)], [(-.35, DRIP, .7, -4), (-.22, SWING, .9, -4), (0, WOOD, .9, -4)]),
    "ferry_net": ("나루지기 그물 던지기: 젖은 그물이 펼쳐짐 → 추가 떨어짐 → 잡아끎", [(.3, ROBE, .7, -2), (.7, vo(HK, "attack"), .5, -3), (.8, SWING, .6, -1)], {"erupt": [(0, "mod/net", .9, -2), (.02, "loot/drop_metal", .7, -3), (.05, DRIP, .7, -4)], "*": [(-.4, DRAG, .8, 0), (-.15, SWING, .7, 0), (0, WOOD, .8, -2)]}),
    "ferry_tide": ("나루지기 물살 밀기: 노를 깊이 박음 → 물이 밀려와 부딪힘", [(.3, DRIP, .9, -7), (.6, DRIP, .8, -8), (.75, "amb/one/rumble", .7, 3)], [(-.35, SWING, .8, -7), (0, DRIP, 1, -9), (.03, GRAVEL, .8, -5), (.12, DRIP, .7, -5)]),
    # 사슬 먹는 자
    "link_burst": ("사슬 먹는 자 토하기: 목에서 사슬이 끓음 → 네 갈래로 터져 나옴, 두 번", [(.2, vo(TH, "spot"), .7, -5), (.5, CHAIN, .8, -5), (.8, CHAIN, .9, -3)], [(-.2, vo(TH, "attack"), .7, -5), (-.1, CHAIN, .9, 0), (0, METAL, .9, -4), (.04, "loot/drop_metal", .8, -3)]),
    "link_ball": ("사슬 먹는 자 쇳덩이 메치기: 사슬이 팽팽해짐 → 쇳덩이가 땅을 침, 두 번", [(.3, CHAIN, .8, -4), (.5, vo(TH, "attack"), .6, -4)], [(-.3, CHAIN, .7, -1), (-.2, SWING, .8, -6), (0, METAL, 1, -11), (.02, GROUND, 1, -4)]),
    "link_roll": ("사슬 먹는 자 감고 들이받기: 사슬을 몸에 감음 → 쇠를 끌며 들이받음", [(.1, CHAIN, .8, -2), (.4, CHAIN, .9, -1), (.75, DRAG, .7, -3), (.95, STEP, .8, -1)], [(0, METAL, 1, -7), (.02, FLESH, .7, -5), (.04, CHAIN, .9, -3)]),
    # 톨: 파던 박자, 돌과 숨
    "tol_pick": ("톨 박자 맞춰 찍기: 같은 박자로 두 번 찍고, 셋째는 깊이 박혀 돌이 갈라짐", [(.45, vo(MN, "attack"), .5, -3), (1.85, vo(MN, "attack"), .8, -4)], {"slam": [(-.2, SWING, .6, -2), (0, "amb/one/pick", 1, -3), (.01, STONE, .8, -2)], "*": [(-.22, SWING, .9, -4), (0, STONE, 1, -6), (.03, HEAVY, .8, -2), (.08, "world/crack_spread", .6, 0)]}),
    "tol_dig": ("톨 옆으로 파 들어가기: 곡괭이가 옆벽을 길게 긁음 → 파낸 자리를 찍음", [(.3, RUB, .5, 1), (.5, vo(MN, "attack"), .5, -3)], {"swipe": [(-.28, SWING, .9, -4), (0, STONE, .8, -1), (.04, RUB, .8, -1), (.12, GRAVEL, .6, -1)], "*": [(-.2, SWING, .7, -3), (0, "amb/one/pick", .9, -5), (.02, HEAVY, .7, -2)]}),
    "tol_shove": ("톨 떠밀기: 비키라는 고함 → 등에 진 돌판째 밀쳐 냄", [(.15, vo(MN, "spot"), 1, -4)], {"swipe": [(-.2, SWING, .7, -5), (0, FLESH, .8, -4), (.02, STONE, .6, -5)], "*": [(-.3, STEP, .7, -1), (0, STONE, 1, -7), (.02, RUB, .8, -2)]}),
    "tol_hear": ("톨 벽 너머 듣기: 돌을 똑똑 두드림 → 고요 → 받는 두드림마다 천장이 떨어짐", [(.2, "amb/one/stone", 1, 0), (.42, "amb/one/stone", 1, 0), (.95, "amb/one/stone", .4, -4)], [(-.3, "amb/one/pebble", .7, 0), (0, HEAVY, .9, -3), (.02, GROUND, .7, -2)]),
    # 오드: 심지와 화약
    "odd_fuse": ("오드 심지 길 깔기: 막대로 줄을 긋고 심지에 불이 붙음 → 터짐이 꺾어 가며 멀어짐", [(.35, DRAG, .5, 5), (.95, WICK, .9, 4), (1.1, STEAM, .4, 7)], [(-.12, WICK, .5, 6), (0, "enemy/blast_machine", .8, 1), (.02, GRAVEL, .6, 0)]),
    "odd_pocket": ("오드 주머니째 던지기: 심지가 치직 타는 주머니를 던짐 → 크게 터지고 조각이 또 터짐", [(.3, WICK, .8, 5), (.7, STEAM, .4, 7), (.8, vo(MN, "attack"), .7, 3), (.82, SWING, .7, 0)], [(0, "enemy/blast_machine", 1, -3), (.02, BLAST, .7, -2), (.05, GRAVEL, .8, -2)]),
    "odd_wall": ("오드 벽 무너뜨리기: 막대를 금에 박고 매달림 → 돌이 우지끈 → 벽이 쏟아짐", [(.8, STONE, .8, 0), (1.05, "world/stone_door", .6, 2), (1.2, vo(MN, "attack"), .7, 2)], [(0, HEAVY, 1, -4), (.03, RUB, .8, -2), (.05, GROUND, .8, -4)]),
    "odd_ram": ("오드 다짐 막대로 찌르기: 구멍을 다지듯 짧게 둘 → 깊게 하나", [(.3, WOOD, .3, 4), (1.65, vo(MN, "attack"), .7, 3)], [(-.12, SWING, .7, 2), (0, WOOD, .8, -1), (.01, METAL, .4, 3)]),
    # 두 번 죽은 거구: 뼈, 먼저 온 소리와 나중 온 소리
    "twice_ghost": ("거구 먼저 달리는 흐린 몸: 멀리서 울리는 발과 부딪힘 → 같은 소리가 크게 다시", [(.2, vo(RB, "spot"), .6, -5), (.8, STEP, .4, -5), (1.0, STEP, .4, -5), (1.2, HOLD, .5, -6), (1.6, STEP, .9, -2), (1.8, STEP, 1, -2)], [(-.1, SWING, .6, -5), (0, BONE, .9, -4), (.02, GROUND, .9, -4)]),
    "twice_slam": ("거구 제 무덤에 말뚝 박기: 말뚝이 땅에 박힘 → 메아리처럼 하나 더", [(.3, BONE, .7, -4), (.6, vo(RB, "attack"), .7, -5)], [(-.2, SWING, .8, -6), (0, WOOD, 1, -9), (.02, GROUND, 1, -5), (.06, BONE, .6, -5)]),
    "twice_split": ("거구 갈라져 덮치기: 뼈가 갈라지는 소리 → 흐린 몸 둘이 지나감 → 진짜가 크게 휘두름", [(.3, BONE, 1, -3), (.55, "world/coffin_open", .6, -4), (.9, vo(RB, "spot"), .7, -5)], {"rush": [(-.2, HOLD, .5, -5), (0, BONE, .7, -2), (.02, GROUND, .5, -2)], "*": [(-.3, SWING, 1, -7), (0, WOOD, .9, -8), (.02, vo(RB, "attack"), .8, -5)]}),
    "twice_rise": ("거구 죽은 척 일어나기: 무너지는 소리 → 고요 → 뼈가 맞춰지며 솟아오름", [(.2, "enemy/fall_big", .9, -3), (1.3, BONE, .6, -5), (1.6, BONE, .8, -4)], {"slam": [(-.15, vo(RB, "attack"), 1, -6), (0, HEAVY, 1, -5), (.02, GROUND, 1, -5)], "*": [(0, HOLD, .7, -7), (.02, GROUND, .8, -6), (.05, BONE, .7, -3)]}),
    # 조사대장: 밧줄과 방울 여섯
    "rope_ward": ("조사대장 밧줄 치기: 밧줄이 풀려 두 줄로 바닥을 때림 → 가운데 한 줄", [(.2, ROBE, .8, 3), (.5, "world/bell_bow", .4, 7)], [(-.2, SWING, .9, 5), (0, FLESH, .8, 4), (.01, "hit/arrow_wood", .8, 0), (.03, STONE, .4, 3)]),
    "surv_turn": ("조사대장 측량대 돌리기: 긴 놋쇠 대가 두 번 돌며 방울이 흔들림", [(.3, "world/bell_bow", .3, 9), (.45, vo(SH, "attack"), .4, -4)], [(-.28, SWING, 1, 1), (0, METAL, .8, 0), (.05, "world/bell_bow", .3, 8)]),
    "surv_line": ("조사대장 측량 줄 긋기: 줄자가 촤르륵 풀림 → 팽팽해진 줄을 따라 바닥이 갈라짐", [(.3, "device/chase_line", .7, 0), (.7, CHAIN, .5, 7), (1.75, CHAIN, .5, 8)], [(-.08, "hit/arrow_wood", .6, 5), (0, "world/crack_spread", .9, 1), (.02, STONE, .7, 1)]),
    "surv_call": ("조사대장 대원 부르기: 방울을 셋 흔들고 부름 → 결정이 돋으며 대답함", [(.1, "world/bell_warn", .7, 5), (.45, "world/bell_warn", .7, 5), (.7, vo(SH, "spot"), .8, -6)], [(0, "world/bell_warn", .8, 0), (.05, GLASS, .7, -3), (.2, vo(SH, "spot"), .6, 1), (.4, vo(SH, "spot"), .5, 3)]),
    "bells_six": ("조사대장 방울 여섯: 방울이 하나씩 울릴 때마다 한 자리가 터짐 → 여섯이 함께 울림", [(.2, vo(SH, "idle"), .5, -5)], {"erupt": [(-.06, "world/bell_warn", .8, 4), (0, RUB, .7, 1), (.02, GLASS, .4, 0)], "*": [(-.05, "world/bell_warn", 1, -5), (.02, "world/bell_warn", .8, 2), (.02, GROUND, 1, -4), (.04, HEAVY, .7, -2)]}),
    "surv_lamp": ("조사대장 등불 던지기: 등피가 달그락 → 유리가 깨지고 기름에 불이 번짐, 두 번", [(.4, "amb/one/tick", .8, 0), (.7, "camp/light_up", .6, 0)], [(-.4, SWING, .5, 3), (0, GLASS, .9, 3), (.04, FIRE, .8, 1)]),
}
