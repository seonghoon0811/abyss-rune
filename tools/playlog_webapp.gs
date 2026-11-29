/**
 * 심연의 룬 플레이 기록 수신 웹앱 (v0.10.7~)
 * 게임이 판이 끝날 때 보내는 기록을 받아 이 시트에 저장한다. 이 웹앱은 받기만 하고 데이터를 내보내지 않는다.
 *  - runs     : 판별 요약 1줄 (같은 판을 다시 보내면 그 줄을 덮어씀) + 성능·오류·별점
 *  - picks    : 레벨업마다 제시된 카드 3장과 고른 카드 (선택률·승률 분석)
 *  - bosses   : 보스 등장·처치 (처치 시간·남은 체력)
 *  - feedback : 결과 화면 별점·한 줄 의견
 *  - 드라이브 'abyss-rune-playlog' 폴더 : 판 전체 기록(JSON)
 *  - testers  : (v0.10.30) 테스터 코드 발급표. 코드 · 테스터 ID(TS-01) · 이름(기호) · 상태(활성/정지) — 시트에서 직접 추가·정지
 *               (v0.10.31) 게임에서 가입 신청(아이디·비밀번호·닉네임) → 상태 '대기' 줄 생성 → 운영자가 '승인'으로 바꾸면 로그인 가능
 *               상태: 활성(코드 발급)·승인 = 사용 가능 / 대기 = 승인 전 / 정지 = 막음 / 초기화 = 다음 로그인 때 새 비밀번호로 설정
 *               비밀번호는 해시(솔트+SHA-256 반복)로만 저장하고, 로그인하면 기기별 토큰을 준다(토큰도 해시로 저장, 계정당 최근 5개)
 *  - saves    : (v0.10.30) 테스터별 룬 제단 진행(영혼석·강화·도감·자동 정리 설정). 로그인한 본인에게만 돌려준다
 * 이름·연락처는 받지 않는다. 게스트는 무작위 ID(T-XXXXXX), 코드로 로그인한 테스터는 테스터 ID(TS-NN)로 구분한다.
 *
 * 배포: script.new(독립 스크립트) > 붙여넣기 > SHEET_ID 확인 > setup 실행(권한 승인) >
 *       배포 > 새 배포 > 웹 앱 (실행: 나 / 액세스: 모든 사용자) > /exec 주소를 게임 PLOG_URL에 넣는다.
 * 코드 수정 후: 배포 > 배포 관리 > 연필 > 버전 '새 버전' > 배포 (주소 유지)
 */
const SHEET_ID = '1pFWh6WGiBP0J7vSeGYHbemxLzCYiyHOBoT2BMJFenR0'; // 「심연의 룬 플레이 기록」 시트 (다른 시트로 바꾸려면 주소의 /d/ 뒤 ID)
const FOLDER_NAME = 'abyss-rune-playlog';
const MAX_BYTES = 600000;
const TABS = {
  runs: ['받은 시각', '테스터', '판 ID', '버전', '날짜', '직업', '무기', '입력', '화면', '그래픽',
    '영구 강화', '결과', '시간(초)', '처치', '막', '스테이지', '레벨', '레벨업 수', '사망 원인', '최종 스킬',
    '평균 FPS', '최저 FPS', '30fps 미만 비율(%)', '갱신 ms', '그리기 ms', '최대 적 수', '오류 수', '오류 내용',
    '별점', '의견', '사건 수', '잘림', '종료 횟수', '원본 기록', '룬 제단', '스킬 피해'],
  picks: ['받은 시각', '테스터', '판 ID', '버전', '직업', '무기', '시간(초)', '막', '스테이지', '레벨',
    '제시 1', '제시 2', '제시 3', '고른 카드', '건너뜀'],
  bosses: ['받은 시각', '테스터', '판 ID', '버전', '직업', '무기', '사건', '보스', '종류', '시간(초)', '막', '레벨',
    '처치 시간(초)', '남은 체력(%)'],
  feedback: ['받은 시각', '테스터', '판 ID', '버전', '직업', '무기', '결과', '시간(초)', '별점', '의견'],
  testers: ['코드', '테스터 ID', '이름(기호)', '상태', '발급일', '마지막 접속', '판 수', '메모', '아이디', '비밀번호(해시)', '로그인 토큰(해시)'],
  saves: ['테스터 ID', '저장 시각', '버전', '영혼석', '강화 합계', '저장 내용']
};
const SAVE_MAX = 45000;  // 시트 칸 하나 한도(50,000자) 안쪽
const FAIL_MAX = 40;     // 10분 동안 틀린 코드·비밀번호가 이만큼 쌓이면 로그인을 잠시 막는다(맞히기 방지)
const PW_FAIL_MAX = 5;   // 아이디 하나에 10분 동안 비밀번호를 이만큼 틀리면 그 아이디만 잠시 막는다
const SIGNUP_MAX = 10;   // 10분 동안 가입 신청 최대 수(도배 방지)
const PENDING_MAX = 30;  // 승인 대기 줄이 이만큼 쌓이면 신청을 받지 않는다
const PW_ITER = 300;     // 비밀번호 해시 반복 횟수
const C_EV = TABS.runs.indexOf('사건 수') + 1;   // 지난번에 처리한 사건 수(이후 사건만 picks·bosses에 추가)
const C_RATE = TABS.runs.indexOf('별점') + 1;  // 별점·의견이 이미 있으면 feedback 탭에 다시 넣지 않음

