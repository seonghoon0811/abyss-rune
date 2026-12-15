#!/usr/bin/env bash
# Godot 편집기(리눅스) + 필요한 내보내기 틀(웹 단일 스레드·윈도우)만 내려받는다.
# 사용: bash game/tools/get_godot.sh <설치 폴더>   (자동 배포에서는 캐시해 두고 버전이 바뀔 때만 받음)
set -euo pipefail
VER="${GODOT_VERSION:-4.7.2}"
DIR="${1:-$HOME/godot}"
BASE="https://github.com/godotengine/godot-builds/releases/download/${VER}-stable"
mkdir -p "$DIR/templates"
cd "$DIR"
curl -fsSL -o godot.zip "$BASE/Godot_v${VER}-stable_linux.x86_64.zip"
unzip -o -q godot.zip
mv "Godot_v${VER}-stable_linux.x86_64" godot
rm godot.zip
curl -fsSL -o tpl.tpz "$BASE/Godot_v${VER}-stable_export_templates.tpz"
unzip -o -q -j tpl.tpz templates/version.txt templates/web_nothreads_release.zip \
  templates/windows_release_x86_64.exe -d templates
rm tpl.tpz
./godot --headless --version
ls -la templates
