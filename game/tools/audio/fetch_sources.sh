#!/usr/bin/env bash
# 소리 원재료(실제 녹음)를 받는다. 결과 소리(game/assets/audio)만 저장소에 두고 원재료는 받아서 가공한다.
#  - Oculus Audio Pack 1 (CC BY 4.0, 크레딧 필요) + Meta 피아노·나일론 기타 (CC0): facebookincubator/Meta-open-sound
#  - Kenney Impact / Interface / RPG / UI Audio (CC0, 2014 기부 팩 포함)
# 사용: bash game/tools/audio/fetch_sources.sh [받을 폴더, 기본 /tmp/audio_src]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="${1:-/tmp/audio_src}"
mkdir -p "$DIR" && cd "$DIR"
[ -d meta ] || git clone -q --depth 1 https://github.com/facebookincubator/Meta-open-sound meta
[ -d kenney_packs ] || git clone -q --depth 1 https://github.com/mge372585-png/kenney-audio-packs kenney_packs
[ -d kenney_rpg ] || git clone -q --depth 1 https://github.com/ismetcabbar9-oss/kenney-audio-assets kenney_rpg
mkdir -p kenney
for z in kenney_packs/*.zip; do unzip -qo "$z" -d "kenney/$(basename "$z" .zip)"; done
echo "원재료 준비: $DIR"
# Freesound CC0 녹음(g1.3.195~): 목록 tools/audio/freesound_cc0.json 그대로 받음(freesound.org·cdn.freesound.org 접속 필요)
AUDIO_SRC="$DIR" python3 -I "$HERE/fetch_freesound.py" || echo "Freesound 받기 실패 — 바람·불 등은 합성으로만 구워짐"