function doPost(e) {
  try {
    const body = (e && e.postData && e.postData.contents) || '';
    if (!body || body.length > MAX_BYTES) return out_({ ok: false, err: 'size' });
    const d = JSON.parse(body), R = d && d.run;
    if (d && d.game === 'abyss-rune' && ['login', 'save', 'signup', 'logout'].indexOf(d.act) >= 0) return acct_(d);
    if (!d || d.game !== 'abyss-rune' || !R || !R.id || !Array.isArray(R.ev)) return out_({ ok: false, err: 'format' });
    let tid = String(d.tid || '').replace(/[^A-Za-z0-9-]/g, '').slice(0, 12) || 'unknown';
    // 테스터 ID(TS-)는 맞는 코드가 함께 와야만 쓴다(코드 없이 남의 ID로 기록하는 것 방지)
    const T = (d.code || d.tok) ? findTester_(d) : null;
    if (T && T.ok) tid = T.tid;
    else if (/^TS-/i.test(tid)) tid = ('X' + tid).slice(0, 12);
    const id = String(R.id).replace(/[^A-Za-z0-9]/g, '').slice(0, 16);

    const lock = LockService.getScriptLock();
    lock.waitLock(20000);
    try {
      const now = new Date();
      const url = saveRaw_(tid + '_' + id + '.json', body);
      const runs = sheet_('runs');
      const at = findRun_(runs, tid, id);
      let prevEv = 0, prevFb = false;
      if (at > 0) {
        prevEv = Number(runs.getRange(at, C_EV).getValue()) || 0;
        const fv = runs.getRange(at, C_RATE, 1, 2).getValues()[0];
        prevFb = fv[0] !== '' || fv[1] !== '';
      }
      const S = summary_(now, tid, id, R, url);
      if (at > 0) runs.getRange(at, 1, 1, S.row.length).setValues([S.row]);
      else runs.appendRow(S.row);
      if (T && T.ok) {
        T.sh.getRange(T.row, 6).setValue(now);
        if (at <= 0) T.sh.getRange(T.row, 7).setValue((Number(T.sh.getRange(T.row, 7).getValue()) || 0) + 1);
      }

      const base = [now, tid, id, s_(R.v), s_(R.cls), s_(R.wt)];
      const newEv = R.ev.slice(prevEv);
      const picks = newEv.filter(x => x.ev === 'levelup').map(x => {
        const o = Array.isArray(x.offer) ? x.offer : [];
        return base.concat([num_(x.t), num_(x.act), num_(x.st), num_(x.lv),
          s_(o[0]), s_(o[1]), s_(o[2]), x.pick === 'skip' ? '' : s_(x.pick), x.pick === 'skip' ? 'Y' : '']);
      });
      appendRows_('picks', picks);
      const bosses = newEv.filter(x => x.ev === 'boss_spawn' || x.ev === 'boss').map(x =>
        base.concat([x.ev === 'boss' ? '처치' : '등장', s_(x.name), kindName_(x.kind), num_(x.t), num_(x.act), num_(x.lv),
          x.ev === 'boss' ? num_(x.sec) : '', x.ev === 'boss' ? num_(x.hp) : '']));
      appendRows_('bosses', bosses);
      if (R.fb && (R.fb.r || R.fb.t) && !prevFb) {
        appendRows_('feedback', [base.concat([S.result, S.sec, num_(R.fb.r) || '', s_(R.fb.t)])]);
      }
    } finally {
      lock.releaseLock();
    }
    return out_({ ok: true });
  } catch (err) {
    return out_({ ok: false, err: String(err && err.message || err).slice(0, 200) });
  }
}

