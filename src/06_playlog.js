/* v0.10.1 플레이 기록(지침서 v1.2 17-3): 이 브라우저에 판별로 쌓는다. v0.10.6부터 판이 끝나면 자동 전송(아래), 설정 탭 '파일로 내보내기'는 예비 수단.
   이름·연락처·기기 식별자 같은 개인정보는 기록하지 않는다. 최근 20판, 판당 사건 1,000개까지 보관 */
const PLOG={key:'abyss_log_v1',maxRuns:20,maxEv:1000,runs:[],cur:null};
try{const r=store.get(PLOG.key,[]);if(Array.isArray(r))PLOG.runs=r;}catch(e){}
function gameVer(){try{return(document.getElementById('verTag').textContent||'').trim();}catch(e){return'';}}
const plogCard=c=>c?(c.k+(c.id?':'+c.id:'')+(c.l?'@'+c.l:'')):'';
function plogSave(){try{store.set(PLOG.key,PLOG.runs);}catch(e){}}
function plog(ev,o){const R=PLOG.cur;if(!R||!S||!P)return;if(R.ev.length>=PLOG.maxEv){R.cut=1;return;}
 R.ev.push(Object.assign({ev,t:Math.round(S.t*10)/10,act:S.act,st:S.stage,lv:P.lvl},o||{}));}
function plogStart(){
 let up=0;try{for(const k in meta.up)up+=meta.up[k]||0;}catch(e){}
 PLOG.cur={id:Date.now().toString(36),v:gameVer(),date:new Date().toISOString().slice(0,10),seed:S.seed,cls:P.cls,wt:P.wtype,metaUp:up,
  tid:ACCT.a?ACCT.a.tid:'',rune:runeStr(),
  screen:Math.round(innerWidth)+'x'+Math.round(innerHeight),input:IS_MOBILE?'touch':'kbd',q:(meta.set&&meta.set.q),ev:[]};
 PLOG.runs.push(PLOG.cur);while(PLOG.runs.length>PLOG.maxRuns)PLOG.runs.shift();
 try{PLOG.cur.err0=ERRLOG.length;}catch(e){}
 plog('run_start',{maxHp:P.stats.maxHp});plogSave();setTimeout(plogFlush,1500);
}
/* 마지막으로 맞은 원인 추정: 살아 있는 보스가 가까우면 보스, 아니면 가장 가까운 적(몸통 거리 안), 없으면 탄·장판 */
function plogSrc(){
 const b=S.boss;if(b&&!b.dead&&(b.x-P.x)**2+(b.y-P.y)**2<700*700)return'boss:'+(b.name||'boss');
 let best=null,bd=1e9;for(const e of S.enemies){if(e.dead)continue;const d=(e.x-P.x)**2+(e.y-P.y)**2;if(d<bd){bd=d;best=e;}}
 if(best&&Math.sqrt(bd)<best.r+P.r+30)return(best.named?'named:':best.elite?'elite:':'mob:')+(best.name||(ETYPES[best.type]||{}).n||best.type);
 return S.eproj.length?'projectile':'zone';
}
function plogExport(){
 const data={game:'abyss-rune',exported:new Date().toISOString(),ver:gameVer(),note:'개인정보 없음 · 판별 사건 기록',runs:PLOG.runs};
 const d=new Date(),p=n=>String(n).padStart(2,'0'),name=`abyss-log-${d.getFullYear()}${p(d.getMonth()+1)}${p(d.getDate())}-${p(d.getHours())}${p(d.getMinutes())}.json`;
 try{const url=URL.createObjectURL(new Blob([JSON.stringify(data)],{type:'application/json'}));const a=document.createElement('a');a.href=url;a.download=name;document.body.appendChild(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),4000);
  toast(`플레이 기록 ${PLOG.runs.length}판을 내보냈습니다 · ${name}`);}catch(e){toast('기록 내보내기에 실패했습니다');logErr('plogExport',e);}
}
/* v0.10.6 자동 전송: 판이 끝나면 기록을 구글 시트(Apps Script 웹앱, tools/playlog_webapp.gs)로 보낸다.
   배포 주소(github.io)에서만 보내 봇·로컬 실행 기록이 섞이지 않게 하고, 실패하면 다음 판 시작·끝에 다시 보낸다.
   테스터는 무작위 ID(T-XXXX)로만 구분한다(이름·연락처 없음). */
