"""Freesound에서 CC0(저작자 표시 없이 상업 이용 가능) 녹음만 골라 받는다.

  python -I game/tools/audio/fetch_freesound.py            # QUERIES 전부(이미 받은 것은 건너뜀)
  python -I game/tools/audio/fetch_freesound.py --refresh  # 검색을 다시 해서 목록을 새로 만듦

받는 곳: $AUDIO_SRC/freesound/<묶음>/<소리id>.ogg (Freesound 고음질 미리듣기 ogg)
목록:   game/tools/audio/freesound_cc0.json (묶음 → [{id, user, title, dur, url}]) — 저장소에 남겨 같은 것을 다시 받게.
원재료 이름(dsp.names): "FS<묶음>_<id>" 예) FSfire_camp_364992

검색 페이지의 CC0 거름(license:"Creative Commons 0")만 쓴다. 다른 라이선스(CC BY·BY-NC)는 받지 않는다.
"""
from __future__ import annotations

import argparse
import html
import json
import os
import re
import subprocess
import sys
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
LIST = os.path.join(HERE, "freesound_cc0.json")
SRC = os.environ.get("AUDIO_SRC", "/tmp/audio_src")

# 묶음 → (검색어들, 몇 개, 최소·최대 길이 초)
QUERIES: dict[str, tuple[list[str], int, float, float]] = {
    # 불(지금은 합성뿐이라 가장 티 남)
    "fire_camp": (["campfire crackling", "bonfire crackle"], 6, 8, 400),
    "fire_torch": (["torch fire burning", "small fire flame"], 5, 4, 300),
    "fire_big": (["large fire roar", "big fire burning"], 5, 8, 400),
    "fire_whoosh": (["fire whoosh ignite", "fire burst"], 8, 0.3, 6),
    "embers": (["embers coals sizzle", "fireplace embers"], 4, 5, 300),
    "boil": (["boiling pot bubbling", "cauldron bubbling"], 4, 4, 200),
    # 물·바람·환경
    "stream": (["small stream water flowing", "creek water"], 4, 8, 400),
    "drip": (["water drip cave", "water drop"], 8, 0.2, 30),
    "pond": (["water lapping small", "pond water"], 3, 5, 300),
    "wind_howl": (["wind howling", "wind whistle ruins"], 5, 8, 400),
    "flag": (["flag flapping wind", "cloth flapping wind"], 4, 4, 200),
    "steam": (["steam hiss", "steam vent"], 5, 0.5, 30),
    "wolf": (["wolf howl distant", "wolf howling"], 5, 2, 30),
    "crow": (["crow caw", "raven call"], 5, 0.5, 20),
    "glass_sing": (["singing glass", "wine glass rub"], 4, 1, 60),
    # 크리처 목소리(크게 늦춘 테이프 목소리 대신)
    "growl_big": (["monster growl", "creature growl deep"], 10, 0.4, 8),
    "roar_big": (["monster roar", "creature roar"], 10, 0.5, 8),
    "zombie": (["zombie groan", "undead moan"], 10, 0.4, 8),
    "dog_growl": (["dog growl", "dog snarl"], 6, 0.4, 8),
    "breath_beast": (["creature breathing", "monster breath"], 6, 0.5, 10),
    "screech": (["creature screech", "monster screech"], 6, 0.3, 6),
    # 돌·쇠
    "stone_drag": (["stone door scrape", "heavy stone drag"], 6, 0.5, 15),
    "chain": (["chains rattle", "chain drag"], 6, 0.5, 15),
    # g1.3.196 수도원 네임드·보스 기술
    "paper": (["paper pages flutter", "book pages flip"], 5, 0.3, 10),
    "grind": (["millstone grinding", "stone grinding"], 4, 1, 60),
    "splash": (["liquid splash", "water bucket splash"], 6, 0.2, 5),
    "rope_swish": (["rope whip swish", "whip crack"], 6, 0.1, 4),
    "rockfall": (["rocks falling", "rock debris fall"], 6, 0.5, 15),
    "whisper_crowd": (["many voices whispering", "crowd whisper"], 4, 2, 60),
    "flutter": (["bird wings flutter", "wings flapping"], 5, 0.2, 10),
    "match": (["match strike", "candle blow out"], 6, 0.2, 5),
    # g1.3.216 휘두름 바람(kit.whoosh 합성 띠 잡음 대신)
    # g1.3.234 하늘·땅속 공격, 대심연, 몬스터 발소리
    "sand": (["sand pouring", "sand trickle", "sand falling"], 8, 1.0, 20),
    "bones": (["bones rattle", "bone clatter", "skeleton bones drop"], 8, 0.2, 4),
    "fuse": (["fuse burning", "fuse sizzle"], 6, 0.8, 8),
    "earth": (["dirt debris fall", "earth rumble", "ground crack rumble"], 8, 0.5, 6),
    "armor_step": (["armor footsteps", "chainmail walking", "plate armor walk"], 8, 0.8, 12),
    "deep_boom": (["deep boom", "sub boom impact", "distant thunder boom"], 6, 0.8, 8),
    "swoosh": (["sword swing whoosh", "stick swing whoosh", "heavy swing whoosh", "whoosh swing"], 14, 0.15, 2.5),
    # g1.3.314 보스 일곱 규칙 소리(몬스터·보스 스레드 요청)
    "knock_door": (["heavy door knock", "knocking wooden door loud"], 8, 0.3, 8),
    "ship_horn": (["ship horn", "foghorn", "steam whistle factory"], 8, 1, 20),
    "voice_call": (["woman shouting hey", "hey shout voice", "hello voice female", "help me voice", "calling someone voice"], 12, 0.3, 6),
    "voice_hum": (["woman humming", "humming voice", "man humming"], 6, 1, 15),
    "ice_crunch": (["ice crunch chew", "crunching ice", "glass crunch"], 8, 0.3, 8),
    "chew": (["chewing eating crunchy", "animal eating crunching"], 6, 0.5, 12),
    "candle_out": (["blow out candle", "flame extinguish", "lantern blow out"], 8, 0.2, 5),
    "lantern_creak": (["metal creak", "squeaky metal hinge"], 5, 0.3, 8),
    # g1.3.423 맵마다 가끔 들리는 소리(성훈 님 12-23: 까마귀·새·귀뚜라미·벌레·먼 짐승·물방울·자갈)
    # g1.3.426 몬스터 쓰러짐·움직임 결
    "body_fall": (["body fall", "bodyfall ground", "body drop dirt"], 10, 0.3, 6),
    "armor_move": (["chainmail movement", "armor rattle walk", "plate armor movement"], 8, 1, 20),
    "chain_drag": (["chain drag ground", "chains dragging"], 6, 1, 20),
    "bone_rattle": (["bones rattle", "skeleton rattle"], 6, 0.5, 15),
    "wing_flap": (["wings flapping bird", "large wings flap"], 8, 0.3, 10),
    "servo": (["servo motor", "mechanical servo whir"], 6, 0.3, 8),
    "metal_fall": (["armor fall ground", "metal body fall", "knight falls armor"], 6, 0.3, 6),
    "flesh_drag": (["body drag ground", "dragging body"], 6, 1, 15),
    # g1.3.467 인위적인 소리 걷어내기: 합성 북·종·합창·쿵을 실제 녹음으로
    "frame_drum": (["frame drum hit", "bodhran hit", "hand drum hit"], 8, 0.2, 4),
    "shaker": (["shaker single", "seed shaker", "rattle shaker hit"], 6, 0.1, 3),
    "taiko": (["taiko drum hit", "big drum hit low"], 8, 0.5, 6),
    "singing_bowl": (["singing bowl strike", "tibetan bowl hit", "singing bowl"], 10, 2, 30),
    "bowl_rub": (["singing bowl rubbing", "singing bowl rim"], 6, 4, 40),
    "chime": (["wind chime single", "chime bar hit", "small bell ding"], 10, 0.5, 8),
    "glass_ping": (["wine glass ping", "crystal glass clink", "glass ting"], 8, 0.2, 5),
    "choir": (["choir aah sustained", "choir ooh note", "choir sustain"], 10, 3, 30),
    "thud": (["heavy thud", "body thud floor", "heavy object drop thud"], 10, 0.2, 4),
    "boom": (["distant explosion", "cannon distant boom", "thunder close"], 8, 1, 10),
    "whoosh_real": (["stick whoosh", "swing whoosh", "rope whoosh", "cloth whoosh"], 12, 0.2, 3),
    "magic_bell": (["handbell", "temple bell small", "prayer bell"], 8, 1, 15),
    "cricket": (["crickets night", "cricket chirp"], 8, 2, 120),
    "insect": (["cicada", "insects buzzing field", "grasshopper"], 8, 1, 120),
    "songbird": (["bird chirp single", "sparrow chirp", "small bird song"], 10, 0.3, 20),
    "owl": (["owl hoot", "tawny owl"], 6, 0.5, 15),
    "hawk": (["hawk cry", "eagle scream", "buzzard call"], 6, 0.5, 10),
    "frog": (["frogs croaking", "frog croak"], 6, 1, 60),
    "duck": (["duck quack distant", "waterfowl"], 4, 0.5, 20),
    "goat": (["goat bleat", "sheep bleat"], 6, 0.4, 8),
    "dog_bark": (["dog bark distant", "dog barking far"], 6, 0.4, 10),
    "twig": (["twig snap", "branch crack"], 8, 0.1, 4),
    "rustle": (["bush rustle", "leaves rustle animal"], 6, 0.4, 8),
    "rat": (["rat squeak", "mouse squeak"], 6, 0.2, 6),
    "pebble": (["pebbles falling", "small stones rolling", "gravel trickle"], 10, 0.3, 8),
    "water_lap": (["lake shore waves", "water lapping shore"], 5, 8, 300),
    "reeds": (["reeds wind rustle", "tall grass wind"], 4, 6, 200),
    "crowd_far": (["distant crowd murmur", "market ambience distant"], 4, 8, 300),
    "hammer_far": (["blacksmith hammer distant", "hammering metal distant"], 5, 1, 30),
    "elk": (["elk bugle", "deer call stag"], 5, 1, 15),
    "bat": (["bats flying", "bat wings flutter"], 4, 0.5, 15),
    "wood_creak": (["wooden creak", "old wood creaking"], 8, 0.4, 8),
    "bird_flock": (["birds flock take off", "pigeons flying off"], 5, 0.8, 10),
    # g1.3.425 직업별 남녀 목소리(20~30대 사람 기합·아픈 소리·숨)
    "vo_f_effort": (["female grunt effort", "woman attack grunt", "female fighting grunts"], 12, 0.2, 40),
    "vo_f_hurt": (["female pain grunt", "woman hurt", "female pain voice"], 12, 0.2, 30),
    "vo_f_breath": (["woman breathing heavy", "female exhausted breathing"], 6, 1, 40),
    "vo_m_effort": (["male grunt effort", "man attack grunt", "male fighting grunts"], 12, 0.2, 40),
    "vo_m_hurt": (["male pain grunt", "man hurt voice"], 10, 0.2, 30),
    # g1.3.669 얼굴 없는 영주: 녹아 붙은 투구 속의 숨과 신음(r_lord.py가 투구 울림을 입힌다)
    "vo_lord_breath": (["man breathing mask", "old man breathing"], 4, 1, 40),
    "vo_lord_groan": (["pain groan despair man male"], 3, 4, 50),
    # g1.3.670 수로의 포식자: 목구멍으로 우는 물짐승, 삼키는 소리, 큰 몸이 물에 드나드는 소리(r_eater.py)
    "vo_eater_growl": (["alligator growl", "crocodile hiss", "walrus"], 6, 0.8, 60),
    "eater_gulp": (["gulp swallow", "gurgle throat"], 5, 0.3, 30),
    "eater_water": (["big water splash", "whale splash water", "jump in water splash"], 6, 0.6, 20),
    "eater_wet": (["wet squelch", "slimy movement"], 5, 0.3, 30),
    # g1.3.671 교단 사제장: 천 너머로 나직이 읊조리는 늙은 목소리, 밸브와 새는 김, 관을 두드리는 쇠, 불 끄는 숨(r_priest.py)
    "vo_priest_hum": (["man humming low", "old man mumbling", "male chant low voice"], 5, 1, 60),
    "priest_steam": (["steam valve release", "steam hiss pipe"], 5, 0.6, 30),
    "priest_iron": (["wrench metal pipe hit", "metal pipe clank"], 6, 0.2, 20),
    "priest_snuff": (["candle blow out", "extinguish flame sizzle"], 5, 0.2, 15),
    # g1.3.672 등불을 삼키는 자: 목 긴 새와 낙타의 쉰 울음, 부리 부딪침, 꿀꺽 넘기는 목, 찌그러지는 등롱(r_lamp.py)
    "vo_gulper": (["camel growl", "goose hiss", "heron", "crane bird call"], 6, 0.4, 80),
    "gulper_beak": (["stork", "wood clap", "wood block hit"], 4, 0.1, 20),
    "gulper_throat": (["swallow gulp throat", "gulping drink"], 6, 0.2, 15),
    "gulper_lantern": (["lantern", "metal lantern", "metal cage rattle"], 4, 0.2, 20),
    "carry_groan": (["metal groan"], 4, 1.0, 40),
    "carry_slam": (["iron door", "anvil"], 5, 0.5, 12),
    "carry_chain": (["anchor"], 2, 5.0, 60),
    "carry_hiss": (["steam hiss", "hydraulic", "sizzle water"], 3, 2.0, 60),
    "carry_melt": (["lava"], 1, 10.0, 70),
    "carry_gong": (["foundry"], 1, 10.0, 40),
    # g1.3.676 저수조의 얼음 군주: 금이 가는 호수 얼음, 부러지는 고드름, 찬물, 물방울, 낮고 느린 숨
    "rime_crack": (["ice crack", "ice cracking lake"], 6, 5.0, 70),
    "rime_shard": (["icicle", "ice cubes"], 4, 10.0, 20),
    "rime_water": (["splash water small"], 2, 2.0, 20),
    "rime_drip": (["water drip cave"], 2, 30.0, 50),
    "vo_rime": (["monster breath low"], 3, 4.0, 90),
    # g1.3.681 묘지의 군주 바르곤: 밀리는 돌뚜껑, 삽으로 뜨는 흙, 마른 뼈, 끌리는 사슬, 낮은 종, 웅얼거리는 목소리
    "tomb_lid": (["stone sarcophagus", "stone lid", "rock drag concrete"], 5, 70.0, 20),
    "tomb_dirt": (["gravel shovel dirt", "shovel dirt"], 3, 14.0, 20),
    "tomb_bones": (["bones"], 3, 10.0, 20),
    "tomb_chain": (["chain drag heavy"], 1, 30.0, 20),
    "tomb_bell": (["church bell low"], 1, 20.0, 20),
    # g1.3.765 잿빛 왕 오슬란의 문: 무거운 나무 문짝이 닫히고 빗장이 걸쇠에 떨어진다(r_king.py)
    "king_leaf": (["church door", "wooden door slam", "barn door"], 5, 0.8, 14),
    # g1.3.766 문서 지키는 파수장의 문서함: 덜컹거리는 서랍, 쏟아지는 낱장, 넘어지는 장(r_king.py)
    "case_drawer": (["wooden drawer", "drawer open", "drawer"], 5, 0.4, 10),
    "case_paper": (["paper rustle", "papers falling"], 4, 0.5, 15),
    "case_fall": (["furniture fall", "bookshelf"], 3, 0.4, 12),
    # g1.3.781 제7호의 대기 번호: 번호표가 찍혀 나오고, 부르는 종과 돌판이 올라오는 소리(r_king.py)
    "ticket_punch": (["typewriter bell"], 4, 0.2, 8),
    "ticket_bell": (["service bell", "desk bell"], 4, 0.4, 10),
    "king_bar": (["wood plank drop", "log drop", "deadbolt"], 5, 0.3, 8),
    "vo_bargon": (["zombie groan old", "low whisper"], 2, 23.0, 20),
}


