"""직업 소개의 기술 미리 보기 묶기: tests/evo_film.gd가 찍은 낱장 → assets/ui/skill_clips/<직업>_<칸>.webp(320×180 × 24칸, 6×4).
1) python3 game/tools/ui/skill_clips.py --lists /tmp/clips     # 직업마다 찍을 목록(<직업>.txt)
2) 직업마다: xvfb-run -a -s "-screen 0 800x450x24" godot --path game --rendering-driver opengl3 --fixed-fps 12 --resolution 800x450 \\
     -s res://tests/evo_film.gd -- --cold --bare --fps=12 --class=berserker --list=/tmp/clips/berserker.txt --out=/tmp/clips/berserker
3) python3 game/tools/ui/skill_clips.py /tmp/clips
처음 끼워진 기술이나 그 연출이 바뀌면 다시 찍는다."""
import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..")
OUT = os.path.join(GAME, "assets", "ui", "skill_clips")
SLOTS = ("slash", "skill_q", "skill_w", "skill_e", "skill_r", "ult")
N, W, H = 24, 320, 180
BOX = (250, 24, 730, 294)   # 800×450 가운데 주인공과 앞의 적만
FIX = {("hunter", "skill_e")}   # 뒤로 멀리 물러나는 기술: 카메라를 세우고 화면을 넓게
WIDE = (0, 0, 800, 450)


def lists(d):
    classes = json.load(open(os.path.join(GAME, "data", "balance.json"), encoding="utf-8"))["classes"]
    os.makedirs(d, exist_ok=True)
    for cid, c in classes.items():
        if not isinstance(c, dict):
            continue
        lo = {**c["loadout"], **(c.get("wip_off") or {}).get("loadout", {}), "slash": "slash"}
        rows = [f"{s}|{lo[s]}|-|-|8|{90 if s == 'slash' else 60}|-|2.4|-|{'skill_w' if s == 'slash' else s}{'|fix' if (cid, s) in FIX else ''}" for s in SLOTS]
        open(os.path.join(d, cid + ".txt"), "w").write("\n".join(rows))


def lift(im):
    """작게 보아도 읽히게 어두운 데를 올린다(게임 화면 그대로는 들판 밤이라 거의 검다)."""
    return im.point([min(255, round(255 * (v / 255) ** .72 * 1.06)) for v in range(256)] * 3)


def pack(d):
    os.makedirs(OUT, exist_ok=True)
    for cid in ("berserker", "hunter", "mage"):
        for s in SLOTS:
            sheet = Image.new("RGB", (W * 6, H * 4))
            for i in range(N):
                im = Image.open(os.path.join(d, cid, f"{s}_{i + 1:03d}.jpg")).convert("RGB")
                sheet.paste(lift(im.crop(WIDE if (cid, s) in FIX else BOX).resize((W, H), Image.LANCZOS)), (i % 6 * W, i // 6 * H))
            sheet.save(os.path.join(OUT, f"{cid}_{s}.webp"), quality=80)


if __name__ == "__main__":
    lists(sys.argv[2]) if sys.argv[1] == "--lists" else pack(sys.argv[1])
