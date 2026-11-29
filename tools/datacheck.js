// 데이터 검사(지침서 v1.2 18-3): balance.json 형식, 코드가 읽는 상수가 모두 있는지, 스킬 데이터 참조가 맞는지 확인한다. 실패하면 배포하지 않는다.
const fs=require('fs'),path=require('path');const root=path.join(__dirname,'..');const file=process.argv[2]||path.join(root,'dist','index.html');
let fail=0,warn=0;const bad=m=>{fail++;console.log('FAIL '+m);},note=m=>{warn++;console.log('WARN '+m);};
// 1) balance.json: 모든 숫자가 유한하고 0 이상
const bal=JSON.parse(fs.readFileSync(path.join(root,'data','balance.json'),'utf8'));
(function walk(v,k){if(typeof v==='number'){if(!isFinite(v)||v<0)bad(`balance ${k} = ${v}`);}else if(Array.isArray(v))v.forEach((x,i)=>walk(x,k+'['+i+']'));else if(v&&typeof v==='object')for(const c in v)walk(v[c],k+'.'+c);})(bal,'');
// 2) 코드가 읽는 BALANCE.이름이 모두 파일에 있는지
const src=fs.readdirSync(path.join(root,'src')).filter(f=>/^\d\d_.*\.js$/.test(f)).map(f=>fs.readFileSync(path.join(root,'src',f),'utf8')).join('');
const used=[...new Set([...src.matchAll(/BALANCE\.([A-Z_]+)/g)].map(m=>m[1]))];for(const n of used)if(!(n in bal))bad(`code uses BALANCE.${n} but balance.json has no ${n}`);
for(const n in bal)if(n!=='_note'&&!used.includes(n))note(`balance.json ${n} is not used by code`);
// 3) 게임 데이터 참조(합친 파일을 가짜 화면에서 불러옴)
const html=fs.readFileSync(file,'utf8');const js=html.split('<script>')[1].split('</script>')[0];
const noop=()=>{};const ctxP=new Proxy({},{get:(t,k)=>k==='measureText'?()=>({width:50}):(k==='createLinearGradient'||k==='createRadialGradient'||k==='createPattern')?()=>({addColorStop:noop}):noop,set:()=>true});
const el=()=>({style:{},classList:{add:noop,remove:noop,toggle:noop,contains:()=>false},addEventListener:noop,innerHTML:'',textContent:'',children:[],appendChild:noop,querySelector:()=>null,querySelectorAll:()=>[],getContext:()=>ctxP,dataset:{},setAttribute:noop,getBoundingClientRect:()=>({left:0,top:0,width:100,height:100})});
const els={};global.document={getElementById:id=>els[id]||(els[id]=el()),createElement:()=>({remove:noop,getContext:()=>ctxP,style:{},width:0,height:0}),querySelectorAll:()=>[],querySelector:()=>null,addEventListener:noop,body:el()};
global.window=global;global.innerWidth=1280;global.innerHeight=720;global.devicePixelRatio=1;global.addEventListener=noop;global.setInterval=()=>0;global.navigator={userAgent:'node'};
global.localStorage={getItem:()=>null,setItem:noop};global.performance={now:()=>0};global.requestAnimationFrame=noop;global.Path2D=function(){};global.Image=function(){this.naturalWidth=8;this.naturalHeight=8;};global.setTimeout=()=>0;
const log0=console.error;console.error=noop;eval(js);console.error=log0;const G=window.__abyss;
const W=G.WEAPONS,ids=Object.keys(W),on=ids.filter(i=>W[i].tier!=='off');
for(const i of on){const w=W[i];if(!w.name)bad(`skill ${i} has no name`);
 for(const f of [].concat(w.from||[]))if(!W[f]||W[f].tier==='off')bad(`skill ${i} (${w.tier}) needs ${f} which is missing/off`);
 if(w.tier==='fusion'&&(!Array.isArray(w.from)||w.from.length!==2))bad(`fusion ${i} must have 2 sources`);}
for(const k in bal.SKILL_TUNE||{})if(!W[k])note(`SKILL_TUNE.${k} has no skill`);
const names={};for(const i of on){const n=W[i].name;(names[n]=names[n]||[]).push(i);}for(const n in names)if(names[n].length>1)note(`same skill name "${n}": ${names[n].join(', ')}`);
{const AG=bal.AF_GROUP||{},IT=new Set(Object.values(G.ITYPES||{}).map(t=>t.g));for(const g of IT){const L=AG[g];if(!L)bad(`AF_GROUP missing group ${g}`);else{if(new Set(L).size<5)bad(`AF_GROUP.${g} needs 5+ distinct affixes`);for(const a of L)if(!(G.AFFIX||{})[a]||G.AFFIX[a].only)bad(`AF_GROUP.${g}: ${a} is not a normal affix`);}}}
for(const wt in bal.START_POOL||{}){const L=bal.START_POOL[wt];if(!Array.isArray(L)||L.length<3)bad(`START_POOL.${wt} needs 3+ skills`);for(const i of L||[])if(!W[i]||W[i].tier!=='base'||W[i].wt!==wt)bad(`START_POOL.${wt}: ${i} must be a base ${wt} skill`);}
const pa=Object.keys(G.PASSIVES);for(const p of pa)if(typeof G.PASSIVES[p].ap!=='function')bad(`passive ${p} has no effect`);
const pt=bal.POT_T||[];for(let i=1;i<pt.length;i++)if(pt[i].act<=pt[i-1].act)bad('POT_T acts must increase');
const tiers={};on.forEach(i=>tiers[W[i].tier]=(tiers[W[i].tier]||0)+1);
console.log(`skills ${on.length} active ${JSON.stringify(tiers)} · passives ${pa.length} · balance tables ${Object.keys(bal).length-1} · warnings ${warn}`);
if(fail){console.log('DATA CHECK FAILED '+fail);process.exit(1);}console.log('DATA CHECK OK');