const PLOG_URL='https://script.google.com/macros/s/AKfycbyEFU8wZ9RIDi4xT8KxJjA_qzaIWT2sTh4-TdWPhJ-X9NWYYt3KycCx0mu3ngrPBAB9/exec'; // Apps Script 웹앱 배포 주소(…/exec). 비어 있으면 전송하지 않고 파일 내보내기만 쓴다
if(meta.set.send===undefined)meta.set.send=true;
function plogTid(){let t=store.get('abyss_tid','');if(!t){let r='';try{const a=new Uint8Array(3);crypto.getRandomValues(a);r=[...a].map(x=>x.toString(16).padStart(2,'0')).join('');}catch(e){r=Date.now().toString(16).slice(-6);}
 t='T-'+r.toUpperCase();store.set('abyss_tid',t);}return t;}
const plogOnline=()=>!!PLOG_URL&&typeof location!=='undefined'&&/\.github\.io$/.test(location.hostname)&&typeof fetch==='function';
const plogCanSend=()=>plogOnline()&&meta.set.send!==false;
/* 판이 끝난 횟수(심연으로 계속하면 한 판에서 여러 번 끝남). 보낸 횟수보다 크면 보낼 기록이 있다 */
const plogEnds=R=>Math.max(R.endK||0,R.ev.filter(x=>x.ev==='run_end').length);
const plogPending=()=>PLOG.runs.filter(R=>plogEnds(R)>(R.sentK||0)).length;
let plogBusy=false;
function plogSt(t){const el=document.getElementById('plogSt');if(el)el.textContent=t;}
async function plogFlush(){
 if(plogBusy||!plogCanSend()||!plogPending())return;plogBusy=true;plogSt('플레이 기록을 보내는 중…');let ok=0,fail=0;
 for(const R of PLOG.runs){const k=plogEnds(R);if(k<=(R.sentK||0))continue;
  const own=ACCT.a&&R.tid===ACCT.a.tid;
  try{const r=await fetch(PLOG_URL,{method:'POST',body:JSON.stringify(Object.assign({game:'abyss-rune',tid:R.tid||plogTid(),run:R},own?acctCred():{}))});const j=await r.json();
   if(!j||!j.ok)throw new Error(j&&j.err||'응답 오류');R.sentK=k;ok++;plogSave();}
  catch(e){fail++;logErr('plogFlush',e);}}
 plogBusy=false;plogSt(fail?'기록 전송에 실패했습니다 · 다음 판에 다시 보냅니다':ok?'플레이 기록을 보냈습니다 · 테스트 감사합니다':'');
}
/* v0.10.7 성능 요약: 플레이 중 5초마다 평균 FPS를 표본으로 쌓는다(평균·최저·30fps 미만 비율·처리 시간·최대 적 수) */
function plogPerf(dt){const R=PLOG.cur;if(!R||!S)return;const p=R.perf||(R.perf={n:0,fs:0,min:999,low:0,u:0,r:0,maxE:0,acc:0});
 p.acc+=dt;if(p.acc<5)return;p.acc=0;const f=1000/Math.max(1,PERF.avg);p.n++;p.fs+=f;p.min=Math.min(p.min,f);if(f<30)p.low++;p.u+=PERF.u;p.r+=PERF.r;p.maxE=Math.max(p.maxE,S.enemies.length);}