/** 주소를 브라우저로 열었을 때 살아 있는지만 알려 준다(데이터는 돌려주지 않음) */
function doGet() {
  return out_({ ok: true, msg: '심연의 룬 플레이 기록 수신 중' });
}

function summary_(now, tid, id, R, url) {
  const ev = R.ev;
  const last = ev[ev.length - 1] || {};
  const ends = ev.filter(x => x.ev === 'run_end');
  const end = ends[ends.length - 1] || {};
  const deaths = ev.filter(x => x.ev === 'death');
  const death = deaths[deaths.length - 1];
  const result = end.quit ? '포기' : (death && !end.win) ? '사망' : end.win ? '클리어' : '진행 중 끊김';
  const sec = num_(end.sec != null ? end.sec : last.t);
  const p = R.perf || {};
  const n = p.n || 0;
  const err = Array.isArray(R.err) ? R.err : [];
  const fb = R.fb || {};
  const row = [
    now, tid, id, s_(R.v), s_(R.date), s_(R.cls), s_(R.wt), s_(R.input), s_(R.screen), ['낮음', '보통', '높음'][R.q] || '',
    num_(R.metaUp), result, sec, num_(end.kills), num_(last.act), num_(last.st), num_(last.lv),
    ev.filter(x => x.ev === 'levelup').length, death ? s_(death.src) : '',
    Array.isArray(end.skills) ? s_(end.skills.join(', ')) : '',
    n ? round_(p.fs / n) : '', n ? round_(p.min) : '', n ? round_(p.low / n * 100) : '',
    n ? round_(p.u / n) : '', n ? round_(p.r / n) : '', n ? num_(p.maxE) : '',
    err.length, s_(err.join(' | ')),
    fb.r ? num_(fb.r) : '', s_(fb.t || ''),
    ev.length, R.cut ? 'Y' : '', Math.max(R.endK || 0, ends.length), url, s_(R.rune || ''),
    Array.isArray(R.dmg) ? s_(R.dmg.slice(0, 6).map(x => String(x.n || x.k) + ' ' + num_(x.p) + '%').join(' · ')) : ''
  ];
  return { row: row, result: result, sec: sec };
}

function findRun_(sh, tid, id) {
  const n = sh.getLastRow() - 1;
  if (n <= 0) return -1;
  const keys = sh.getRange(2, 2, n, 2).getValues(); // 테스터, 판 ID
  for (let i = n - 1; i >= 0; i--) if (keys[i][0] === tid && String(keys[i][1]) === id) return i + 2;
  return -1;
}

function sheet_(name) {
  const ss = SpreadsheetApp.openById(SHEET_ID);
  let sh = ss.getSheetByName(name);
  if (!sh) sh = ss.insertSheet(name);
  const head = TABS[name];
  if (sh.getLastRow() === 0) {
    sh.appendRow(head);
    sh.setFrozenRows(1);
    sh.getRange(1, 1, 1, head.length).setFontWeight('bold').setBackground('#2b1d1d').setFontColor('#f1e4cf');
  } else if (head) {
    // 새 버전에서 열이 늘면 칸을 넓히고 머리글만 채운다(기존 열 순서는 그대로)
    const mc = sh.getMaxColumns();
    if (mc < head.length) sh.insertColumnsAfter(mc, head.length - mc);
    if (sh.getRange(1, head.length).getValue() === '') {
      sh.getRange(1, 1, 1, head.length).setValues([head]).setFontWeight('bold').setBackground('#2b1d1d').setFontColor('#f1e4cf');
    }
  }
  return sh;
}

