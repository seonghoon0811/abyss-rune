# 심연의 룬 — Godot 4 본 게임 (`game/`)

엔진: Godot 4.7.2 + GDScript(정적 타입) · 그리기: Compatibility · 결정 2026. 12. 15.
구조 기준: 프로젝트 문서 `claude/Godot-기본-구조-설계서.md` · 수치 기준: `claude/쿼터뷰-Q2-기준서.md`, `claude/쿼터뷰-Q3-기준서.md`

## 폴더
| 폴더 | 내용 |
| --- | --- |
| `data/` | 모든 숫자(`balance.json`)와 키 배치(`input.json`). 불러올 때 `src/core/data_schema.gd`로 검사 |
| `src/core/` | 데이터·난수(규칙/연출 분리)·고정 간격 시계·규칙→화면 소식함 |
| `src/sim/` | 규칙 세계. 노드·화면을 모름 → 화면 없이 봇이 돌림 |
| `src/view/` | 3D 화면·카메라·HUD. 규칙을 읽기만 함 |
| `src/app/` | 흐름(Main)과 입력(InputRouter: 마우스·키 → PlayerCmd) |
| `tests/` | `run_tests.gd` 단위 시험 · `bot.gd` 봇 판 · `shots.gd` 화면 캡처 · `perf.gd` 프레임 시간 · `stutter.gd` 끊김 · `lookdev.gd` 재질·모델 비교 · `motion.gd` 달리기·돌기·멈춤 때 망토·몸 기울임 확대 캡처(`--fixed-fps 60` 필요) |
| `tools/` | `get_godot.sh` 엔진 받기 · `ci.sh` 자동 검사·내보내기(자동 배포와 같은 순서) · `assets/` 그림 자료 굽기 · `maps/` 지도 만들기 |
| `assets/` | 캐릭터·무기·소품 모델과 질감. 출처·라이선스는 `assets/LICENSES.md`, 변경 기록은 `CHANGELOG.md` |

## 실행
```
godot --path game                                   # 게임
godot --headless --path game -s res://tests/run_tests.gd
godot --headless --path game -s res://tests/bot.gd -- --seeds=5 --seconds=120
bash game/tools/ci.sh /tmp/build                    # 자동 배포와 같은 전체 검사
```
웹 시험판 주소: `https://seonghoon0811.github.io/abyss-rune/g1/` · 윈도우 exe: 자동 배포 실행 결과의 산출물(`abyss-rune-g1-windows`)

## 단계(G1)
| 단계 | 내용 | 상태 |
| --- | --- | --- |
| 0 | 뼈대 · 데이터 검사 · 고정 간격 · 시험·봇·캡처 · 자동 배포 | g1.0.0 |
| 1 | 지도(필드 + 던전) · 길 찾기 · 카메라 · 우클릭 이동 · 미니맵 · 그래픽 단계(F4, 웹은 fps 낮으면 자동 낮춤) · 불러오는 화면(지도·셰이더 미리 굽기) · 기본 그래픽 바탕(마네킹·질감·모델) | g1.1.3 |
| 1+ | 카메라 45° · 둥근 윤곽 벽 · 미니맵 회전 · 던전 생성기(판 시드) · 두손 대검 서기·달리기 · 바닥 경계선 없애기 · 잿빛 색 · 주인공 광전사 차림(옷·머리·망토·방패·룬 함) | g1.1.7 |
| 1++ | 성능 1차(그림자·바닥·화소 상한) · 대검 두 손 쥐기(왼손 IK) · 건물·벽·나무 뒤 가림 처리 · 직접 지은 폐허 조각 14종 · 필드 다시 꾸미기(폐허·돌길·테두리 4종·석상·등불·룬 유물) · 지도 균형 자동 점검 · 주인공 외곽 빛 | g1.1.8 |
| 2 | 캐릭터 모델·동작 · 좌클릭 공격(적 집기·다가가 때리기·3타) · 대시 | |
| 3 | 손 스킬 5개 · 룬빛 · 자동 칸 4개 | |
| 4 | 몹 4종 · 네임드 · 보스 · 피격·죽음 동작 | |
| 5 | HUD · 큰 지도 · 결과 화면·설문 | |
| 6 | 전체 점검 → G1 배포 → 사람 플레이 | |

## 예정: PC판 성능 시험
그래픽을 더 쌓기 전에 **윈도우 exe**로 잰다(웹 수치로 판단하지 않음). 상태: 아직 안 함.
- 조건: 성훈 님 PC(GTX 1660 Super), 목표 최대 몹 수 + 스킬 효과를 한 화면에. 몹은 4단계에서 들어가므로 그 전에는 마네킹을 여러 개 띄운 임시 장면으로 잰다
- 목표: 60fps 안팎. 최적화해도 크게 못 미치면 엔진을 다시 검토
- 최대 몹 수: 미정(성훈 님 확인 필요)

## 지도 만들기
지도는 `tools/maps/build_maps.py`가 `data/maps/*.json`을 만든다(직접 고치지 말고 스크립트를 고친다).
`python3 game/tools/maps/build_maps.py --preview /tmp/maps` → 위에서 본 그림으로 확인.
걷기 판정·길 찾기는 지도 모양을 0.5m 격자로 구운 `NavGrid` 하나가 기준(Godot AStarGrid2D + 당겨 펴기).