/* v0.10.7 판이 끝날 때 이번 판에 새로 생긴 스크립트 오류(최대 20개)를 붙인다 */
function plogEndExtra(R){if(!R)return;try{R.ksn=ksnMed(S.ksnRun);R.ksnH=(S.ksnRun||[]).slice();}catch(e){}try{const a=R.err0||0;R.err=ERRLOG.slice(a,a+20);}catch(e){}
 try{R.dmg=dmgList().slice(0,12).map(x=>({k:x.k,n:dmgName(x.k),v:Math.round(x.v),p:Math.round(x.p*1000)/10}));}catch(e){}/* v0.10.41 스킬별 피해 상위 12 */
 PLOG.last=R;}
/* v0.10.7 결과 화면 의견(별점 1~5 + 한 줄). 같은 판 줄을 다시 보내 덮어쓴다 */
function plogFeedback(rate,text){const R=PLOG.last;if(!R)return false;R.fb={r:rate|0,t:String(text||'').slice(0,100)};
 R.sentK=Math.min(R.sentK||0,plogEnds(R)-1);plogSave();plogFlush();return true;}
function plogClear(){PLOG.runs=PLOG.cur?[PLOG.cur]:[];if(PLOG.cur)PLOG.cur.ev=PLOG.cur.ev.slice(-1);plogSave();}

/* v0.10.30 테스터 계정 → v0.10.31 가입 신청·승인: 게임에서 아이디·비밀번호·닉네임으로 가입 신청 → 운영자가 시트 testers 탭에서 '승인' →
   로그인하면 룬 제단 진행(영혼석·강화·도감·자동 합성/분해 설정)을 수신 웹앱 saves 탭에 저장하고 다른 기기에서 이어 한다.
   로그인하면 서버가 기기 토큰을 주고 이 기기는 토큰만 보관한다(비밀번호는 저장하지 않음). 운영자가 발급한 초대 코드로도 로그인할 수 있다.
   화면·소리 같은 기기 설정은 기기마다 따로 둔다. 로그인 전(게스트) 진행은 abyss_meta_guest에 보관했다가 로그아웃하면 되돌린다.
   같은 계정으로 두 기기에서 동시에 하면 마지막에 저장한 쪽이 남는다 */
const ACCT={key:'abyss_acct',a:null,t:0,busy:false,last:'',pane:'login'};
try{const a=store.get(ACCT.key,null);if(a&&(a.code||a.tok)&&a.tid)ACCT.a=a;}catch(e){}
const acctOnline=()=>typeof fetch==='function'&&!!PLOG_URL&&(plogOnline()||!!window.__ACCT_TEST);
const acctNorm=c=>String(c||'').toUpperCase().replace(/[^A-Z0-9]/g,'').replace(/^RUNE/,'').slice(0,16);
const acctCred=()=>ACCT.a?(ACCT.a.tok?{tok:ACCT.a.tok}:{code:ACCT.a.code}):{};
const ACCT_SET=['syn','salv','gearMode','autoV'];
/* 판 기록용 룬 제단 요약: 올린 룬만 '전투3·생명2' */
function runeStr(){try{return META.filter(m=>meta.up[m.id]>0).map(m=>m.name.replace(/의 룬$/,'')+meta.up[m.id]).join('·');}catch(e){return'';}}
function acctPack(){const s=meta.set||{},o={souls:Math.max(0,meta.souls|0),up:{},codex:Object.assign({},meta.codex||{}),set:{}};
 for(const m of META)o.up[m.id]=meta.up[m.id]|0;for(const k of ACCT_SET)if(s[k]!==undefined)o.set[k]=JSON.parse(JSON.stringify(s[k]));return o;}