function appendRows_(name, rows) {
  if (!rows.length) return;
  const sh = sheet_(name);
  sh.getRange(sh.getLastRow() + 1, 1, rows.length, rows[0].length).setValues(rows);
}

function saveRaw_(name, body) {
  const it = DriveApp.getFoldersByName(FOLDER_NAME);
  const folder = it.hasNext() ? it.next() : DriveApp.createFolder(FOLDER_NAME);
  const fs = folder.getFilesByName(name);
  const f = fs.hasNext() ? fs.next() : null;
  if (f) { f.setContent(body); return f.getUrl(); }
  return folder.createFile(name, body, 'application/json').getUrl();
}

/* ===== v0.10.30 테스터 계정 · v0.10.31 가입 신청·승인 ===== */
/** 코드 표기 차이(소문자·띄어쓰기·하이픈·앞의 RUNE)는 무시하고 비교한다 */
function normCode_(c) { return String(c || '').toUpperCase().replace(/[^A-Z0-9]/g, '').replace(/^RUNE/, '').slice(0, 16); }
function normUid_(u) { return String(u || '').trim().toLowerCase(); }
const NCOL = 11; // testers 탭 열 수

function sha_(t) {
  return Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, String(t), Utilities.Charset.UTF_8)
    .map(b => ((b + 256) % 256).toString(16).padStart(2, '0')).join('');
}
function pwHash_(pw, salt) {
  let h = sha_(salt + ':' + pw);
  for (let i = 0; i < PW_ITER; i++) h = sha_(h + salt);
  return 'v1$' + salt + '$' + h;
}
function pwOk_(pw, stored) {
  const p = String(stored || '').split('$');
  return p.length === 3 && pwHash_(pw, p[1]) === String(stored);
}
function newToken_() { return (Utilities.getUuid() + Utilities.getUuid()).replace(/-/g, ''); }

function testerRows_() {
  const sh = sheet_('testers');
  const n = sh.getLastRow() - 1;
  return { sh: sh, v: n > 0 ? sh.getRange(2, 1, n, NCOL).getValues() : [] };
}
function testerAt_(sh, v, i) {
  const st = String(v[i][3]).trim();
  return { sh: sh, row: i + 2, tid: String(v[i][1]).trim().slice(0, 12), name: String(v[i][2] || v[i][1]).slice(0, 20), st: st,
    off: st === '정지', wait: st === '대기', reset: st === '초기화', ok: st !== '정지' && st !== '대기',
    uid: normUid_(v[i][8]), pw: String(v[i][9] || ''), tok: String(v[i][10] || '') };
}
/** 코드(초대) 또는 기기 토큰으로 테스터 찾기. 문자열을 주면 코드로 본다 */
function findTester_(d) {
  if (typeof d === 'string') d = { code: d };
  const R = testerRows_();
  if (d && d.tok) {
    const h = sha_(String(d.tok).slice(0, 80));
    for (let i = 0; i < R.v.length; i++) {
      if (String(R.v[i][1]).trim() && String(R.v[i][10] || '').split(',').indexOf(h) >= 0) return testerAt_(R.sh, R.v, i);
    }
    return null;
  }
  const k = normCode_(d && d.code);
  if (k.length < 6) return null;
  for (let i = 0; i < R.v.length; i++) {
    if (normCode_(R.v[i][0]) === k && String(R.v[i][1]).trim()) return testerAt_(R.sh, R.v, i);
  }
  return null;
}

function findSave_(sh, tid) {
  const n = sh.getLastRow() - 1;
  if (n <= 0) return -1;
  const v = sh.getRange(2, 1, n, 1).getValues();
  for (let i = 0; i < n; i++) if (String(v[i][0]) === tid) return i + 2;
  return -1;
}
function loadSave_(tid) {
  const sv = sheet_('saves');
  const at = findSave_(sv, tid);
  if (at <= 0) return { save: null, at: '' };
  const v = sv.getRange(at, 1, 1, 6).getValues()[0];
  let save = null;
  try { save = JSON.parse(String(v[5] || '')); } catch (e) { save = null; }
  return { save: save, at: v[1] instanceof Date ? v[1].toISOString() : String(v[1] || '') };
}
function addToken_(T) {
  const tok = newToken_();
  const list = [sha_(tok)].concat(T.tok ? T.tok.split(',') : []).filter(String).slice(0, 5);
  T.sh.getRange(T.row, 11).setValue(list.join(','));
  return tok;
}