def curl(url: str, out: str | None = None) -> bytes:
    cmd = ["curl", "-sL", "-m", "300", "--retry", "3", "-A", "Mozilla/5.0", url]
    if out:
        cmd += ["-o", out]
    r = subprocess.run(cmd, capture_output=True, check=True)
    return r.stdout


def search(q: str, page: int = 1) -> list[dict]:
    qs = urllib.parse.urlencode({"q": q, "f": 'license:"Creative Commons 0"', "s": "Downloads (most first)", "page": page})
    h = curl("https://freesound.org/search/?" + qs).decode("utf-8", "replace")
    out = []
    for m in re.finditer(r'data-sound-id="(\d+)"\s+data-username="([^"]*)".*?data-ogg="([^"]*)".*?data-title="([^"]*)"\s+data-duration="([\d.]+)"', h, re.S):
        sid, user, ogg, title, dur = m.groups()
        out.append({"id": int(sid), "user": html.unescape(user), "title": html.unescape(title), "dur": float(dur),
                    "url": ogg.replace("-lq.ogg", "-hq.ogg")})
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--refresh", action="store_true")
    a = ap.parse_args()
    data = json.load(open(LIST, encoding="utf-8")) if os.path.exists(LIST) and not a.refresh else {}
    for grp, (qs, n, lo, hi) in QUERIES.items():
        if grp in data:   # 목록에 있으면 다시 검색하지 않음(손으로 뺀 것 — 총소리·닭 등 — 이 되살아나지 않게)
            continue
        got, seen = [], set()
        for q in qs:
            for s in search(q):
                if s["id"] in seen or not (lo <= s["dur"] <= hi):
                    continue
                seen.add(s["id"])
                got.append(s)
        data[grp] = got[:n]
        print(grp, len(data[grp]), [s["title"][:24] for s in data[grp]])
    json.dump(data, open(LIST, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    n = 0
    for grp, items in data.items():
        d = os.path.join(SRC, "freesound", grp)
        os.makedirs(d, exist_ok=True)
        for s in items:
            p = os.path.join(d, f"FS{grp}_{s['id']}.ogg")
            if not os.path.exists(p) or os.path.getsize(p) < 1000:
                curl(s["url"], p)
                n += 1
    # 목록에서 뺀 소리(손으로 거른 것)가 원재료 폴더에 남아 섞이지 않게 지움
    keep = {f"FS{g}_{s['id']}.ogg" for g, items in data.items() for s in items}
    for d in os.listdir(os.path.join(SRC, "freesound")):
        for f in os.listdir(os.path.join(SRC, "freesound", d)):
            if f not in keep:
                os.remove(os.path.join(SRC, "freesound", d, f))
    print("받음", n)


if __name__ == "__main__":
    sys.exit(main())
