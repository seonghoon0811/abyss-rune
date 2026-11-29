/* v0.10.1 플레이 기록(지침서 v1.2 17-3): 서버 없이 이 브라우저에 판별로 쌓고, 설정 탭·결과 화면의 '기록 내보내기'로 JSON 파일을 받는다.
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
  screen:Math.round(innerWidth)+'x'+Math.round(innerHeight),input:IS_MOBILE?'touch':'kbd',q:(meta.set&&meta.set.q),ev:[]};
 PLOG.runs.push(PLOG.cur);while(PLOG.runs.length>PLOG.maxRuns)PLOG.runs.shift();
 plog('run_start',{maxHp:P.stats.maxHp});plogSave();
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
function plogClear(){PLOG.runs=PLOG.cur?[PLOG.cur]:[];if(PLOG.cur)PLOG.cur.ev=PLOG.cur.ev.slice(-1);plogSave();}
