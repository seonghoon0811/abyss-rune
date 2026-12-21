"""집 PC → 클라우드 파일 넘기기: 저장소의 `mh-drop` 가지(본 코드와 따로 사는 고아 가지)에 파일을 올린다.

집 PC에는 git 설치·로그인이 없어서 MinGit 휴대판 + 이 저장소 전용 배포 열쇠(deploy key)로 SSH push 한다.
  python -I drop_push.py r1 C:/AbyssMH/Saved/Faces/r1/sheet.jpg C:/AbyssMH/Saved/Faces/r1/manifest.json ...
  python -I drop_push.py export C:/AbyssMH/Saved/Export/Hero.zip
첫 인자 = 가지 안 폴더 이름, 나머지 = 올릴 파일(폴더를 주면 그 안 파일 전부). 한 파일 95MB가 넘으면 멈춘다(GitHub 한도 100MB).
가지는 얕게(depth 1) 받아 쓰고, 처음이면 빈 고아 가지를 만든다 — 본 코드(main 160MB)는 받지 않는다.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys

GIT = os.environ.get("ABYSS_GIT", "C:/AbyssMH/tools/mingit/cmd/git.exe")
KEY = os.environ.get("ABYSS_KEY", "C:/AbyssMH/keys/abyss_drop")
SSH = os.environ.get("ABYSS_SSH", "C:/Windows/System32/OpenSSH/ssh.exe")
# 집 PC 인터넷은 SSH 22번 포트가 막혀 있어 443번(ssh.github.com)으로 간다(12-22 확인)
REPO = os.environ.get("ABYSS_REPO", "ssh://git@ssh.github.com:443/seonghoon0811/abyss-rune.git")
WORK = os.environ.get("ABYSS_DROP", "C:/AbyssMH/drop")
BRANCH = "mh-drop"
LIMIT = 95 * 1024 * 1024


def git(*a: str, check: bool = True) -> subprocess.CompletedProcess:
    env = dict(os.environ)
    env["GIT_SSH_COMMAND"] = f'"{SSH}" -i "{KEY}" -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new'
    r = subprocess.run([GIT, "-C", WORK, *a], env=env, capture_output=True, text=True)
    if check and r.returncode != 0:
        raise SystemExit(f"git {' '.join(a)} 실패:\n{r.stdout}\n{r.stderr}")
    return r


def ensure_repo() -> None:
    os.makedirs(WORK, exist_ok=True)
    if not os.path.isdir(os.path.join(WORK, ".git")):
        git("init", "-q")
        git("remote", "add", "origin", REPO)
        git("config", "user.name", "abyss-rune home PC")
        git("config", "user.email", "home-pc@abyss-rune.invalid")
        git("config", "core.autocrlf", "false")
    if git("fetch", "--depth", "1", "origin", BRANCH, check=False).returncode == 0:
        git("checkout", "-q", "-B", BRANCH, "FETCH_HEAD")
        git("reset", "-q", "--hard", "FETCH_HEAD")
    else:   # 처음: 빈 고아 가지
        git("checkout", "-q", "--orphan", BRANCH)
        with open(os.path.join(WORK, "README.md"), "w", encoding="utf-8") as f:
            f.write("# mh-drop\n집 PC(언리얼·메타휴먼)에서 만든 사진·내보낸 파일을 클라우드로 넘기는 가지. 게임 코드 없음.\n")
        git("add", "README.md")


def main() -> None:
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    sub, srcs = sys.argv[1], sys.argv[2:]
    files = []
    for s in srcs:
        if os.path.isdir(s):
            files += [os.path.join(s, n) for n in sorted(os.listdir(s)) if os.path.isfile(os.path.join(s, n))]
        else:
            files.append(s)
    big = [f for f in files if os.path.getsize(f) > LIMIT]
    if big:
        raise SystemExit(f"95MB 넘음(나눠서 올릴 것): {big}")
    ensure_repo()
    dst = os.path.join(WORK, sub)
    os.makedirs(dst, exist_ok=True)
    for f in files:
        shutil.copy2(f, os.path.join(dst, os.path.basename(f)))
    git("add", "-A")
    if git("diff", "--cached", "--quiet", check=False).returncode == 0:
        print("바뀐 것 없음")
        return
    git("commit", "-q", "-m", f"{sub}: {len(files)}개")
    git("push", "-q", "origin", f"{BRANCH}:{BRANCH}")
    head = git("rev-parse", "--short", "HEAD").stdout.strip()
    print(f"올림: {BRANCH} {head} {sub}/ ({len(files)}개)")


if __name__ == "__main__":
    main()