/** 가입 신청: 상태 '대기' 줄을 만든다. 승인은 운영자가 시트에서 상태를 '승인'으로 바꿔서 한다 */
function signup_(d, cache) {
  const n = Number(cache.get('su_cnt') || 0);
  if (n >= SIGNUP_MAX) return { ok: false, err: 'busy' };
  const uid = normUid_(d.uid), pw = String(d.pw || ''), nick = String(d.nick || '').replace(/[<>"'`\\]/g, '').trim();
  if (!/^[a-z0-9_]{4,16}$/.test(uid)) return { ok: false, err: 'uid' };
  if (pw.length < 6 || pw.length > 64) return { ok: false, err: 'pw' };
  if (nick.length < 1 || nick.length > 12 || /^[=+\-@]/.test(nick)) return { ok: false, err: 'nick' };
  const R = testerRows_();
  let pend = 0, maxNo = 0;
  for (let i = 0; i < R.v.length; i++) {
    const r = R.v[i];
    if (normUid_(r[8]) === uid) return { ok: false, err: 'uid_taken' };
    if (String(r[2]).trim().toLowerCase() === nick.toLowerCase()) return { ok: false, err: 'nick_taken' };
    if (String(r[3]).trim() === '대기') pend++;
    const m = /^TS-(\d+)$/.exec(String(r[1]).trim());
    if (m) maxNo = Math.max(maxNo, Number(m[1]));
  }
  if (pend >= PENDING_MAX) return { ok: false, err: 'full' };
  const tid = 'TS-' + String(maxNo + 1).padStart(2, '0');
  R.sh.appendRow(['', tid, nick, '대기', new Date(), '', 0, '가입 신청', uid, pwHash_(pw, Utilities.getUuid().replace(/-/g, '').slice(0, 16)), '']);
  cache.put('su_cnt', String(n + 1), 600);
  return { ok: true, tid: tid };
}

/** 아이디·비밀번호 로그인 → 기기 토큰 발급. 상태 '초기화'면 이번에 넣은 비밀번호로 새로 정한다 */
function pwLogin_(d, cache, fails) {
  const uid = normUid_(d.uid), pw = String(d.pw || '');
  const fk = 'pf_' + uid.slice(0, 20);
  const pf = Number(cache.get(fk) || 0);
  if (pf >= PW_FAIL_MAX) return { ok: false, err: 'lock' };
  const bad = () => { cache.put(fk, String(pf + 1), 600); cache.put('acct_fail', String(fails + 1), 600); return { ok: false, err: 'badpw' }; };
  if (!uid || pw.length < 1 || pw.length > 64) return bad();
  const R = testerRows_();
  let T = null;
  for (let i = 0; i < R.v.length; i++) if (normUid_(R.v[i][8]) === uid && String(R.v[i][1]).trim()) { T = testerAt_(R.sh, R.v, i); break; }
  if (!T) return bad();
  let reset = false;
  if (T.reset) {
    if (pw.length < 6) return { ok: false, err: 'pw' };
    T.sh.getRange(T.row, 4).setValue('승인');
    T.sh.getRange(T.row, 10, 1, 2).setValues([[pwHash_(pw, Utilities.getUuid().replace(/-/g, '').slice(0, 16)), '']]);
    T.tok = ''; T.ok = true; reset = true;
  } else if (!pwOk_(pw, T.pw)) return bad();
  if (T.wait) return { ok: false, err: 'wait' };
  if (T.off) return { ok: false, err: 'off' };
  cache.put(fk, '0', 1);
  return { ok: true, T: T, tok: addToken_(T), reset: reset };
}

/** login: 본인 저장만 돌려준다 / save: 본인 저장을 덮어쓴다(마지막 저장이 이김) / signup / logout(이 기기 토큰 삭제) */
function acct_(d) {
  const cache = CacheService.getScriptCache();
  const fails = Number(cache.get('acct_fail') || 0);
  if (fails >= FAIL_MAX) return out_({ ok: false, err: 'busy' });
  const lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    if (d.act === 'signup') return out_(signup_(d, cache));
    let T = null, tok = '', reset = false;
    if (d.act === 'login' && d.uid) {
      const r = pwLogin_(d, cache, fails);
      if (!r.ok) return out_(r);
      T = r.T; tok = r.tok; reset = r.reset;
    } else {
      T = findTester_(d);
      if (!T) { cache.put('acct_fail', String(fails + 1), 600); return out_({ ok: false, err: d.tok ? 'tok' : 'code' }); }
      if (d.act === 'logout') {
        const h = sha_(String(d.tok || '').slice(0, 80));
        T.sh.getRange(T.row, 11).setValue(T.tok.split(',').filter(x => x && x !== h).join(','));
        return out_({ ok: true });
      }
      if (T.off) return out_({ ok: false, err: 'off' });
      if (T.wait) return out_({ ok: false, err: 'wait' });
    }
    const now = new Date();
    T.sh.getRange(T.row, 6).setValue(now);
    if (d.act === 'login') {
      const L = loadSave_(T.tid);
      return out_({ ok: true, tid: T.tid, name: T.name, save: L.save, at: L.at, tok: tok || undefined, reset: reset || undefined });
    }
    const s = d.save;
    if (!s || typeof s !== 'object' || Array.isArray(s)) return out_({ ok: false, err: 'format' });
    const txt = JSON.stringify(s);
    if (txt.length > SAVE_MAX) return out_({ ok: false, err: 'size' });
    let up = 0;
    if (s.up && typeof s.up === 'object') Object.keys(s.up).forEach(k => { up += Number(s.up[k]) || 0; });
    const sv = sheet_('saves');
    const at = findSave_(sv, T.tid);
    const row = [T.tid, now, s_(d.v), num_(s.souls), up, txt];
    if (at > 0) sv.getRange(at, 1, 1, 6).setValues([row]);
    else sv.appendRow(row);
    return out_({ ok: true, at: now.toISOString() });
  } finally {
    lock.releaseLock();
  }
}

function kindName_(k) { return k === 'mid' ? '중간' : k === 'guard' ? '수호자' : k === 'final' ? '최종' : s_(k); }
/** 시트 수식으로 해석되지 않게 (=, +, -, @ 로 시작하는 문자열 앞에 ' ) */
function s_(v) {
  const t = v == null ? '' : String(v).slice(0, 500);
  return /^[=+\-@]/.test(t) ? "'" + t : t;
}
function num_(v) { const n = Number(v); return v !== '' && v != null && isFinite(n) ? n : ''; }
function round_(v) { return Math.round(Number(v) * 10) / 10; }

function out_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}