const acctHasProg=()=>meta.souls>0||META.some(m=>meta.up[m.id]>0);
function acctApply(d){d=d||{};meta.souls=Math.max(0,Number(d.souls)|0);
 for(const m of META)meta.up[m.id]=Math.max(0,Math.min(m.max,Number(d.up&&d.up[m.id])|0));
 meta.codex=d.codex&&typeof d.codex==='object'?Object.assign({},d.codex):{};
 const st=d.set||{};for(const k of ACCT_SET)if(st[k]!==undefined)meta.set[k]=st[k];
 if(st.syn){meta.set.syn=Object.assign({on:true,rar:[],same:false,protect:true,grp:GRP_ALL()},st.syn);}
 if(st.salv){meta.set.salv=Object.assign({on:true,rar:[],protect:true,grp:GRP_ALL()},st.salv);}
 while(meta.set.syn.rar.length<7)meta.set.syn.rar.push(false);while(meta.set.salv.rar.length<8)meta.set.salv.rar.push(false);
 store.set('abyss_meta_v2',meta);}
async function acctCall(o){const r=await fetch(PLOG_URL,{method:'POST',body:JSON.stringify(Object.assign({game:'abyss-rune'},o))});return r.json();}
function acctKeep(){store.set(ACCT.key,ACCT.a);}
/* 진행이 바뀌면 4초 뒤 한 번에 저장(룬 여러 개를 연달아 사도 한 번만 보냄) */
function acctDirty(){if(!ACCT.a)return;ACCT.a.dirty=1;acctKeep();clearTimeout(ACCT.t);ACCT.t=setTimeout(acctPush,4000);}
async function acctPush(){
 if(!ACCT.a||!acctOnline())return;if(ACCT.busy){ACCT.t=setTimeout(acctPush,3000);return;}
 const pack=acctPack(),txt=JSON.stringify(pack);if(txt===ACCT.last&&!ACCT.a.dirty)return;
 ACCT.busy=true;acctUI('저장 중…');
 try{const j=await acctCall(Object.assign({act:'save',v:gameVer(),save:pack},acctCred()));
  if(!j||!j.ok)throw new Error(j&&j.err||'응답 오류');
  ACCT.last=txt;if(ACCT.a){ACCT.a.at=j.at||'';ACCT.a.dirty=0;acctKeep();}acctUI();}
 catch(e){logErr('acctPush',e);const m=e&&e.message;acctUI(m==='off'?'계정이 정지되어 저장하지 못했습니다':m==='tok'?'로그인이 풀렸습니다 · 다시 로그인해 주세요':'저장 실패 · 다음 변경 때 다시 저장합니다');}
 ACCT.busy=false;
}
/* 탭을 닫거나 다른 창으로 갈 때 남은 저장을 바로 보낸다 */
addEventListener('visibilitychange',()=>{if(document.visibilityState!=='hidden'||!ACCT.a||!ACCT.a.dirty||!acctOnline())return;
 try{clearTimeout(ACCT.t);navigator.sendBeacon(PLOG_URL,JSON.stringify(Object.assign({game:'abyss-rune',act:'save',v:gameVer(),save:acctPack()},acctCred())));}catch(e){}});
const ACCT_ERR={code:'코드를 다시 확인해 주세요',tok:'로그인이 풀렸습니다 · 다시 로그인해 주세요',off:'사용이 정지된 계정입니다 · 운영자에게 문의해 주세요',
 wait:'아직 승인 대기 중입니다 · 운영자가 승인하면 로그인할 수 있어요',badpw:'아이디 또는 비밀번호가 맞지 않습니다',lock:'비밀번호를 여러 번 틀렸습니다 · 10분 뒤 다시 시도해 주세요',
 busy:'잠시 뒤 다시 시도해 주세요',uid:'아이디는 영문 소문자·숫자·밑줄(_) 4~16자입니다',pw:'비밀번호는 6~64자입니다',nick:'닉네임은 1~12자입니다',
 uid_taken:'이미 쓰는 아이디입니다',nick_taken:'이미 쓰는 닉네임입니다',full:'지금은 가입 신청을 받을 수 없습니다 · 운영자에게 문의해 주세요',
 format:'서버가 아직 새 버전이 아닙니다(운영자 확인 필요)',size:'저장할 내용이 너무 큽니다'};
