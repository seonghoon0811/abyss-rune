# 심연의 룬 (Abyss Rune)

다크 판타지 **쿼터뷰 액션 RPG(핵앤슬래시) + 서바이버식 물량전** 웹 게임 (취미 프로젝트, 2026. 12. 2. 장르 전환 — 설계 진행 중).

> 기준 문서는 claude.ai 「게임 만들기」 프로젝트(`claude/DESIGN.md`·`claude/게임-규칙서.md`). 저장소 요약은 [`docs/DESIGN.md`](docs/DESIGN.md). 루트 `src/`(v0.10.x)는 **예전 컨셉(로그라이트·자동 스킬 샤워)** 그대로 보존된 버전입니다.

- 플레이(기존 v0.10.x): https://seonghoon0811.github.io/abyss-rune/
- **새 방향 프로토타입 1**: https://seonghoon0811.github.io/abyss-rune/proto1/ — 기준 문서 [`docs/DESIGN.md`](docs/DESIGN.md), 설명 [`proto1/README.md`](proto1/README.md)
- 변경 기록: 커밋 기록 + claude.ai 프로젝트 문서 `CHANGELOG.md`

## 폴더
| 경로 | 내용 |
| --- | --- |
| `src/page.html` | 화면 틀(HTML). `<!--CSS-->`, `<!--JS-->` 자리에 아래 파일이 들어감 |
| `css/style.css` | 화면 스타일 |
| `src/01_core.js` ~ `src/11_hud_ui.js` (`06_playlog.js` = 플레이 기록) | 게임 코드. 파일 이름 순서대로 이어 붙여 하나의 스크립트가 됨(01이 `{`로 열고 11이 `}`로 닫음) |
| `data/balance.json` | 밸런스 상수 30종(물량·피해·보스·경험치·스킬 보정 등). 숫자만 바꾸면 되고 코드는 고치지 않음. 합칠 때 스크립트 맨 앞에 `BALANCE`로 들어감 |
| `spr/` | 캐릭터·몬스터 그림(Mixamo 모델을 8방향으로 미리 찍은 webp) |
| `tools/bot.js` | 봇 시뮬레이션: `node tools/bot.js dist/index.html dodge 6 1` (무대응 idle / 회피 dodge, 분, 판수, 직업:무기, 시드) |
| `tools/datacheck.js` | 데이터 검사: balance.json 숫자, 코드가 읽는 상수 존재, 스킬 진화·융합 재료 참조 |
| `tools/bundle.py` | 위 파일을 `dist/index.html` 한 파일로 합침 |
| `tools/playlog_webapp.gs` | 플레이 기록 수신 웹앱(구글 시트에 붙이는 Apps Script, 탭 runs·picks·bosses·feedback). 배포 주소를 `src/06_playlog.js`의 `PLOG_URL`에 넣으면 판이 끝날 때 자동 전송 |
| `tools/smoke.js` | 자동 검사: 9개 무기 계열로 40초씩 실행해 오류·NaN·플레이 기록 확인 |

## 만들기·검사
```
python3 tools/bundle.py          # dist/index.html 생성
node tools/smoke.js dist/index.html
```
main에 올라오면 GitHub Actions가 합치기 → 문법·데이터·버전(타이틀 = 커밋 제목)·실행 검사 → 통과하면 배포 → 배포된 주소 버전 확인을 자동으로 한다. 검사에 실패하면 배포하지 않는다. 봇 짧은 실행은 경고만 낸다.