/** 배포 전에 편집기에서 한 번 실행: 권한 승인 + 탭 6개·드라이브 폴더 생성 + 테스트 1판(T-SETUP) */
function setup() {
  Object.keys(TABS).forEach(sheet_);
  const ss = SpreadsheetApp.openById(SHEET_ID);
  const def = ss.getSheetByName('시트1') || ss.getSheetByName('Sheet1');
  if (def && def.getLastRow() === 0 && ss.getSheets().length > 1) ss.deleteSheet(def);
  const id = 'setup' + Date.now().toString(36);
  const fake = { game: 'abyss-rune', tid: 'T-SETUP', run: { id: id, v: 'setup', date: '', cls: 'warrior', wt: 'gsword', ev: [
    { ev: 'run_start', t: 0, act: 1, st: 1, lv: 1 },
    { ev: 'levelup', t: 5, act: 1, st: 1, lv: 2, offer: ['w:a', 'w:b', 'p:c'], pick: 'w:a' },
    { ev: 'boss_spawn', t: 60, act: 1, st: 3, lv: 8, name: '테스트 보스', kind: 'mid' },
    { ev: 'boss', t: 90, act: 1, st: 3, lv: 9, name: '테스트 보스', kind: 'mid', sec: 30, hp: 70 },
    { ev: 'run_end', t: 100, act: 1, st: 3, lv: 9, quit: true, kills: 10, sec: 100, skills: ['a'] }],
    fb: { r: 5, t: '설치 확인' } } };
  const r = doPost({ postData: { contents: JSON.stringify(fake) } });
  Logger.log(r.getContent());
}