const acctMsg=t=>{const m=$('acctMsg');if(m)m.textContent=t||'';};
function acctPane(k){ACCT.pane=k;for(const p of['login','sign','code'])$('acctP_'+p).style.display=p===k?'':'none';$('acctImp').style.display='none';acctMsg('');
 const f={login:'acctUid',sign:'acctSUid',code:'acctCode'}[k];setTimeout(()=>{try{$(f).focus();}catch(_){}},30);}
function acctBusy(b){document.querySelectorAll('#acctOv .btn').forEach(x=>x.disabled=b);}
async function acctSignup(){
 const uid=$('acctSUid').value.trim().toLowerCase(),pw=$('acctSPw').value,pw2=$('acctSPw2').value,nick=$('acctSNick').value.trim();
 if(!/^[a-z0-9_]{4,16}$/.test(uid))return acctMsg(ACCT_ERR.uid);if(pw.length<6||pw.length>64)return acctMsg(ACCT_ERR.pw);
 if(pw!==pw2)return acctMsg('비밀번호 확인이 다릅니다');if(nick.length<1||nick.length>12)return acctMsg(ACCT_ERR.nick);
 if(!acctOnline())return acctMsg('배포된 게임 주소에서만 신청할 수 있습니다');
 acctMsg('신청 중…');acctBusy(true);
 try{const j=await acctCall({act:'signup',uid,pw,nick});
  if(!j||!j.ok)return acctMsg(ACCT_ERR[j&&j.err]||'신청하지 못했습니다');
  $('acctSPw').value=$('acctSPw2').value='';acctPane('login');$('acctUid').value=uid;
  acctMsg('가입 신청을 보냈습니다 · 운영자가 승인하면 이 아이디로 로그인할 수 있어요');}
 catch(e){logErr('acctSignup',e);acctMsg('연결하지 못했습니다 · 인터넷을 확인해 주세요');}
 finally{acctBusy(false);}
}
async function acctLogin(mode){
 let req;
 if(mode==='code'){const k=acctNorm($('acctCode').value);if(k.length<6)return acctMsg('코드 8자리를 입력해 주세요');req={act:'login',code:k};}
 else{const uid=$('acctUid').value.trim().toLowerCase(),pw=$('acctPw').value;if(!uid||!pw)return acctMsg('아이디와 비밀번호를 입력해 주세요');req={act:'login',uid,pw};}
 if(!acctOnline())return acctMsg('배포된 게임 주소에서만 로그인할 수 있습니다');
 acctMsg('확인 중…');acctBusy(true);
 try{const j=await acctCall(req);
  if(!j||!j.ok)return acctMsg(ACCT_ERR[j&&j.err]||'로그인하지 못했습니다');
  $('acctPw').value='';
  if(!store.get('abyss_meta_guest',null))store.set('abyss_meta_guest',acctPack());
  ACCT.a={tid:String(j.tid),name:String(j.name||j.tid),at:j.at||'',dirty:0};if(j.tok)ACCT.a.tok=String(j.tok);else ACCT.a.code=req.code;acctKeep();ACCT.last='';
  const hi=j.reset?`새 비밀번호로 설정했습니다 · `:'';
  if(j.save){acctApply(j.save);ACCT.last=JSON.stringify(acctPack());acctDone(`${hi}${ACCT.a.name}님, 저장된 진행을 불러왔습니다`);}
  else if(acctHasProg()){for(const p of['login','sign','code'])$('acctP_'+p).style.display='none';$('acctImp').style.display='';acctMsg('');
   $('acctImpTxt').textContent=`${hi}이 계정에는 아직 저장된 진행이 없습니다. 이 기기의 진행(영혼석 ${meta.souls} · 강화 ${META.reduce((a,m)=>a+(meta.up[m.id]|0),0)}단계)을 가져갈까요?`;}
  else{acctPush();acctDone(`${hi}${ACCT.a.name}님, 환영합니다 · 진행이 이 계정에 저장됩니다`);}
 }catch(e){logErr('acctLogin',e);acctMsg('연결하지 못했습니다 · 인터넷을 확인해 주세요');}
 finally{acctBusy(false);}
}
function acctDone(t){hide('acctOv');renderMenu();acctUI();toast(t);try{Screens.acctChanged();}catch(e){}}
function acctImport(keep){if(!ACCT.a)return;if(!keep)acctApply({});ACCT.a.dirty=1;acctPush();acctDone(keep?'이 기기의 진행을 계정으로 가져왔습니다':'새로 시작합니다 · 게스트 진행은 로그아웃하면 돌아옵니다');}
async function acctLogout(){if(!ACCT.a)return;clearTimeout(ACCT.t);if(ACCT.a.dirty)await acctPush();
 if(ACCT.a.tok&&acctOnline())acctCall({act:'logout',tok:ACCT.a.tok}).catch(()=>{});
 const g=store.get('abyss_meta_guest',null);acctApply(g||{});store.set('abyss_meta_guest',null);ACCT.a=null;store.set(ACCT.key,null);ACCT.last='';renderMenu();acctUI();toast('로그아웃했습니다 · 게스트 진행으로 돌아왔습니다');try{Screens.acctChanged();}catch(e){}}
/* 다른 기기에서 더 나중에 저장했으면 불러온다(이 기기에 안 보낸 변경이 있으면 이 기기 쪽을 보낸다) */
async function acctSync(){if(!ACCT.a||!acctOnline())return;if(ACCT.a.dirty){acctPush();return;}
 try{const j=await acctCall(Object.assign({act:'login'},acctCred()));
  if(!j||!j.ok){if(j&&ACCT_ERR[j.err])acctUI(j.err==='off'?'계정이 정지되었습니다':j.err==='wait'?'승인 대기 중':'다시 로그인해 주세요');return;}
  if(j.save&&j.at&&j.at!==ACCT.a.at&&typeof state!=='undefined'&&state==='menu'){acctApply(j.save);ACCT.a.at=j.at;acctKeep();ACCT.last=JSON.stringify(acctPack());renderMenu();}
  acctUI();}catch(e){logErr('acctSync',e);}}
function acctUI(note){const el=$('acctRow');if(!el)return;
 if(!ACCT.a&&!acctOnline()){el.innerHTML='';return;}
 const esc=t=>String(t).replace(/[&<>"']/g,c=>'&#'+c.charCodeAt(0)+';');
 el.innerHTML=ACCT.a?`<span class="sub">테스터 <b>${esc(ACCT.a.name)}</b> (${esc(ACCT.a.tid)}) · ${note||(ACCT.a.dirty?'저장 대기':'진행 저장됨')}</span><button class="btn ghost" id="acctOut" type="button">로그아웃</button>`
  :`<span class="sub">게스트로 플레이 중${note?' · '+note:''}</span><button class="btn ghost" id="acctBtn" type="button">테스터 로그인 · 가입 신청</button>`;}
document.addEventListener('click',e=>{const t=e.target;
 if(t.closest('#acctBtn')){acctPane('login');show('acctOv');}
 else if(t.closest('#acctOut'))acctLogout();
 else if(t.closest('#acctGo'))acctLogin('pw');
 else if(t.closest('#acctCodeGo'))acctLogin('code');
 else if(t.closest('#acctSignGo'))acctSignup();
 else if(t.closest('[data-acctp]'))acctPane(t.closest('[data-acctp]').dataset.acctp);
 else if(t.closest('.acctCancel'))hide('acctOv');
 else if(t.closest('#acctKeep'))acctImport(true);
 else if(t.closest('#acctNew'))acctImport(false);});
setTimeout(()=>{try{document.querySelectorAll('#acctOv input').forEach(c=>c.addEventListener('keydown',e=>{e.stopPropagation();
  if(e.key==='Enter'){ACCT.pane==='sign'?acctSignup():acctLogin(ACCT.pane==='code'?'code':'pw');}if(e.key==='Escape')hide('acctOv');}));
 acctUI();acctSync();}catch(e){logErr('acctInit',e);}},0);
