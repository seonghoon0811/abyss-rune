/* ================= 지면 렌더 (청크 캐시) ================= */
function chunkCanvas(c){
 if(c.cv)return c.cv;
 const cvs=document.createElement('canvas');cvs.width=cvs.height=CH;drawGround(cvs.getContext('2d'),c);c.cv=cvs;
 canList.push(c);if(canList.length>30){const o=canList.shift();o.cv=null;}
 return cvs;
}
/* 지형 바닥 질감 (막별 1회 생성, 512 타일링) */
const GTEX={};
function gNoise(sz,oct,seed){const out=new Float32Array(sz*sz);let amp=1,tot=0,s=seed;const rnd=()=>{s=(s*16807)%2147483647;return s/2147483647;};
 for(let o=0;o<oct;o++){const n=4<<o,gr=new Float32Array(n*n);for(let i=0;i<n*n;i++)gr[i]=rnd();
  for(let y=0;y<sz;y++){const fy=y/sz*n,y0=fy|0,ty=fy-y0,sy=ty*ty*(3-2*ty),r0=(y0%n)*n,r1=((y0+1)%n)*n;for(let x=0;x<sz;x++){const fx=x/sz*n,x0=fx|0,tx=fx-x0,sx=tx*tx*(3-2*tx),x1=(x0+1)%n,xa=x0%n;out[y*sz+x]+=((gr[r0+xa]*(1-sx)+gr[r0+x1]*sx)*(1-sy)+(gr[r1+xa]*(1-sx)+gr[r1+x1]*sx)*sy)*amp;}}
  tot+=amp;amp*=.55;}for(let i=0;i<out.length;i++)out[i]/=tot;return out;}
function groundTex(A){const key=A.th+A.g.join();if(GTEX[key])return GTEX[key];const sz=256,cv=document.createElement('canvas');cv.width=cv.height=sz;const g=cv.getContext('2d'),im=g.createImageData(sz,sz),n=gNoise(sz,6,A.g[0]*131+A.g[1]*7+3),m=gNoise(sz,3,A.g[2]*97+11);
 const b=A.g,b2=A.g2,b3=A.g3;
 for(let i=0;i<sz*sz;i++){let v=(n[i]-.5)*2.2,w=m[i];const mix=w>.55?Math.min(1,(w-.55)*4):0,mix3=w<.4?Math.min(1,(.4-w)*4):0;
  let r=b[0]*(1-mix-mix3)+b2[0]*mix+b3[0]*mix3,gg=b[1]*(1-mix-mix3)+b2[1]*mix+b3[1]*mix3,bb=b[2]*(1-mix-mix3)+b2[2]*mix+b3[2]*mix3;const k=1+v*.32;
  if(A.th==='desert'){const rip=Math.sin((i%sz)*.09+((i/sz)|0)*.03+n[i]*6)*.06;r*=1+rip;gg*=1+rip;bb*=1+rip;}
  im.data[i*4]=r*k;im.data[i*4+1]=gg*k;im.data[i*4+2]=bb*k;im.data[i*4+3]=255;}
 g.putImageData(im,0,0);return GTEX[key]=cv;}
function cobble(g,R,cx,cy,rad,n,col){for(let i=0;i<n;i++){const a=R()*TAU,d=Math.sqrt(R())*rad,x=cx+Math.cos(a)*d,y=cy+Math.sin(a)*d*.8,s=7+R()*9,sh=.85+R()*.3;
 g.beginPath();for(let k=0;k<7;k++){const b=k/7*TAU,rr=s*(.8+R()*.35);g.lineTo(x+Math.cos(b)*rr,y+Math.sin(b)*rr*.75);}g.closePath();
 g.fillStyle=`rgb(${col[0]*sh|0},${col[1]*sh|0},${col[2]*sh|0})`;g.fill();g.lineWidth=2;g.strokeStyle='rgba(0,0,0,.45)';g.stroke();
 g.strokeStyle='rgba(255,255,255,.08)';g.lineWidth=1.5;g.beginPath();g.arc(x-1,y-1,s*.65,Math.PI*1.05,Math.PI*1.6);g.stroke();}}
function cracks(g,R,x,y,n,len,col,w){g.strokeStyle=col;g.lineWidth=w;for(let i=0;i<n;i++){g.beginPath();let px=x,py=y,a=R()*TAU;g.moveTo(px,py);for(let s=0;s<6;s++){a+=(R()-.5)*1.2;const l=len*(.4+R()*.6);px+=Math.cos(a)*l;py+=Math.sin(a)*l;g.lineTo(px,py);if(R()<.3){g.moveTo(px,py);}}g.stroke();}}
function drawGround(g,c){
 const A=actInfo(),R=rng32(c.seed),X0=c.cx*CH,Y0=c.cy*CH,th=A.th,at=m=>[m+R()*(CH-2*m),m+R()*(CH-2*m)];
 g.fillStyle=rgba(A.g);g.fillRect(0,0,CH,CH);
 {const T=groundTex(A),ox=((X0%256)+256)%256,oy=((Y0%256)+256)%256;g.save();g.translate(-ox,-oy);g.fillStyle=g.createPattern(T,'repeat');g.fillRect(0,0,CH+256,CH+256);g.restore();}
 {const dk=A.g3;
  if(th==='grave'){if(R()<.5){const [x,y]=at(110);cobble(g,R,x,y,90+R()*40,70,[A.wallTop?70:70,70,64]);}
   for(let i=0;i<5;i++){const [x,y]=at(30),r=14+R()*26;g.fillStyle='rgba(8,10,6,.5)';g.beginPath();g.ellipse(x,y,r,r*.6,R()*3,0,TAU);g.fill();g.strokeStyle='rgba(120,140,110,.12)';g.lineWidth=1.5;g.stroke();}
   g.strokeStyle='rgba(70,92,46,.6)';g.lineWidth=1.3;for(let i=0;i<60;i++){const [x,y]=at(6);for(let k=0;k<4;k++){g.beginPath();g.moveTo(x+k*1.5,y);g.quadraticCurveTo(x+k*1.5+(R()-.5)*6,y-5,x+k*2+(R()-.5)*8,y-8-R()*6);g.stroke();}}
   g.fillStyle='rgba(90,60,30,.55)';for(let i=0;i<40;i++){const [x,y]=at(4);g.save();g.translate(x,y);g.rotate(R()*TAU);g.beginPath();g.ellipse(0,0,4,2,0,0,TAU);g.fill();g.restore();}}
  else if(th==='desert'){for(let i=0;i<2;i++){const [x,y]=at(80);cracks(g,R,x,y,9,18,'rgba(30,20,10,.45)',1.4);}
   if(R()<.4){const [x,y]=at(100);cobble(g,R,x,y,80,45,[118,96,70]);}
   g.fillStyle='rgba(40,28,16,.35)';for(let i=0;i<70;i++){const [x,y]=at(3);g.beginPath();g.arc(x,y,1+R()*3,0,TAU);g.fill();}}
  else if(th==='ice'){for(let i=0;i<3;i++){const [x,y]=at(60),r=40+R()*50;const gr=g.createRadialGradient(x,y,0,x,y,r);gr.addColorStop(0,'rgba(150,190,220,.28)');gr.addColorStop(1,'rgba(150,190,220,0)');g.fillStyle=gr;g.beginPath();g.ellipse(x,y,r,r*.7,R(),0,TAU);g.fill();cracks(g,R,x,y,4,14,'rgba(210,235,255,.35)',1);}
   g.strokeStyle='rgba(120,130,140,.5)';g.lineWidth=1.2;for(let i=0;i<30;i++){const [x,y]=at(6);g.beginPath();g.moveTo(x,y);g.lineTo(x+(R()-.5)*6,y-7);g.stroke();}}
  else{const s=64;g.strokeStyle='rgba(0,0,0,.4)';g.lineWidth=2;for(let x=-(X0%s);x<CH;x+=s){g.beginPath();g.moveTo(x+(R()-.5)*4,0);g.lineTo(x+(R()-.5)*4,CH);g.stroke();}for(let y=-(Y0%s);y<CH;y+=s){g.beginPath();g.moveTo(0,y);g.lineTo(CH,y+(R()-.5)*4);g.stroke();}
   for(let i=0;i<14;i++){const tx=Math.floor(R()*8)*s,ty=Math.floor(R()*8)*s;g.fillStyle=`rgba(0,0,0,${.15+R()*.25})`;g.fillRect(tx+2,ty+2,s-4,s-4);}
   for(let i=0;i<3;i++){const [x,y]=at(50);cracks(g,R,x,y,4,16,'rgba(255,90,30,.45)',1.6);}}
 }
 for(let i=0;i<900;i++){const [x,y]=at(1),v=R();g.fillStyle=v<.5?`rgba(0,0,0,${.12+R()*.18})`:`rgba(255,240,220,${.03+R()*.04})`;g.fillRect(x,y,1+R()*2.5,1+R()*2);}
 for(let i=0;i<12;i++){const rad=40+R()*90,[x,y]=at(rad),col=R()<.55?A.g2:A.g3,gr=g.createRadialGradient(x,y,0,x,y,rad);gr.addColorStop(0,rgba(col,.75));gr.addColorStop(1,rgba(col,0));g.fillStyle=gr;g.fillRect(x-rad,y-rad,rad*2,rad*2);}
 const dc=A.deco;
 if(th==='grave'){
  g.strokeStyle=rgba([60,74,44],.7);g.lineWidth=1.5;for(let i=0;i<90;i++){const [x,y]=at(4);g.beginPath();for(let k=-1;k<=1;k++){g.moveTo(x+k*2,y);g.lineTo(x+k*3+R()*2,y-4-R()*5);}g.stroke();}
  for(let i=0;i<10;i++){const [x,y]=at(30);g.fillStyle=rgba([20,24,16],.5);g.beginPath();g.ellipse(x,y,12+R()*18,6+R()*8,R()*3,0,TAU);g.fill();}
  g.fillStyle=rgba([150,144,120],.35);for(let i=0;i<6;i++){const [x,y]=at(8);g.fillRect(x-5,y-1,10,2);g.beginPath();g.arc(x-5,y,2,0,TAU);g.arc(x+5,y,2,0,TAU);g.fill();}
  for(let i=0;i<5;i++){const [x,y]=at(10);g.fillStyle=rgba([150,40,40],.5);g.beginPath();g.arc(x,y,1.8,0,TAU);g.fill();}
 }else if(th==='desert'){
  g.strokeStyle=rgba([110,88,58],.45);g.lineWidth=2;for(let i=0;i<16;i++){const [x,y]=at(50);g.beginPath();g.moveTo(x-40,y);g.quadraticCurveTo(x,y-8-R()*6,x+40,y);g.stroke();}
  g.strokeStyle=rgba([28,20,12],.5);g.lineWidth=1.2;for(let i=0;i<3;i++){const [x,y]=at(50);for(let k=0;k<7;k++){g.beginPath();g.moveTo(x,y);let px=x,py=y;for(let s=0;s<4;s++){px+=rand(-14,14);py+=rand(-14,14);g.lineTo(px,py);}g.stroke();}}
  g.fillStyle=rgba(dc,.6);for(let i=0;i<26;i++){const [x,y]=at(4);g.beginPath();g.arc(x,y,1+R()*2.5,0,TAU);g.fill();}
  g.fillStyle=rgba([220,210,180],.35);for(let i=0;i<3;i++){const [x,y]=at(10);g.beginPath();g.arc(x,y,5,0,TAU);g.fill();g.fillRect(x-1,y+4,2,6);}
 }else if(th==='ice'){
  if(R()<.55){const [x,y]=at(120),w=160+R()*80,h=140+R()*80;for(let tx=0;tx<w;tx+=40)for(let ty=0;ty<h;ty+=40){g.fillStyle=rgba(R()<.5?[44,58,72]:[38,50,62],.85);g.fillRect(x-w/2+tx+1,y-h/2+ty+1,38,38);}}
  for(let i=0;i<8;i++){const rad=30+R()*50,[x,y]=at(rad),gr=g.createRadialGradient(x,y,0,x,y,rad);gr.addColorStop(0,'rgba(230,240,250,.14)');gr.addColorStop(1,'rgba(230,240,250,0)');g.fillStyle=gr;g.fillRect(x-rad,y-rad,rad*2,rad*2);}
  g.strokeStyle='rgba(170,210,240,.3)';g.lineWidth=1;for(let i=0;i<6;i++){const [x,y]=at(40);g.beginPath();g.moveTo(x,y);let px=x,py=y;for(let s=0;s<5;s++){px+=rand(-18,18);py+=rand(-18,18);g.lineTo(px,py);}g.stroke();}
  g.fillStyle='rgba(240,248,255,.5)';for(let i=0;i<40;i++){const [x,y]=at(2);g.fillRect(x,y,2,2);}
 }else{
  g.strokeStyle='rgba(255,70,30,.55)';g.lineWidth=2;for(let i=0;i<5;i++){const [x,y]=at(40);g.beginPath();g.moveTo(x,y);let px=x,py=y;for(let s=0;s<6;s++){px+=rand(-20,20);py+=rand(-20,20);g.lineTo(px,py);}g.stroke();}
  if(R()<.35){const [x,y]=at(60),rad=34+R()*20;g.strokeStyle='rgba(180,90,220,.35)';g.lineWidth=2;g.beginPath();g.arc(x,y,rad,0,TAU);g.stroke();g.beginPath();for(let k=0;k<5;k++){const a=-Math.PI/2+k*TAU*2/5;g.lineTo(x+Math.cos(a)*rad,y+Math.sin(a)*rad);}g.closePath();g.stroke();}
  g.fillStyle='rgba(120,110,120,.4)';for(let i=0;i<40;i++){const [x,y]=at(2);g.fillRect(x,y,2,2);}
 }
 for(const h of c.haz){const x=h.x-X0,y=h.y-Y0,r=h.r;
  if(th==='grave'){g.fillStyle='rgba(40,60,24,.9)';g.beginPath();g.ellipse(x,y,r,r*.8,0,0,TAU);g.fill();g.strokeStyle='rgba(90,120,50,.6)';g.lineWidth=3;g.stroke();g.fillStyle='rgba(120,160,70,.5)';for(let i=0;i<6;i++){g.beginPath();g.arc(x+rand(-r*.6,r*.6),y+rand(-r*.4,r*.4),2+R()*3,0,TAU);g.fill();}}
  else if(th==='desert'){for(let k=5;k>0;k--){g.fillStyle=rgba(k%2?[90,70,42]:[74,56,34],.85);g.beginPath();g.ellipse(x,y,r*k/5,r*.8*k/5,k*.4,0,TAU);g.fill();}}
  else if(th==='ice'){g.fillStyle='rgba(120,180,220,.55)';g.beginPath();g.ellipse(x,y,r,r*.85,0,0,TAU);g.fill();g.strokeStyle='rgba(220,240,255,.6)';g.lineWidth=1.2;for(let i=0;i<6;i++){g.beginPath();g.moveTo(x,y);g.lineTo(x+Math.cos(i)*r*.9,y+Math.sin(i)*r*.75);g.stroke();}}
  else{const gr=g.createRadialGradient(x,y,0,x,y,r);gr.addColorStop(0,'#ffcf60');gr.addColorStop(.5,'#ff6a1a');gr.addColorStop(1,'#5a1408');g.fillStyle=gr;g.beginPath();g.ellipse(x,y,r,r*.85,0,0,TAU);g.fill();g.fillStyle='rgba(40,14,10,.7)';for(let i=0;i<5;i++){g.beginPath();g.ellipse(x+rand(-r*.5,r*.5),y+rand(-r*.4,r*.4),6+R()*8,4+R()*5,R()*3,0,TAU);g.fill();}}
 }
}

/* ================= 스프라이트 (다크 판타지 치비 일러스트 · 프레임 캐시) ================= */
const OL='#120a0a';let OLW=1.5;
const SP=(g,fill)=>{g.fillStyle=fill;g.fill();g.lineWidth=OLW;g.strokeStyle=OL;g.lineJoin='round';g.stroke();};
const sE=(g,x,y,rx,ry,fill,rot=0)=>{g.beginPath();g.ellipse(x,y,Math.max(.1,rx),Math.max(.1,ry),rot,0,TAU);SP(g,fill);};
const sPl=(g,pts,fill)=>{g.beginPath();pts.forEach(([x,y],i)=>i?g.lineTo(x,y):g.moveTo(x,y));g.closePath();SP(g,fill);};
const sL=(g,x0,y0,x1,y1,w,col)=>{g.lineCap='round';g.beginPath();g.moveTo(x0,y0);g.lineTo(x1,y1);g.strokeStyle=OL;g.lineWidth=w+OLW*2;g.stroke();g.strokeStyle=col;g.lineWidth=w;g.stroke();};
const sLG=(g,x0,y0,x1,y1,a,b)=>{const q=g.createLinearGradient(x0,y0,x1,y1);q.addColorStop(0,a);q.addColorStop(1,b);return q;};
const sRG=(g,x,y,r,a,b)=>{const q=g.createRadialGradient(x,y,0,x,y,r);q.addColorStop(0,a);q.addColorStop(1,b);return q;};
const sGE=(g,x,y,r,col)=>{g.save();g.shadowColor=col;g.shadowBlur=r*5;g.beginPath();g.arc(x,y,r,0,TAU);g.fillStyle=col;g.fill();g.fill();g.restore();};
const sRR=(g,x,y,w,h,r,fill)=>{g.beginPath();if(g.roundRect)g.roundRect(x,y,w,h,r);else g.rect(x,y,w,h);SP(g,fill);};
const wk=f=>[0,1,0,-1][f];
function skelBody(g,u,f,b){const s=wk(f),bone='#e4dcc4';
 sL(g,-u*.18,u*.35+b,-u*.18+s*u*.28,u*.95,u*.13,bone);sL(g,u*.18,u*.35+b,u*.18-s*u*.28,u*.95,u*.13,bone);
 sE(g,0,u*.36+b,u*.3,u*.13,bone);sL(g,0,u*.3+b,0,-u*.5+b,u*.11,bone);
 for(let k=0;k<4;k++)sE(g,0,-u*.42+k*u*.17+b,u*.4-k*u*.05,u*.07,bone);}
function skull(g,u,x,y,eye){sE(g,x,y,u*.46,u*.44,sLG(g,x,y-u*.5,x,y+u*.4,'#f6eedb','#a8a088'));sE(g,x+u*.1,y,u*.11,u*.13,'#1a1210');sE(g,x+u*.34,y-u*.02,u*.09,u*.12,'#1a1210');
 if(eye){sGE(g,x+u*.1,y,u*.05,eye);sGE(g,x+u*.34,y-u*.02,u*.04,eye);}g.fillStyle='#1a1210';g.fillRect(x+u*.02,y+u*.24,u*.38,u*.07);g.fillStyle='#d8d0b8';for(let k=0;k<4;k++)g.fillRect(x+u*.04+k*u*.09,y+u*.19,u*.05,u*.12);}
const PAINT={
 warrior:{sz:4.6,oy:.64,p:(g,u,f,pal)=>{const gold=pal==='gold',s=wk(f),b=-Math.abs(s)*u*.07;
  sPl(g,[[-u*.55,-u*.45+b],[u*.35,-u*.45+b],[u*.3+s*u*.06,u*.8],[-u*.95+s*u*.1,u*.85]],sLG(g,0,-u*.5,0,u*.9,gold?'#f0d070':'#9a2216',gold?'#8a6a20':'#3a0806'));
  sL(g,-u*.22,u*.3+b,-u*.22+s*u*.3,u*.92,u*.28,'#4a3424');sL(g,u*.22,u*.3+b,u*.22-s*u*.3,u*.92,u*.28,'#4a3424');
  sE(g,-u*.22+s*u*.3,u*.98,u*.22,u*.13,'#2a1a10');sE(g,u*.22-s*u*.3,u*.98,u*.22,u*.13,'#2a1a10');
  sE(g,0,u*.05+b,u*.6,u*.55,sLG(g,-u*.5,-u*.4,u*.5,u*.6,gold?'#f0d080':'#8a6440',gold?'#9a7a30':'#3e2a1a'));
  g.fillStyle='#24180c';g.fillRect(-u*.58,u*.18+b,u*1.16,u*.16);g.fillStyle='#e0b040';g.fillRect(-u*.09,u*.17+b,u*.18,u*.18);
  sE(g,-u*.52,-u*.32+b,u*.32,u*.24,gold?'#fff0c0':'#c8b088');sE(g,u*.52,-u*.32+b,u*.32,u*.24,gold?'#fff0c0':'#c8b088');
  sL(g,u*.45,u*.45+b,u*.95,-u*1.25+b,u*.14,'#6a4424');
  sPl(g,[[u*.82,-u*.85+b],[u*1.45,-u*1.3+b],[u*1.55,-u*.6+b],[u*1.0,-u*.55+b]],sLG(g,u*.9,-u*1.2,u*1.4,-u*.6,'#f4f6fa','#6a6e78'));
  sE(g,u*.55,u*.35+b,u*.15,u*.15,'#e0b090');
  sE(g,0,-u*.98+b,u*.6,u*.56,'#e8b896');
  sPl(g,[[-u*.5,-u*.88+b],[u*.5,-u*.88+b],[u*.32,-u*.38+b],[u*.08,-u*.12+b],[-u*.08,-u*.12+b],[-u*.32,-u*.38+b]],gold?'#fff4d0':'#c8521c');
  g.fillStyle='#1a0c08';g.fillRect(u*.08,-u*1.02+b,u*.1,u*.1);g.fillRect(u*.3,-u*1.02+b,u*.1,u*.1);
  g.beginPath();g.ellipse(0,-u*1.12+b,u*.66,u*.56,0,Math.PI,0);g.closePath();SP(g,sLG(g,0,-u*1.7,0,-u*1.1,gold?'#fff0b0':'#c8ccd4',gold?'#b08a30':'#5a5e66'));
  g.fillStyle=gold?'#c09030':'#6a6e76';g.fillRect(-u*.66,-u*1.2+b,u*1.32,u*.1);g.fillRect(u*.2,-u*1.2+b,u*.1,u*.35);
  for(const k of[-1,1])sPl(g,[[k*u*.5,-u*1.3+b],[k*u*1.05,-u*1.55+b],[k*u*1.15,-u*2.0+b],[k*u*.92,-u*1.55+b],[k*u*.6,-u*1.5+b]],'#efe6d0');}},
 ranger:{sz:4.6,oy:.64,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.07;
  sRR(g,-u*.8,-u*.9+b,u*.3,u*.95,u*.08,'#5a3a1c');g.strokeStyle='#e8e0c8';g.lineWidth=u*.06;for(let k=0;k<3;k++){g.beginPath();g.moveTo(-u*.75+k*u*.1,-u*.9+b);g.lineTo(-u*.78+k*u*.1,-u*1.15+b);g.stroke();}
  sPl(g,[[-u*.6,-u*.6+b],[u*.5,-u*.6+b],[u*.6+s*u*.05,u*.75],[-u*.75+s*u*.08,u*.8]],sLG(g,0,-u*.6,0,u*.8,'#3e7a36','#14301a'));
  sL(g,-u*.2,u*.3+b,-u*.2+s*u*.3,u*.92,u*.24,'#3a2a1c');sL(g,u*.2,u*.3+b,u*.2-s*u*.3,u*.92,u*.24,'#3a2a1c');
  sE(g,-u*.2+s*u*.3,u*.98,u*.2,u*.12,'#2a1a10');sE(g,u*.2-s*u*.3,u*.98,u*.2,u*.12,'#2a1a10');
  sE(g,0,0+b,u*.5,u*.5,sLG(g,0,-u*.5,0,u*.5,'#8a6440','#4a3020'));g.strokeStyle='#2a1a0c';g.lineWidth=u*.1;g.beginPath();g.moveTo(-u*.4,-u*.35+b);g.lineTo(u*.35,u*.35+b);g.stroke();
  g.beginPath();g.arc(u*.5,-u*.1+b,u*1.0,-1.25,1.25);g.lineCap='round';g.strokeStyle=OL;g.lineWidth=u*.2;g.stroke();g.strokeStyle='#9a6a32';g.lineWidth=u*.12;g.stroke();
  g.strokeStyle='#e0d8c0';g.lineWidth=u*.04;g.beginPath();g.moveTo(u*.5+Math.cos(-1.25)*u,-u*.1+b+Math.sin(-1.25)*u);g.lineTo(u*.5+Math.cos(1.25)*u,-u*.1+b+Math.sin(1.25)*u);g.stroke();
  sE(g,u*.75,-u*.1+b,u*.14,u*.14,'#d8a880');
  sPl(g,[[-u*.3,-u*1.4+b],[-u*.95,-u*1.7+b],[-u*.55,-u*1.1+b]],'#2e5a28');
  sE(g,0,-u*1.0+b,u*.66,u*.62,sLG(g,0,-u*1.6,0,-u*.4,'#4e9244','#1c381a'));
  sE(g,u*.14,-u*.92+b,u*.42,u*.36,'#22140e');
  sPl(g,[[-u*.2,-u*.78+b],[u*.56,-u*.78+b],[u*.5,-u*.58+b],[-u*.15,-u*.58+b]],'#7a2418');
  sGE(g,u*.1,-u*.98+b,u*.07,'#d0ffa0');sGE(g,u*.34,-u*.98+b,u*.07,'#d0ffa0');}},
 mage:{sz:4.8,oy:.68,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.06;
  sL(g,u*.62,u*.95,u*.86,-u*1.65+b,u*.12,'#5a3a22');
  sE(g,-u*.25+s*u*.15,u*.98,u*.2,u*.12,'#1a1220');sE(g,u*.25-s*u*.15,u*.98,u*.2,u*.12,'#1a1220');
  sPl(g,[[-u*.45,-u*.5+b],[u*.45,-u*.5+b],[u*.75,u*.95],[-u*.75,u*.95]],sLG(g,0,-u*.5,0,u,'#3e62c0','#141e48'));
  g.strokeStyle='#e0c060';g.lineWidth=u*.08;g.beginPath();g.moveTo(-u*.72,u*.86);g.lineTo(u*.72,u*.86);g.moveTo(0,-u*.45+b);g.lineTo(0,u*.9);g.stroke();
  sGE(g,0,-u*.05+b,u*.08,'#7ae0ff');
  sL(g,u*.2,-u*.3+b,u*.72,-u*.12+b,u*.24,'#2a4290');sE(g,u*.8,-u*.12+b,u*.14,u*.14,'#e8c0a0');
  sGE(g,u*.88,-u*1.8+b,u*.24,'#7ae0ff');sE(g,u*.88,-u*1.8+b,u*.16,u*.16,'#d8f8ff');
  sE(g,u*.05,-u*.95+b,u*.48,u*.45,'#ecc4a4');
  sPl(g,[[-u*.35,-u*.85+b],[u*.48,-u*.85+b],[u*.32,-u*.15+b],[u*.06,u*.08+b],[-u*.16,-u*.2+b]],'#eceef6');
  g.fillStyle='#1a1018';g.fillRect(u*.06,-u*1.0+b,u*.09,u*.09);g.fillRect(u*.28,-u*1.0+b,u*.09,u*.09);
  sE(g,0,-u*1.26+b,u*.88,u*.2,'#24346e');
  sPl(g,[[-u*.55,-u*1.3+b],[u*.55,-u*1.3+b],[u*.1,-u*1.95+b],[-u*.45,-u*2.5+b],[-u*.2,-u*1.9+b]],sLG(g,0,-u*2.4,0,-u*1.3,'#4a6ad0','#1a2458'));
  g.fillStyle='#e0c060';g.fillRect(-u*.52,-u*1.42+b,u*1.04,u*.1);sGE(g,0,-u*1.65+b,u*.07,'#ffe080');}},
 zombie:{sz:4.4,oy:.6,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.06;
  sL(g,-u*.2,u*.35+b,-u*.2+s*u*.25,u*.95,u*.24,'#3a3a2c');sL(g,u*.2,u*.35+b,u*.2-s*u*.25,u*.95,u*.24,'#3a3a2c');
  sL(g,-u*.05,-u*.25+b,u*.9,-u*.05+b+s*u*.08,u*.2,'#4e6a38');
  sE(g,0,0+b,u*.62,u*.62,sLG(g,0,-u*.6,0,u*.6,'#7e9e5e','#34481f'),-.2);
  sPl(g,[[-u*.6,0+b],[u*.55,-u*.1+b],[u*.5,u*.45],[u*.1,u*.35],[-u*.15,u*.58],[-u*.55,u*.4]],'#4a3a28');
  g.strokeStyle='rgba(225,215,185,.75)';g.lineWidth=u*.06;for(let k=0;k<3;k++){g.beginPath();g.arc(u*.1,-u*.15+k*u*.14+b,u*.28,-.6,.6);g.stroke();}
  sL(g,u*.2,-u*.15+b,u*1.15,u*.05+b-s*u*.08,u*.22,'#6b8f4e');
  sE(g,u*.3,-u*.78+b,u*.48,u*.44,sLG(g,0,-u*1.2,0,-u*.4,'#90b06a','#4a6a34'));
  sPl(g,[[u*.2,-u*.5+b],[u*.7,-u*.55+b],[u*.6,-u*.3+b],[u*.25,-u*.35+b]],'#2a3a1c');
  g.strokeStyle='#1a2010';g.lineWidth=u*.05;g.beginPath();g.moveTo(u*.0,-u*1.15+b);g.lineTo(-u*.2,-u*.9+b);g.moveTo(u*.2,-u*1.2+b);g.lineTo(u*.1,-u*.95+b);g.stroke();
  sGE(g,u*.48,-u*.84+b,u*.08,'#ff4020');sGE(g,u*.2,-u*.86+b,u*.07,'#ff4020');}},
 skel:{sz:4.6,oy:.62,p:(g,u,f)=>{const b=-Math.abs(wk(f))*u*.06;
  skelBody(g,u,f,b);
  sE(g,-u*.6,0+b,u*.42,u*.5,sLG(g,-u*.9,-u*.4,-u*.3,u*.5,'#8a6038','#3a2412'));g.strokeStyle='#9a9aa0';g.lineWidth=u*.08;g.beginPath();g.ellipse(-u*.6,b,u*.38,u*.46,0,0,TAU);g.stroke();sE(g,-u*.6,b,u*.1,u*.1,'#b0b0b8');
  sL(g,u*.2,-u*.4+b,u*.6,u*.05+b,u*.11,'#e4dcc4');
  sPl(g,[[u*.55,u*.02+b],[u*.68,0+b],[u*1.3,-u*1.0+b],[u*1.18,-u*1.1+b]],sLG(g,u*.6,0,u*1.3,-u,'#b8b0a0','#6a5a48'));g.fillStyle='#5a4030';g.fillRect(u*.45,-u*.05+b,u*.3,u*.1);
  skull(g,u,u*.0,-u*.92+b,'#ff5030');}},
 archer:{sz:4.6,oy:.62,p:(g,u,f)=>{const b=-Math.abs(wk(f))*u*.06;
  sRR(g,-u*.75,-u*.7+b,u*.28,u*.85,u*.06,'#4a3018');
  skelBody(g,u,f,b);
  sPl(g,[[-u*.55,-u*.55+b],[u*.4,-u*.6+b],[u*.2,u*.2+b],[-u*.65,u*.35+b]],'rgba(80,60,40,.9)');
  g.beginPath();g.arc(u*.45,-u*.15+b,u*.95,-1.3,1.3);g.lineCap='round';g.strokeStyle=OL;g.lineWidth=u*.18;g.stroke();g.strokeStyle='#7a5228';g.lineWidth=u*.1;g.stroke();
  g.strokeStyle='#d8d0b8';g.lineWidth=u*.04;g.beginPath();g.moveTo(u*.45+Math.cos(-1.3)*u*.95,-u*.15+b+Math.sin(-1.3)*u*.95);g.lineTo(u*.1,-u*.15+b);g.lineTo(u*.45+Math.cos(1.3)*u*.95,-u*.15+b+Math.sin(1.3)*u*.95);g.stroke();
  sE(g,-u*.06,-u*.98+b,u*.6,u*.58,'#4a3a2a');sPl(g,[[-u*.5,-u*1.2+b],[-u*.95,-u*1.45+b],[-u*.6,-u*.85+b]],'#4a3a2a');
  skull(g,u*.92,u*.04,-u*.9+b,'#ffd070');}},
 bat:{sz:5.4,oy:.5,p:(g,u,f)=>{const fl=[-.6,0,.6,0][f];
  for(const k of[-1,1]){sPl(g,[[k*u*.3,-u*.1],[k*u*1.3,-u*(.9+fl)],[k*u*2.2,-u*(.3+fl*.8)],[k*u*1.95,u*.25],[k*u*1.45,u*.05],[k*u*1.1,u*.45],[k*u*.6,u*.2]],sLG(g,0,-u,0,u*.5,'#6a3a8e','#200c2c'));
   g.strokeStyle='rgba(20,8,30,.8)';g.lineWidth=u*.06;g.beginPath();g.moveTo(k*u*.4,0);g.lineTo(k*u*1.95,u*.2);g.moveTo(k*u*.4,0);g.lineTo(k*u*1.45,u*.05);g.moveTo(k*u*.4,0);g.lineTo(k*u*2.1,-u*(.3+fl*.8));g.stroke();}
  sPl(g,[[-u*.4,-u*.4],[-u*.35,-u*1.0],[-u*.1,-u*.5]],'#4a2a5e');sPl(g,[[u*.4,-u*.4],[u*.35,-u*1.0],[u*.1,-u*.5]],'#4a2a5e');
  sE(g,0,0,u*.55,u*.65,sLG(g,0,-u*.6,0,u*.6,'#7a4a9a','#2a1238'));
  sGE(g,-u*.2,-u*.18,u*.1,'#ff3030');sGE(g,u*.2,-u*.18,u*.1,'#ff3030');
  g.fillStyle='#fff';for(const k of[-1,1]){g.beginPath();g.moveTo(k*u*.14,u*.15);g.lineTo(k*u*.08,u*.38);g.lineTo(k*u*.02,u*.15);g.fill();}}},
 wolf:{sz:5,oy:.55,p:(g,u,f,pal)=>{const sp=pal==='spirit',c1=sp?'#c8eeff':'#8e8884',c2=sp?'#4a7aa8':'#3a3634',s=wk(f);
  sPl(g,[[-u*1.0,-u*.2],[-u*1.9,-u*.65+s*u*.12],[-u*1.7,-u*.2],[-u*1.05,u*.12]],c2);
  sL(g,-u*.6,u*.15,-u*.6-s*u*.35,u*.85,u*.24,c2);sL(g,u*.55,u*.15,u*.55+s*u*.35,u*.85,u*.24,c2);
  sE(g,0,-u*.05,u*1.15,u*.55,sLG(g,0,-u*.6,0,u*.5,c1,c2));
  sL(g,-u*.4,u*.15,-u*.4+s*u*.35,u*.85,u*.24,c1);sL(g,u*.7,u*.15,u*.7-s*u*.35,u*.85,u*.24,c1);
  sPl(g,[[-u*.85,-u*.42],[-u*.65,-u*.78],[-u*.45,-u*.5],[-u*.22,-u*.82],[0,-u*.52],[u*.22,-u*.78],[u*.42,-u*.46]],c2);
  sPl(g,[[u*.85,-u*.75],[u*.95,-u*1.3],[u*1.2,-u*.82]],c2);
  sE(g,u*1.05,-u*.45,u*.48,u*.42,c1);
  sPl(g,[[u*1.3,-u*.58],[u*1.9,-u*.38],[u*1.85,-u*.14],[u*1.3,-u*.2]],c1);sE(g,u*1.88,-u*.36,u*.08,u*.07,'#120808');
  g.fillStyle='#fff';g.beginPath();g.moveTo(u*1.5,-u*.2);g.lineTo(u*1.56,-u*.05);g.lineTo(u*1.62,-u*.2);g.fill();
  sGE(g,u*1.18,-u*.56,u*.08,sp?'#ffffff':'#ffd24a');}},
 shaman:{sz:4.8,oy:.62,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.05;
  sL(g,-u*.45,u*.9,-u*.72,-u*1.45+b,u*.1,'#4a3020');sGE(g,-u*.74,-u*1.66+b,u*.24,'#c050ff');sE(g,-u*.74,-u*1.66+b,u*.12,u*.16,'#f0c0ff');
  sE(g,-u*.25+s*u*.15,u*.98,u*.18,u*.1,'#1a0a14');sE(g,u*.25-s*u*.15,u*.98,u*.18,u*.1,'#1a0a14');
  sPl(g,[[-u*.5,-u*.5+b],[u*.5,-u*.5+b],[u*.8,u*.95],[-u*.8,u*.95]],sLG(g,0,-u*.5,0,u,'#9a2a72','#280818'));
  for(let k=0;k<4;k++)sE(g,-u*.3+k*u*.2,u*.1+b,u*.07,u*.07,'#e0d4b0');
  sL(g,-u*.1,-u*.3+b,-u*.6,-u*.1+b,u*.2,'#7a1a5a');
  sE(g,0,-u*.95+b,u*.62,u*.6,'#5a1446');sPl(g,[[-u*.2,-u*1.4+b],[u*.1,-u*1.95+b],[u*.35,-u*1.35+b]],'#5a1446');
  sE(g,u*.14,-u*.88+b,u*.36,u*.38,'#e8dcc0');sPl(g,[[-u*.1,-u*1.2+b],[-u*.25,-u*1.5+b],[0,-u*1.25+b]],'#e8dcc0');sPl(g,[[u*.38,-u*1.2+b],[u*.55,-u*1.5+b],[u*.3,-u*1.25+b]],'#e8dcc0');
  sE(g,u*.04,-u*.92+b,u*.08,u*.1,'#1a0a14');sE(g,u*.26,-u*.92+b,u*.08,u*.1,'#1a0a14');sGE(g,u*.04,-u*.92+b,u*.05,'#ff90f0');sGE(g,u*.26,-u*.92+b,u*.05,'#ff90f0');}},
 imp:{sz:5,oy:.58,p:(g,u,f)=>{const fl=[-.3,0,.3,0][f],s=wk(f);
  for(const k of[-1,1])sPl(g,[[k*u*.2,-u*.3],[k*u*1.2,-u*(1.1+fl)],[k*u*1.4,-u*.3],[k*u*.9,-u*.1]],'#5a1008');
  g.strokeStyle=OL;g.lineWidth=u*.16;g.beginPath();g.moveTo(-u*.4,u*.3);g.quadraticCurveTo(-u*1.3,u*.6,-u*1.3,-u*.1);g.stroke();g.strokeStyle='#c03a1a';g.lineWidth=u*.09;g.stroke();sPl(g,[[-u*1.3,-u*.1],[-u*1.5,-u*.45],[-u*1.1,-u*.35]],'#c03a1a');
  sL(g,-u*.2,u*.35,-u*.25+s*u*.2,u*.9,u*.18,'#a02810');sL(g,u*.2,u*.35,u*.25-s*u*.2,u*.9,u*.18,'#a02810');
  sE(g,0,0,u*.6,u*.65,sLG(g,0,-u*.6,0,u*.6,'#ff6a3a','#7a1606'));sE(g,u*.05,u*.15,u*.32,u*.36,'rgba(255,170,90,.6)');
  sE(g,u*.1,-u*.82,u*.5,u*.45,'#e8542c');
  for(const k of[-1,1])sPl(g,[[u*.1+k*u*.3,-u*1.1],[u*.1+k*u*.6,-u*1.55],[u*.1+k*u*.45,-u*1.0]],'#3a0c06');
  sGE(g,u*.0,-u*.86,u*.08,'#fff070');sGE(g,u*.3,-u*.86,u*.08,'#fff070');g.strokeStyle='#2a0806';g.lineWidth=u*.06;g.beginPath();g.arc(u*.15,-u*.7,u*.2,.2,Math.PI-.2);g.stroke();
  sGE(g,u*.85,-u*.1,u*.25,'#ffa030');sE(g,u*.85,-u*.1,u*.13,u*.13,'#fff4b0');}},
 spider:{sz:4.8,oy:.5,p:(g,u,f)=>{const ph=f*Math.PI/2;
  for(let i=0;i<4;i++){const a=Math.sin(ph+i*1.6)*.18;for(const k of[-1,1]){const hy=(i-1.5)*u*.22,ky=(i-1.5)*u*.42-u*.5+a*u,fy=(i-1.5)*u*.62+u*.4+a*u*.5;
   sL(g,k*u*.3,hy,k*u*1.05,ky,u*.12,'#2a1e16');sL(g,k*u*1.05,ky,k*u*1.6,fy,u*.1,'#2a1e16');}}
  sE(g,0,u*.45,u*.78,u*.72,sLG(g,0,0,0,u*1.2,'#5e4434','#160e08'));
  sPl(g,[[-u*.18,u*.25],[u*.18,u*.25],[0,u*.5],[u*.18,u*.75],[-u*.18,u*.75],[0,u*.5]],'#c02020');
  sE(g,0,-u*.38,u*.5,u*.45,sLG(g,0,-u*.8,0,0,'#5a4230','#2a1c12'));
  for(const [x,y,r] of [[-u*.14,-u*.62,.07],[u*.14,-u*.62,.07],[-u*.26,-u*.5,.05],[u*.26,-u*.5,.05]])sGE(g,x,y,u*r,'#ff3030');
  sPl(g,[[-u*.18,-u*.78],[-u*.08,-u*1.0],[-u*.02,-u*.8]],'#d8d0b8');sPl(g,[[u*.18,-u*.78],[u*.08,-u*1.0],[u*.02,-u*.8]],'#d8d0b8');}},
 bomber:{sz:4.6,oy:.58,p:(g,u,f)=>{const s=wk(f);
  sL(g,-u*.35,u*.55,-u*.35+s*u*.15,u*.95,u*.2,'#5a5a2a');sL(g,u*.35,u*.55,u*.35-s*u*.15,u*.95,u*.2,'#5a5a2a');
  sE(g,0,0,u*.85,u*.8,sRG(g,-u*.2,-u*.2,u*1.1,'#c8d860','#4a5a14'));
  g.save();g.globalAlpha=.6;sGE(g,0,u*.15,u*.3,'#b0ff40');g.restore();
  for(const [x,y,r] of [[-u*.45,-u*.25,.18],[u*.4,u*.3,.15],[u*.15,-u*.5,.12],[-u*.3,u*.45,.12],[u*.55,-u*.15,.1]])sE(g,x,y,u*r,u*r,'#e0f080');
  g.strokeStyle='#2a2a10';g.lineWidth=u*.06;g.beginPath();g.moveTo(-u*.5,u*.1);g.lineTo(u*.3,u*.2);for(let k=0;k<5;k++){const x=-u*.45+k*u*.17;g.moveTo(x,u*.04);g.lineTo(x+u*.03,u*.22);}g.stroke();
  sL(g,u*.6,-u*.1,u*.95,u*.15,u*.16,'#8a9a4a');
  sE(g,u*.25,-u*.82,u*.36,u*.32,'#9aaa5a');sGE(g,u*.15,-u*.86,u*.06,'#ff3030');sGE(g,u*.38,-u*.86,u*.06,'#ff3030');}},
 ghost:{sz:4.8,oy:.55,p:(g,u,f)=>{const w=[0,1,0,-1][f]*u*.12;
  sPl(g,[[-u*.62,-u*.5],[-u*.3,-u*1.15],[u*.3,-u*1.2],[u*.62,-u*.5],[u*.55,u*.3],[u*.15,u*.55],[-u*.25+w,u*1.0],[-u*.85+w,u*1.45],[-u*.65,u*.5]],sLG(g,0,-u*1.2,0,u*1.4,'#e4f2ff','rgba(110,150,200,.15)'));
  sE(g,u*.12,-u*.62,u*.36,u*.38,'#08121e');sGE(g,u*0,-u*.66,u*.08,'#80f0ff');sGE(g,u*.26,-u*.66,u*.08,'#80f0ff');
  sL(g,u*.3,-u*.1,u*.95,u*.12+w,u*.14,'#c4dcf4');
  g.strokeStyle='#6a7078';g.lineWidth=u*.05;for(let k=0;k<5;k++){g.beginPath();g.ellipse(-u*.4+k*u*.22,u*.25+Math.sin(k)*u*.05,u*.09,u*.06,0,0,TAU);g.stroke();}}},
 scarab:{sz:4.4,oy:.5,p:(g,u,f)=>{const s=wk(f);
  for(const k of[-1,1])for(let i=-1;i<=1;i++)sL(g,i*u*.5,0,i*u*.5+(i===s?u*.2:0),k*u*1.25,u*.1,'#102a28');
  sE(g,0,0,u*1.15,u*.85,sLG(g,-u,-u,u,u,'#6ae0d0','#124a44'));
  g.strokeStyle='#e0c060';g.lineWidth=u*.1;g.beginPath();g.moveTo(-u*1.05,0);g.lineTo(u*.6,0);g.stroke();
  sE(g,-u*.4,-u*.35,u*.12,u*.1,'rgba(255,240,180,.6)');sE(g,-u*.4,u*.35,u*.12,u*.1,'rgba(255,240,180,.6)');
  sE(g,u*1.0,0,u*.38,u*.36,'#1a3a38');sPl(g,[[u*1.2,-u*.12],[u*1.7,-u*.4],[u*1.35,u*.05]],'#e0c060');}},
 shield:{sz:4.8,oy:.62,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.05;
  sL(g,-u*.25,u*.95,u*.55,-u*1.85+b,u*.08,'#5a4030');sPl(g,[[u*.5,-u*1.75+b],[u*.6,-u*2.15+b],[u*.68,-u*1.7+b]],'#c8ccd4');
  sL(g,-u*.22,u*.35+b,-u*.22+s*u*.25,u*.95,u*.26,'#4a4e56');sL(g,u*.22,u*.35+b,u*.22-s*u*.25,u*.95,u*.26,'#4a4e56');
  sE(g,0,0+b,u*.6,u*.6,sLG(g,-u*.5,-u*.5,u*.5,u*.5,'#b4b8c0','#3e424a'));sPl(g,[[-u*.15,-u*.4+b],[u*.15,-u*.4+b],[u*.12,u*.6+b],[-u*.12,u*.6+b]],'#6a1a1a');
  sE(g,u*.05,-u*.9+b,u*.48,u*.5,sLG(g,0,-u*1.4,0,-u*.4,'#c8ccd4','#55595f'));
  g.fillStyle='#0a0808';g.fillRect(u*.0,-u*1.0+b,u*.45,u*.1);g.fillRect(u*.18,-u*1.0+b,u*.1,u*.4);sGE(g,u*.25,-u*.95+b,u*.05,'#ff3020');
  sPl(g,[[-u*.1,-u*1.35+b],[-u*.45,-u*1.7+b],[-u*.05,-u*1.5+b]],'#8a1a1a');
  sRR(g,u*.32,-u*.85+b,u*.5,u*1.65,u*.12,sLG(g,u*.3,-u,u*.8,u,'#9a9fa8','#3a3e46'));
  sE(g,u*.57,-u*.05+b,u*.16,u*.18,'#d8d0b8');g.fillStyle='#1a1210';g.fillRect(u*.5,-u*.1+b,u*.05,u*.06);g.fillRect(u*.6,-u*.1+b,u*.05,u*.06);}},
 brute:{sz:4.4,oy:.6,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.05,sk='#8e8a56';
  sL(g,-u*.3,u*.45+b,-u*.3+s*u*.18,u*.95,u*.3,'#6a6238');sL(g,u*.3,u*.45+b,u*.3-s*u*.18,u*.95,u*.3,'#6a6238');
  sL(g,-u*.5,-u*.3+b,-u*.85,u*.25+b,u*.26,'#6e6a40');
  sE(g,0,u*.1+b,u*.75,u*.68,sLG(g,0,-u*.6,0,u*.8,'#aaa46a','#44401e'));
  sPl(g,[[-u*.5,u*.4+b],[u*.5,u*.4+b],[u*.35,u*.85],[-u*.3,u*.85]],'#5a3a1c');
  sE(g,0,-u*.38+b,u*.82,u*.4,sk);
  sPl(g,[[u*.8,u*.1+b],[u*.98,u*.05+b],[u*1.4,-u*1.35+b],[u*1.08,-u*1.45+b]],sLG(g,u*.8,0,u*1.3,-u*1.4,'#7a5030','#3a2010'));
  g.fillStyle='#e8e0c8';for(const [x,y] of [[1.25,-1.2],[1.15,-.9],[1.3,-.7],[1.05,-.55]]){g.beginPath();g.moveTo(u*x,u*y+b);g.lineTo(u*(x+.14),u*(y-.05)+b);g.lineTo(u*(x+.02),u*(y+.08)+b);g.fill();}
  sL(g,u*.5,-u*.35+b,u*.95,-u*.05+b,u*.28,sk);
  sE(g,u*.15,-u*.82+b,u*.36,u*.32,'#9e9a5e');g.fillStyle='#3a3418';g.fillRect(-u*.08,-u*.98+b,u*.5,u*.08);
  sPl(g,[[u*.0,-u*.68+b],[-u*.04,-u*.95+b],[u*.08,-u*.72+b]],'#f0e8d0');sPl(g,[[u*.32,-u*.68+b],[u*.3,-u*.95+b],[u*.4,-u*.72+b]],'#f0e8d0');
  sGE(g,u*.05,-u*.88+b,u*.05,'#ffcf30');sGE(g,u*.27,-u*.88+b,u*.05,'#ffcf30');}},
 golem:{sz:4.2,oy:.58,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.04;
  sPl(g,[[-u*.5,u*.4],[-u*.15,u*.4],[-u*.2+s*u*.1,u*.95],[-u*.55+s*u*.1,u*.95]],'#5a564e');sPl(g,[[u*.15,u*.4],[u*.5,u*.4],[u*.55-s*u*.1,u*.95],[u*.2-s*u*.1,u*.95]],'#5a564e');
  sE(g,-u*.85,u*.05+b,u*.35,u*.4,'#6e6a62');
  sPl(g,[[-u*.8,-u*.6+b],[-u*.2,-u*.9+b],[u*.6,-u*.75+b],[u*.85,-u*.1+b],[u*.6,u*.6+b],[-u*.5,u*.65+b],[-u*.9,u*.1+b]],sLG(g,-u,-u,u,u,'#9a968e','#3a3630'));
  g.fillStyle='rgba(90,130,60,.6)';g.beginPath();g.ellipse(-u*.4,-u*.6+b,u*.3,u*.12,0,0,TAU);g.fill();
  g.save();g.shadowColor='#ff9a3a';g.shadowBlur=u*.3;g.strokeStyle='#ffa040';g.lineWidth=u*.07;g.beginPath();g.moveTo(-u*.5,u*.3+b);g.lineTo(-u*.15,-u*.05+b);g.lineTo(u*.3,u*.35+b);g.moveTo(u*.2,-u*.6+b);g.lineTo(u*.45,-u*.2+b);g.stroke();g.restore();
  sGE(g,0,u*.05+b,u*.14,'#ffb040');
  sE(g,u*.9,u*.05+b,u*.36,u*.42,'#7a766e');
  sPl(g,[[-u*.25,-u*.85+b],[u*.35,-u*.9+b],[u*.4,-u*1.3+b],[-u*.2,-u*1.35+b]],'#86827a');
  sGE(g,u*.0,-u*1.1+b,u*.07,'#ffb040');sGE(g,u*.25,-u*1.1+b,u*.07,'#ffb040');}},
 lich:{sz:4.8,oy:.6,p:(g,u,f)=>{const h=[0,-1,0,1][f]*u*.06;
  sL(g,u*.7,u*.8+h,u*.82,-u*1.6+h,u*.1,'#3a2a3a');sGE(g,u*.84,-u*1.78+h,u*.22,'#b070ff');sE(g,u*.84,-u*1.78+h,u*.12,u*.12,'#f0d8ff');
  sE(g,0,-u*.95+h,u*.6,u*.55,'#3a2458');
  sPl(g,[[-u*.5,-u*.5+h],[u*.5,-u*.5+h],[u*.85,u*.6],[u*.5,u*1.0],[u*.2,u*.7],[-u*.2,u*1.1],[-u*.6,u*.7],[-u*.85,u*.6]],sLG(g,0,-u*.5,0,u*1.1,'#6a44a8','rgba(30,10,50,.25)'));
  sPl(g,[[-u*.5,-u*.5+h],[u*.5,-u*.5+h],[u*.3,-u*.2+h],[-u*.3,-u*.2+h]],'#e0b040');
  sL(g,u*.2,-u*.2+h,u*.7,-u*.05+h,u*.1,'#e4dcc4');
  skull(g,u*.92,0,-u*.95+h,'#c080ff');
  sPl(g,[[-u*.38,-u*1.18+h],[-u*.3,-u*1.52+h],[-u*.12,-u*1.28+h],[u*.05,-u*1.62+h],[u*.22,-u*1.28+h],[u*.4,-u*1.52+h],[u*.45,-u*1.18+h]],'#e0b040');}},
 boss_grave:{sz:5,oy:.6,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.03;
  sPl(g,[[-u*.7,-u*.5+b],[u*.5,-u*.5+b],[u*.4,u*.9],[u*.1,u*.75],[-u*.3,u*.95],[-u*.6,u*.75],[-u*1.0,u*.9]],sLG(g,0,-u*.5,0,u,'#1e3a1e','#060c06'));
  sL(g,-u*.25,u*.35+b,-u*.25+s*u*.2,u*.95,u*.28,'#2a2e2a');sL(g,u*.25,u*.35+b,u*.25-s*u*.2,u*.95,u*.28,'#2a2e2a');
  sE(g,0,0+b,u*.62,u*.6,sLG(g,-u*.5,-u*.5,u*.5,u*.6,'#5a6258','#141814'));
  skull(g,u*.5,-u*.12,-u*.05+b,'#9aff6a');
  for(const k of[-1,1]){sE(g,k*u*.58,-u*.38+b,u*.3,u*.24,'#3a403a');sPl(g,[[k*u*.5,-u*.55+b],[k*u*.75,-u*.95+b],[k*u*.75,-u*.5+b]],'#c8c8b8');}
  sL(g,u*.4,u*.3+b,u*1.15,-u*1.4+b,u*.12,'#2a2a2a');
  g.save();g.shadowColor='#9aff6a';g.shadowBlur=u*.25;sPl(g,[[u*.95,-u*.95+b],[u*1.08,-u*.88+b],[u*1.5,-u*2.0+b],[u*1.38,-u*2.05+b]],sLG(g,u,-u,u*1.5,-u*2,'#d8e8d0','#5a7a50'));g.restore();
  skull(g,u,0,-u*.95+b,'#9aff6a');
  g.save();g.shadowColor='#9aff6a';g.shadowBlur=u*.3;for(let k=0;k<5;k++){const x=-u*.36+k*u*.18;sPl(g,[[x-u*.07,-u*1.28+b],[x,-u*(1.6+(k%2)*.2)+b],[x+u*.07,-u*1.28+b]],'#7ae050');}g.restore();
  g.fillStyle='#c8a030';g.fillRect(-u*.42,-u*1.32+b,u*.86,u*.08);}},
 boss_desert:{sz:5,oy:.6,p:(g,u,f)=>{const s=wk(f);
  sPl(g,[[u*.6,u*.6],[u*1.3,u*.5+s*u*.05],[u*1.5,u*.2],[u*1.25,u*.35]],'#a07a30');
  sE(g,0,u*.55,u*1.1,u*.42,sLG(g,0,u*.1,0,u,'#e0b050','#6a4a14'));g.strokeStyle='rgba(60,40,10,.5)';g.lineWidth=u*.03;for(let k=0;k<6;k++){g.beginPath();g.arc(-u*.8+k*u*.32,u*.55,u*.14,0,Math.PI);g.stroke();}
  sPl(g,[[-u*.75,-u*1.55],[0,-u*1.85],[u*.75,-u*1.55],[u*.65,-u*.4],[-u*.65,-u*.4]],sLG(g,0,-u*1.8,0,-u*.4,'#3e8a76','#123a30'));
  g.strokeStyle='#e0c060';g.lineWidth=u*.04;for(let k=0;k<3;k++){g.beginPath();g.ellipse(0,-u*1.05,u*(.6-k*.15),u*(.62-k*.15),0,0,TAU);g.stroke();}
  sE(g,0,-u*.15,u*.42,u*.55,sLG(g,0,-u*.6,0,u*.4,'#d8a868','#7a5428'));
  sE(g,0,-u*.48,u*.5,u*.16,'#e0b040');for(let k=-1;k<=1;k++)sE(g,k*u*.25,-u*.46,u*.06,u*.06,'#3ad0c0');
  sL(g,u*.3,-u*.25,u*.75,-u*.1,u*.12,'#c89858');sL(g,u*.8,u*.4,u*.85,-u*1.4,u*.07,'#e0b040');
  g.beginPath();g.arc(u*.85,-u*1.5,u*.18,Math.PI*1.1,Math.PI*1.9,true);g.strokeStyle='#e0b040';g.lineWidth=u*.06;g.stroke();
  sE(g,0,-u*.92,u*.3,u*.34,'#d0a060');
  sPl(g,[[-u*.36,-u*1.0],[-u*.32,-u*1.3],[0,-u*1.42],[u*.32,-u*1.3],[u*.36,-u*1.0],[u*.42,-u*.6],[u*.28,-u*.85],[-u*.28,-u*.85],[-u*.42,-u*.6]],'#e0b040');
  g.fillStyle='#2a6a8a';g.fillRect(-u*.3,-u*1.12,u*.6,u*.05);sGE(g,-u*.1,-u*.92,u*.05,'#ffb030');sGE(g,u*.12,-u*.92,u*.05,'#ffb030');}},
 boss_ice:{sz:5,oy:.62,p:(g,u,f)=>{const s=wk(f),b=-Math.abs(s)*u*.04,sk=sLG(g,0,-u,0,u,'#8ab8e0','#2a4a70');
  sL(g,-u*.3,u*.4+b,-u*.3+s*u*.2,u*.92,u*.32,'#5a7aa0');sL(g,u*.3,u*.4+b,u*.3-s*u*.2,u*.92,u*.32,'#5a7aa0');
  sE(g,-u*.3+s*u*.2,u*.98,u*.28,u*.14,'#e8eef4');sE(g,u*.3-s*u*.2,u*.98,u*.28,u*.14,'#e8eef4');
  sL(g,-u*.6,-u*.3+b,-u*.9,u*.3+b,u*.28,'#6a90b8');
  sE(g,0,0+b,u*.7,u*.65,sk);sPl(g,[[-u*.65,u*.25+b],[u*.65,u*.25+b],[u*.55,u*.7+b],[-u*.55,u*.7+b]],'#d8e2ea');
  sE(g,-u*.55,-u*.4+b,u*.38,u*.26,'#e8eef4');sE(g,u*.55,-u*.4+b,u*.38,u*.26,'#e8eef4');
  sPl(g,[[u*.8,u*.2+b],[u*.95,u*.1+b],[u*1.55,-u*1.5+b],[u*1.2,-u*1.65+b],[u*1.0,-u*1.2+b]],sLG(g,u,0,u*1.5,-u*1.6,'#e8f8ff','#5a9ad0'));
  sL(g,u*.5,-u*.3+b,u*.95,u*.05+b,u*.26,'#7aa0c8');
  sE(g,0,-u*.92+b,u*.42,u*.4,sk);
  for(let k=0;k<6;k++){const x=-u*.32+k*u*.13;sPl(g,[[x-u*.06,-u*.72+b],[x+u*.06,-u*.72+b],[x,-u*(.25+(k%2)*.12)+b]],'#d8f0ff');}
  sGE(g,-u*.12,-u*.98+b,u*.06,'#e0ffff');sGE(g,u*.14,-u*.98+b,u*.06,'#e0ffff');
  for(let k=0;k<5;k++){const x=-u*.3+k*u*.15;sPl(g,[[x-u*.06,-u*1.22+b],[x,-u*(1.5+(k%2)*.18)+b],[x+u*.06,-u*1.22+b]],'#a8e0ff');}}},
 boss_abyss:{sz:5.4,oy:.58,p:(g,u,f)=>{const s=wk(f),fl=[-.15,0,.15,0][f];
  for(const k of[-1,1]){sPl(g,[[k*u*.3,-u*.5],[k*u*1.3,-u*(1.5+fl)],[k*u*2.1,-u*(1.1+fl)],[k*u*1.9,-u*.3],[k*u*1.5,-u*.5],[k*u*1.3,0],[k*u*.8,-u*.2]],sLG(g,0,-u*1.5,0,0,'#5a0a1a','#140208'));
   g.strokeStyle='rgba(255,60,90,.4)';g.lineWidth=u*.03;g.beginPath();g.moveTo(k*u*.4,-u*.45);g.lineTo(k*u*1.3,-u*(1.5+fl));g.moveTo(k*u*.4,-u*.45);g.lineTo(k*u*1.9,-u*.3);g.stroke();}
  sL(g,-u*.25,u*.35,-u*.35+s*u*.2,u*.95,u*.24,'#2a0810');sL(g,u*.25,u*.35,u*.35-s*u*.2,u*.95,u*.24,'#2a0810');
  sE(g,0,0,u*.62,u*.62,sLG(g,0,-u*.6,0,u*.6,'#6a1426','#160408'));
  sGE(g,0,-u*.05,u*.18,'#ff4080');sE(g,0,-u*.05,u*.1,u*.1,'#ffd0e0');
  for(const k of[-1,1]){sPl(g,[[k*u*.45,-u*.5],[k*u*.85,-u*.95],[k*u*.7,-u*.4]],'#d8ccb8');sL(g,k*u*.5,-u*.2,k*u*.95,u*.3,u*.2,'#4a0c18');for(let c=0;c<3;c++)sPl(g,[[k*u*.9+c*u*.06*k,u*.3],[k*u*1.02+c*u*.06*k,u*.5],[k*u*.96+c*u*.06*k,u*.3]],'#e8dcc4');}
  sE(g,0,-u*.92,u*.4,u*.38,'#3a0812');
  for(const k of[-1,1])sPl(g,[[k*u*.25,-u*1.15],[k*u*.75,-u*1.45],[k*u*.85,-u*1.95],[k*u*.62,-u*1.5],[k*u*.3,-u*1.35]],'#e8dcc4');
  sGE(g,-u*.14,-u*.95,u*.06,'#ff60a0');sGE(g,u*.14,-u*.95,u*.06,'#ff60a0');g.save();g.globalAlpha=.8;sGE(g,0,-u*.75,u*.05,'#ff8040');g.restore();}}
};
PAINT.spiderling=PAINT.spider;
const SPR=new Map();
function sprite(kind,u,f,flash,pal){
 const key=kind+'|'+u+'|'+f+'|'+(flash?1:0)+'|'+(pal||'');let c=SPR.get(key);if(c)return c;
 const def=PAINT[kind]||PAINT.zombie,sz=Math.ceil(u*def.sz),Q=2,can=document.createElement('canvas');can.width=can.height=sz*Q;
 const g=can.getContext('2d');g.scale(Q,Q);g.translate(sz/2,sz*def.oy);OLW=Math.max(1.3,u*.09);def.p(g,u,f,pal);
 if(pal&&pal[0]==='#'){const cp=document.createElement('canvas');cp.width=can.width;cp.height=can.height;cp.getContext('2d').drawImage(can,0,0);g.setTransform(1,0,0,1,0,0);g.globalAlpha=.8;g.globalCompositeOperation='color';g.fillStyle=pal;g.fillRect(0,0,can.width,can.height);g.globalAlpha=1;g.globalCompositeOperation='destination-in';g.drawImage(cp,0,0);g.globalCompositeOperation='source-over';}
 if(flash){g.setTransform(1,0,0,1,0,0);g.globalCompositeOperation='source-atop';g.fillStyle='rgba(255,255,255,.85)';g.fillRect(0,0,can.width,can.height);}
 c={can,sz,oy:def.oy};SPR.set(key,c);return c;
}
function drawSprite(kind,u,f,x,y,scale,flip,flash,pal,alpha){
 const s=sprite(kind,u,f,flash,pal),w=s.sz*scale;
 ctx.save();ctx.translate(x,y);if(flip)ctx.scale(-1,1);if(alpha<1)ctx.globalAlpha=alpha;ctx.drawImage(s.can,-w/2,-w*s.oy,w,w);ctx.restore();
}
function prewarm(){try{atlKeep();}catch(e){logErr('atlKeep',e);}const kinds=new Set([P.cls,...actInfo().pool.map(p=>p[1])]);for(const k of kinds){const T=ETYPES[k],u=T?T.r:14,kk=T&&T.spr||k,pl=T&&T.tint||'';for(let f=0;f<4;f++){sprite(kk,u,f,false,pl);sprite(kk,u,f,true,pl);}}}

/* ================= 렌더 공통 ================= */
function circle(x,y,r,fill){if(!(r>0))return;ctx.beginPath();ctx.arc(x,y,r,0,TAU);ctx.fillStyle=fill;ctx.fill();}
function shadow(x,y,r){ctx.fillStyle='rgba(0,0,0,.35)';ctx.beginPath();ctx.ellipse(x,y+r*.8,r*.95,r*.35,0,0,TAU);ctx.fill();}
const font=(w,s)=>`${w} ${s}px "Noto Sans KR",sans-serif`;
/* 벽 질감: 다듬은 돌 블록(윗면)·벽돌(앞면) 패턴 */
const WTEX={};
function wallTex(A){const key=A.th+A.wall;if(WTEX[key])return WTEX[key];if(typeof document==='undefined')return null;
 const mk=(w,h,bw,bh,base,dark)=>{const c=document.createElement('canvas');c.width=w;c.height=h;const g=c.getContext('2d'),n=gNoise(64,4,base.length*31+bw);
  g.fillStyle=base;g.fillRect(0,0,w,h);for(let y=0;y<h;y+=bh){const off=(y/bh)%2?bw/2:0;for(let x=-off;x<w;x+=bw){const v=n[((y/bh*7+x/bw*13)|0)%4096]-.5;g.fillStyle=`rgba(${v>0?255:0},${v>0?255:0},${v>0?255:0},${Math.abs(v)*.35})`;g.fillRect(x+1,y+1,bw-2,bh-2);g.strokeStyle=dark;g.lineWidth=2;g.strokeRect(x+1,y+1,bw-2,bh-2);g.fillStyle='rgba(255,255,255,.06)';g.fillRect(x+2,y+2,bw-4,2);}}
  for(let i=0;i<w*h/90;i++){g.fillStyle=`rgba(0,0,0,${Math.random()*.25})`;g.fillRect(Math.random()*w,Math.random()*h,2,2);}return ctx.createPattern(c,'repeat');};
 return WTEX[key]={top:mk(96,96,32,24,A.wallTop,'rgba(0,0,0,.35)'),front:mk(96,18,28,9,A.wall,'rgba(0,0,0,.45)')};}
function drawOb(o,A){
 const th=A.th;
 if(o.t==='wall'&&wallTex(A)){const W=WTEX[A.th+A.wall];
  ctx.fillStyle='rgba(0,0,0,.45)';ctx.fillRect(o.x+6,o.y+8,o.w,o.h);
  ctx.save();ctx.translate(o.x,o.y);ctx.fillStyle=W.front;ctx.fillRect(0,o.h-16,o.w,18);ctx.fillStyle='rgba(0,0,0,.35)';ctx.fillRect(0,o.h-16,o.w,18);
  ctx.translate(0,-16);ctx.fillStyle=W.top;ctx.fillRect(0,0,o.w,o.h);ctx.restore();
  ctx.fillStyle='rgba(255,255,255,.08)';ctx.fillRect(o.x,o.y-16,o.w,2);ctx.fillStyle='rgba(0,0,0,.4)';ctx.fillRect(o.x,o.y+o.h-17,o.w,2);
  if(th==='ice'){ctx.fillStyle='rgba(235,245,255,.75)';ctx.fillRect(o.x,o.y-16,o.w,5);}
  if(th==='grave'){ctx.fillStyle='rgba(60,84,40,.55)';ctx.fillRect(o.x,o.y-16,Math.min(o.w,34),4);}
  if(th==='abyss'){ctx.strokeStyle='rgba(255,70,30,.55)';ctx.lineWidth=1.5;ctx.beginPath();ctx.moveTo(o.x+o.w*.3,o.y+o.h-16);ctx.lineTo(o.x+o.w*.34,o.y+o.h);ctx.stroke();}
  return;}
 if(o.t==='wall'){
  ctx.fillStyle='rgba(0,0,0,.35)';ctx.fillRect(o.x+5,o.y+6,o.w,o.h);
  ctx.fillStyle=A.wall;ctx.fillRect(o.x,o.y+o.h-14,o.w,14);
  ctx.fillStyle=A.wallTop;ctx.fillRect(o.x,o.y-14,o.w,o.h);
  ctx.strokeStyle='rgba(0,0,0,.25)';ctx.lineWidth=1;ctx.beginPath();
  const hor=o.w>o.h;if(hor){for(let x=o.x+18;x<o.x+o.w;x+=22){ctx.moveTo(x,o.y+o.h-14);ctx.lineTo(x,o.y+o.h);}ctx.moveTo(o.x,o.y-14+o.h/2);ctx.lineTo(o.x+o.w,o.y-14+o.h/2);}
  else{for(let y=o.y+8;y<o.y+o.h-14;y+=22){ctx.moveTo(o.x,y);ctx.lineTo(o.x+o.w,y);}}ctx.stroke();
  if(th==='ice'){ctx.fillStyle='rgba(240,248,255,.85)';ctx.fillRect(o.x,o.y-14,o.w,5);}
  if(th==='abyss'){ctx.strokeStyle='rgba(255,70,30,.6)';ctx.beginPath();ctx.moveTo(o.x+o.w*.3,o.y+o.h-14);ctx.lineTo(o.x+o.w*.35,o.y+o.h);ctx.stroke();}
  if(th==='grave'){ctx.fillStyle='rgba(70,90,50,.5)';ctx.fillRect(o.x,o.y-14,Math.min(o.w,30),4);}
  return;}
 if(drawObProp(o,A))return;
 shadow(o.x,o.y,o.r);
 if(o.t==='rock'){
  ctx.fillStyle=A.rock;ctx.beginPath();o.pts.forEach((k,i)=>{const a=i*TAU/8;ctx.lineTo(o.x+Math.cos(a)*o.r*k,o.y+Math.sin(a)*o.r*k*.85-4);});ctx.closePath();ctx.fill();
  ctx.fillStyle=A.rockHi;ctx.beginPath();ctx.ellipse(o.x-o.r*.2,o.y-o.r*.4-4,o.r*.5,o.r*.3,-.4,0,TAU);ctx.fill();
  if(th==='ice'){ctx.fillStyle='rgba(240,248,255,.85)';ctx.beginPath();ctx.ellipse(o.x,o.y-o.r*.55-4,o.r*.65,o.r*.25,0,0,TAU);ctx.fill();}
  if(th==='abyss')circle(o.x+o.r*.3,o.y-2,2,'#ff5030');
 }else if(o.t==='tall'){
  if(th==='grave'){circle(o.x,o.y,o.r*.55,'#2e241c');ctx.strokeStyle='#3a2e24';ctx.lineWidth=4;ctx.beginPath();for(let i=0;i<5;i++){const a=-Math.PI/2+(i-2)*.5+o.v*.3;ctx.moveTo(o.x,o.y-4);ctx.lineTo(o.x+Math.cos(a)*o.r*2.2,o.y-4+Math.sin(a)*o.r*2.4);}ctx.stroke();ctx.lineWidth=2;ctx.beginPath();for(let i=0;i<5;i++){const a=-Math.PI/2+(i-2)*.5+o.v*.3,bx=o.x+Math.cos(a)*o.r*2.2,by=o.y-4+Math.sin(a)*o.r*2.4;ctx.moveTo(bx,by);ctx.lineTo(bx+8,by-8);}ctx.stroke();}
  else if(th==='desert'){ctx.fillStyle='#4a7a3a';ctx.beginPath();ctx.ellipse(o.x,o.y-o.r,o.r*.55,o.r*1.4,0,0,TAU);ctx.fill();ctx.beginPath();ctx.ellipse(o.x-o.r*.9,o.y-o.r*1.1,o.r*.3,o.r*.6,0,0,TAU);ctx.ellipse(o.x+o.r*.9,o.y-o.r*1.4,o.r*.3,o.r*.6,0,0,TAU);ctx.fill();ctx.strokeStyle='rgba(20,40,10,.5)';ctx.lineWidth=1;ctx.beginPath();ctx.moveTo(o.x,o.y-o.r*2.3);ctx.lineTo(o.x,o.y+o.r*.3);ctx.stroke();}
  else if(th==='ice'){ctx.fillStyle='rgba(170,220,250,.9)';ctx.beginPath();ctx.moveTo(o.x-o.r,o.y);ctx.lineTo(o.x-o.r*.3,o.y-o.r*3);ctx.lineTo(o.x+o.r*.2,o.y-o.r*.8);ctx.lineTo(o.x+o.r*.6,o.y-o.r*2.3);ctx.lineTo(o.x+o.r,o.y);ctx.closePath();ctx.fill();ctx.fillStyle='rgba(255,255,255,.6)';ctx.beginPath();ctx.moveTo(o.x-o.r*.5,o.y-2);ctx.lineTo(o.x-o.r*.3,o.y-o.r*2.6);ctx.lineTo(o.x-o.r*.1,o.y-2);ctx.fill();}
  else{ctx.fillStyle='#160c1a';ctx.beginPath();ctx.moveTo(o.x-o.r,o.y);ctx.lineTo(o.x,o.y-o.r*3.4);ctx.lineTo(o.x+o.r,o.y);ctx.closePath();ctx.fill();ctx.strokeStyle='rgba(200,80,255,.6)';ctx.lineWidth=1.5;ctx.beginPath();ctx.moveTo(o.x,o.y-o.r*3);ctx.lineTo(o.x-o.r*.2,o.y-o.r);ctx.stroke();}
 }else if(o.t==='post'){
  if(th==='grave'){ctx.fillStyle='#6a6a62';ctx.beginPath();ctx.moveTo(o.x-9,o.y+2);ctx.lineTo(o.x-9,o.y-14);ctx.arc(o.x,o.y-14,9,Math.PI,0);ctx.lineTo(o.x+9,o.y+2);ctx.fill();ctx.fillStyle='#4a4a44';ctx.fillRect(o.x-1,o.y-18,2,10);ctx.fillRect(o.x-4,o.y-15,8,2);}
  else if(th==='desert'){circle(o.x,o.y-6,o.r,'#a8875a');circle(o.x,o.y-8,o.r*.75,'#c0a070');ctx.strokeStyle='rgba(60,40,20,.4)';ctx.beginPath();ctx.arc(o.x,o.y-8,o.r*.4,0,TAU);ctx.stroke();}
  else if(th==='ice'){ctx.fillStyle='rgba(150,200,235,.9)';ctx.fillRect(o.x-10,o.y-18,20,20);ctx.fillStyle='rgba(240,250,255,.7)';ctx.fillRect(o.x-10,o.y-18,20,5);}
  else{ctx.fillStyle='#d8ccb8';ctx.beginPath();ctx.moveTo(o.x-7,o.y);ctx.lineTo(o.x,o.y-24);ctx.lineTo(o.x+7,o.y);ctx.fill();}
 }else if(o.t==='brazier'){
  circle(o.x,o.y-4,o.r,'#2a2420');circle(o.x,o.y-6,o.r*.7,'#140e0c');
  const f=Math.sin(S.t*12+o.v*10)*2;for(const [r,c,dy] of [[8,'#ff6a1a',10],[5.5,'#ffb040',13],[3,'#fff0b0',15]]){ctx.fillStyle=c;ctx.beginPath();ctx.moveTo(o.x-r,o.y-6);ctx.quadraticCurveTo(o.x,o.y-6-dy*2-f,o.x+r,o.y-6);ctx.fill();}
 }
}
const DECO_H={13:[26,1],14:[74,0],15:[62,0],16:[72,0],17:[24,0],18:[36,1],19:[92,0],20:[70,1]};
function drawDeco(o,A){const h=DECO_H[o.k];if(!h||!PROP_M[A.th]||!PROP_M[A.th].hw[o.k])return;ctx.fillStyle='rgba(0,0,0,.35)';ctx.beginPath();ctx.ellipse(o.x,o.y,h[0]*(h[1]?.45:.3),h[0]*.12+4,0,0,TAU);ctx.fill();drawProp(A.th,o.k,o.x,o.y,h[0],o.v>.5,!!h[1]);}
function drawObProp(o,A){
 const th=A.th,fy=o.y+o.r*.35,fl=o.v>.5;
 ctx.fillStyle='rgba(0,0,0,.42)';ctx.beginPath();ctx.ellipse(o.x,fy-1,o.r*1.15,o.r*.42,0,0,TAU);ctx.fill();
 if(o.t==='rock')return drawProp(th,Math.floor(o.v*3)%3,o.x,fy,o.r*2.6,fl,true);
 if(o.t==='tall')return drawProp(th,o.v>.5?4:3,o.x,fy,o.r*5.4,fl);
 if(o.t==='post')return drawProp(th,o.v>.5?6:5,o.x,fy,o.r*3.4,fl);
 if(o.t==='brazier'){if(!drawProp(th,7,o.x,fy,52,false))return false;const f=Math.sin(S.t*12+o.v*10)*2,by=fy-50;ctx.globalCompositeOperation='lighter';for(const [r,c,dy] of [[9,'#ff5a10',12],[6,'#ffa030',15],[3.5,'#fff0b0',17]]){ctx.fillStyle=c;ctx.beginPath();ctx.moveTo(o.x-r,by);ctx.quadraticCurveTo(o.x+Math.sin(S.t*7+o.v)*3,by-dy*2-f,o.x+r,by);ctx.fill();}ctx.globalCompositeOperation='source-over';return true;}
 return false;}
function drawObj(o,A){
 const th=A.th;
 if(o.t!=='urn'||!o.done){const fy=o.y+o.r*.35;
  if(o.t==='urn'&&propAtl(th).ok){ctx.fillStyle='rgba(0,0,0,.42)';ctx.beginPath();ctx.ellipse(o.x,fy-1,o.r*1.1,o.r*.4,0,0,TAU);ctx.fill();drawProp(th,o.v>.5?9:8,o.x,fy,28,o.v>.5);return;}
  if(o.t==='chest'&&propAtl(th).ok){ctx.fillStyle='rgba(0,0,0,.42)';ctx.beginPath();ctx.ellipse(o.x,fy-1,o.r*1.2,o.r*.42,0,0,TAU);ctx.fill();drawProp(th,o.done?11:10,o.x,fy,o.done?42:30,false);if(!o.done){const gl=.18+.12*Math.sin(S.t*4);ctx.globalCompositeOperation='lighter';ctx.fillStyle=`rgba(255,210,74,${gl})`;ctx.beginPath();ctx.arc(o.x,o.y-8,24,0,TAU);ctx.fill();ctx.globalCompositeOperation='source-over';}return;}
  if(o.t==='npc'){if(o.done)return;const T=NPC_T[o.kind];ctx.fillStyle='rgba(0,0,0,.45)';ctx.beginPath();ctx.ellipse(o.x,fy-1,o.r*1.2,o.r*.45,0,0,TAU);ctx.fill();/* v0.10.25 조우 NPC */
   if(!drawAtl('shade_run',(S.t*4)%(ATL_M.shade_run?ATL_M.shade_run.f:8),Math.atan2(P.y-o.y,P.x-o.x),o.x,fy,70,{tint:T.tint}))circle(o.x,fy-30,14,T.tint);
   const oy=fy-96,pu=.5+.5*Math.sin(S.t*4);ctx.font=font(800,18);ctx.textAlign='center';ctx.lineWidth=4;ctx.strokeStyle='rgba(0,0,0,.85)';ctx.strokeText('!',o.x,oy+pu*4);ctx.fillStyle='#ffd27a';ctx.fillText('!',o.x,oy+pu*4);
   if((o.x-P.x)**2+(o.y-P.y)**2<260*260){ctx.font=font(700,12);ctx.lineWidth=3;ctx.strokeText(T.n+' · 닿으면 대화',o.x,oy-16);ctx.fillStyle='#ffd27a';ctx.fillText(T.n+' · 닿으면 대화',o.x,oy-16);}return;}
  if(o.t==='altar'){if(o.done)return;const pu=.5+.5*Math.sin(S.t*3);ctx.fillStyle='rgba(0,0,0,.45)';ctx.beginPath();ctx.ellipse(o.x,fy-1,o.r*1.4,o.r*.5,0,0,TAU);ctx.fill();if(propAtl(th).ok)drawProp(th,12,o.x,fy,86,false);else{ctx.fillStyle='#3a2a4a';ctx.fillRect(o.x-14,fy-60,28,60);}/* v0.10.24 선택의 제단 */
   const oy=fy-92;ctx.globalCompositeOperation='lighter';ctx.globalAlpha=.35*pu+.2;circle(o.x,oy,26,'#b07aff');ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';ctx.fillStyle='#e0c8ff';ctx.beginPath();ctx.moveTo(o.x,oy-10);ctx.lineTo(o.x+8,oy);ctx.lineTo(o.x,oy+10);ctx.lineTo(o.x-8,oy);ctx.closePath();ctx.fill();
   if((o.x-P.x)**2+(o.y-P.y)**2<260*260){ctx.font=font(700,12);ctx.textAlign='center';ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.85)';ctx.strokeText('선택의 제단 · 닿으면 세 가지 중 하나',o.x,oy-30);ctx.fillStyle='#c9a0ff';ctx.fillText('선택의 제단 · 닿으면 세 가지 중 하나',o.x,oy-30);}return;}
  if(o.t==='shrine'&&propAtl(th).ok){const SH=SHRINES[o.kind];ctx.fillStyle='rgba(0,0,0,.45)';ctx.beginPath();ctx.ellipse(o.x,fy-1,o.r*1.4,o.r*.5,0,0,TAU);ctx.fill();drawProp(th,12,o.x,fy,86,false);
   const c=o.done?'#555':SH.col,pu=o.done?0:.5+.5*Math.sin(S.t*3),oy=fy-92;circle(o.x,oy,7,c);if(!o.done){ctx.globalCompositeOperation='lighter';ctx.globalAlpha=.3*pu+.15;circle(o.x,oy,22,c);ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';}
   if(!o.done&&(o.x-P.x)**2+(o.y-P.y)**2<200*200){ctx.font=font(700,12);ctx.textAlign='center';ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.85)';ctx.strokeText(SH.n,o.x,oy-30);ctx.fillStyle=SH.col;ctx.fillText(SH.n,o.x,oy-30);ctx.strokeText(SH.d,o.x,oy-16);ctx.fillStyle='#d8cfc0';ctx.fillText(SH.d,o.x,oy-16);}return;}}
 if(o.t==='urn'){
  if(o.done){ctx.fillStyle='rgba(120,90,60,.5)';for(let i=0;i<4;i++)ctx.fillRect(o.x-8+i*5,o.y+(i%2)*3,4,3);return;}
  shadow(o.x,o.y,o.r);
  if(th==='ice'){ctx.fillStyle='#6a4a2a';ctx.fillRect(o.x-10,o.y-16,20,18);ctx.strokeStyle='#3a2814';ctx.lineWidth=2;ctx.strokeRect(o.x-10,o.y-16,20,18);ctx.beginPath();ctx.moveTo(o.x-10,o.y-16);ctx.lineTo(o.x+10,o.y+2);ctx.stroke();}
  else if(th==='abyss'){for(const [dx,dy] of [[-5,-2],[5,-2],[0,-10]]){circle(o.x+dx,o.y+dy,6,'#d8ccb8');circle(o.x+dx-2,o.y+dy-1,1.5,'#200a10');circle(o.x+dx+2,o.y+dy-1,1.5,'#200a10');}}
  else{const c=th==='desert'?'#a8703a':'#7a5a3a';ctx.fillStyle=c;ctx.beginPath();ctx.ellipse(o.x,o.y-8,o.r*.9,o.r,0,0,TAU);ctx.fill();ctx.fillStyle='rgba(0,0,0,.35)';ctx.fillRect(o.x-5,o.y-20,10,4);ctx.fillStyle='rgba(255,255,255,.15)';ctx.beginPath();ctx.ellipse(o.x-3,o.y-12,2.5,5,0,0,TAU);ctx.fill();}
 }else if(o.t==='chest'){
  shadow(o.x,o.y,o.r);ctx.fillStyle='#5a3a1a';ctx.fillRect(o.x-14,o.y-14,28,16);ctx.fillStyle='#e0b040';ctx.fillRect(o.x-14,o.y-14,28,3);ctx.fillRect(o.x-2,o.y-12,4,6);
  if(o.done){ctx.fillStyle='#2a180a';ctx.fillRect(o.x-12,o.y-26,24,10);}else{ctx.fillStyle='#6a4520';ctx.fillRect(o.x-14,o.y-22,28,8);const gl=.3+.2*Math.sin(S.t*4);ctx.fillStyle=`rgba(255,210,74,${gl})`;ctx.beginPath();ctx.arc(o.x,o.y-10,22,0,TAU);ctx.fill();}
 }else{
  const SH=SHRINES[o.kind];shadow(o.x,o.y,o.r);circle(o.x,o.y,o.r,'#3a3434');circle(o.x,o.y-2,o.r*.75,'#4a4444');
  ctx.fillStyle='#5a5454';ctx.fillRect(o.x-6,o.y-34,12,32);
  const c=o.done?'#555':SH.col,pu=o.done?0:.5+.5*Math.sin(S.t*3);
  circle(o.x,o.y-38,7,c);if(!o.done){ctx.globalAlpha=.25*pu+.1;circle(o.x,o.y-38,20,c);ctx.globalAlpha=1;}
  if(!o.done&&(o.x-P.x)**2+(o.y-P.y)**2<200*200){ctx.font=font(700,12);ctx.textAlign='center';ctx.fillStyle=SH.col;ctx.fillText(SH.n,o.x,o.y-54);ctx.fillStyle='#a39a8c';ctx.fillText(SH.d,o.x,o.y-40-30);}
 }
}
function drawEnemy(e){
 const x=e.x,y=e.y,r=e.r,T=ETYPES[e.type]||{};
 if(Q()>0||e.elite||e.boss){ctx.fillStyle='rgba(0,0,0,.45)';ctx.beginPath();ctx.ellipse(x,y+2,r*1.05,r*.38,0,0,TAU);ctx.fill();}
 if(e.ccImm>0){ctx.strokeStyle='#ff4a3a';ctx.lineWidth=2;ctx.globalAlpha=.55+.3*Math.sin(S.t*14+e.ph);ctx.beginPath();ctx.ellipse(x,y+2,r*1.15,r*.42,0,0,TAU);ctx.stroke();ctx.globalAlpha=1;}/* v0.10.20 제어 면역 표시 */
 if(e.elite){const c=e.named?'#d080ff':e.champ?'#ff9a2e':'#ffd24a';ctx.strokeStyle=c;ctx.lineWidth=2;ctx.globalAlpha=.6+.3*Math.sin(e.ph*.5);ctx.beginPath();ctx.ellipse(x,y+2,r*1.25,r*.46,0,0,TAU);ctx.stroke();ctx.globalAlpha=1;}
 let ok=false,H;
 if(e.boss){
  if(e.windup>0){ctx.strokeStyle='rgba(255,40,40,.45)';ctx.lineWidth=r*1.2;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(x+e.cdx*380,y+e.cdy*380);ctx.stroke();}
  const bn=BOSS_ATL[actInfo().th],ca=S.t-(e.castRT||-9),atk=ca<.75||e.windup>0;H=r*(e.mid?3.6:3.5);
  ok=drawAtl(bn+(atk?'_atk':'_run'),atk?Math.min(7,ca/.75*8):e.ph*.9%8,e.fa,x,y,H,{full:1,flash:e.flash>0||(e.enr&&Math.sin(S.t*8)>.6)});
 }else{
  const sp=ESPR[e.type]||['zombie'];H=r*(EHK[sp[0]]||4.5);const fly=(sp[0]==='bat'?10+Math.sin(e.ph)*4:0)+(e.lpH||0),spec=!!sp[2];
  if(e.chW>0){ctx.globalAlpha=.5;ctx.strokeStyle='#ff5040';ctx.lineWidth=3;ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(x+Math.cos(e.chA)*150,y+Math.sin(e.chA)*150);ctx.stroke();ctx.globalAlpha=1;}
  ok=drawAtl(sp[0]+'_run',e.ph*(.55+e.spd/220)%ATL_M[sp[0]+'_run'].f,e.fa,x,y-fly,H,{tint:e.champ?'#ffa030':sp[1]||'',spec,alpha:spec?.62:1,flash:e.flash>0});
 }
 e._H=H;
 if(!ok){let kind=T.spr||e.type,u=T.r,pal=T.tint||'';if(e.boss){kind='boss_'+actInfo().th;u=38;pal='';}
  drawSprite(kind,u,Math.floor(e.ph/1.7)%4,x,y,r/u*(e.boss?1.1:1.22),Math.cos(e.fa)<0,e.flash>0,pal,T.ghost?.72:1);}
 if(e.freezeT>0){ctx.globalAlpha=.35;ctx.fillStyle='#bfe8ff';ctx.beginPath();ctx.ellipse(x,y-H*.45,r*1.2,H*.55,0,0,TAU);ctx.fill();ctx.globalAlpha=1;}
 /* v0.9.75 상태이상 표시: 머리 위 작은 점(화상 주황·중독 초록·약화 흰·취약 보라 테두리), 파멸은 보라 룬 고리가 줄어듦 */
 {let k=0;const hy=y-H-6;const dot=c=>{ctx.fillStyle=c;ctx.beginPath();ctx.arc(x-12+k*8,hy,3,0,TAU);ctx.fill();k++;};
  if(e.burnT>0)dot('#ff7a2a');if(e.poisT>0)dot('#7ae07a');if(e.weakT>S.t)dot('#fff0a0');if(e.vulnT>S.t)dot('#c9a0ff');if(e.bleedT>0)dot('#ff4060');
  if(e.doomT>0){ctx.strokeStyle='#b07aff';ctx.lineWidth=2;ctx.globalAlpha=.85;ctx.beginPath();ctx.arc(x,y-H*.5,r*(1+e.doomT*.6),0,TAU);ctx.stroke();ctx.globalAlpha=1;}}
 if(e.elite){const w=r*2.4,ty=y-H-8;ctx.fillStyle='rgba(0,0,0,.6)';ctx.fillRect(x-w/2,ty,w,4);ctx.fillStyle=e.named?'#d080ff':e.champ?'#ff9a2e':'#ffd24a';ctx.fillRect(x-w/2,ty,w*Math.max(0,e.hp/e.maxHp),4);const nb=e.bar>0?5:0;
  if(nb){ctx.fillStyle='rgba(0,0,0,.6)';ctx.fillRect(x-w/2,ty-5,w,4);ctx.fillStyle='#9fe0ff';ctx.fillRect(x-w/2,ty-5,w*e.bar/e.barMax,4);/* v0.10.10 정예 보호막 막대·몸 둘레 막 */
   const pu=.5+.5*Math.sin(S.t*5+e.ph);ctx.strokeStyle='#bfefff';ctx.lineWidth=2;ctx.globalAlpha=.35+.25*pu;ctx.beginPath();for(let k=0;k<=6;k++){const an=k/6*TAU+S.t*.6,rr=r*1.55;const px=x+Math.cos(an)*rr,py=y-H*.45+Math.sin(an)*rr*.9;k?ctx.lineTo(px,py):ctx.moveTo(px,py);}ctx.stroke();ctx.globalAlpha=.08+.06*pu;ctx.fillStyle='#9fe0ff';ctx.fill();ctx.globalAlpha=1;}
  ctx.font=font(700,12);ctx.textAlign='center';ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.8)';ctx.fillStyle=e.named?'#d080ff':e.champ?'#ff9a2e':'#ffd24a';ctx.strokeText(e.name,x,ty-5-nb);ctx.fillText(e.name,x,ty-5-nb);}
}
function drawPlayer(){
 const x=P.x,y=P.y,r=P.r,cls=P.cls;
 if(P.rage>0){ctx.globalAlpha=.22+.12*Math.sin(S.t*20);circle(x,y-26,r+18,'#ff3020');ctx.globalAlpha=1;}
 if(P.hasteT>0){ctx.globalAlpha=.2;circle(x,y,r+8,'#9be38a');ctx.globalAlpha=1;}
 ctx.fillStyle='rgba(0,0,0,.5)';ctx.beginPath();ctx.ellipse(x,y+2,r*1.15,r*.42,0,0,TAU);ctx.fill();
 const blink=P.iframe>0&&P.dashT<=0&&!P.leap&&Math.floor(S.t*20)%2,ak=S.t-P.atkT,mv=Math.atan2(P.dy,P.dx);
 if(P.moving||ak<.34)P.lookA=ak<.34?P.atkA:mv;
 let n,fr,a=P.lookA===undefined?Math.PI/2:P.lookA;
 if(state==='over'&&P.hp<=0){n=cls+'_die';fr=(performance.now()-(P.dieRT||performance.now()))/1000*11;}
 else if(cls==='warrior'&&P.whirling>0){n='warrior_spin';fr=S.t*16%8;}
 else if(cls==='ranger'&&P.dashT>0&&P.dashK==='roll'){n='ranger_roll';fr=(1-P.dashT/.22)*8;a=Math.atan2(P.ddy,P.ddx);}
 else if(ak<.34){n=cls+'_atk';fr=ak/.34*8;}
 else if(P.moving){n=cls+'_run';fr=P._rph%8;}
 else{n=cls+'_idle';fr=S.t*6%6;}
 /* v0.10.29 모션 부드럽게: 달리기 속도에 맞춘 걸음 주기, 프레임 사이 섞어 그리기, 방향(8방향) 바뀔 때 0.12초 겹쳐 전환, 달릴 때 살짝 들썩임·서 있을 때 숨쉬기 */
 {const dtR=Math.min(.1,Math.max(0,S.t-(P._rT??S.t)));P._rT=S.t;P._rph=((P._rph||0)+dtR*13*Math.max(.6,Math.min(1.6,P.stats.speed/CLASSES[cls].speed)))%8;}
 const H0=cls==='warrior'?78:cls==='mage'?62:66,hop=P.hop||0,breathe=n.endsWith('_idle')?1+Math.sin(S.t*2.2)*.012:1,H=H0*breathe,bob=n.endsWith('_run')?Math.abs(Math.sin(P._rph/8*TAU))*2.2:0;
 const d0=atlDir(a);if(P._dir!==undefined&&P._dir!==d0&&!n.endsWith('_die')){P._dirFrom={a:P._lookPrev??a,t:.12};}P._dir=d0;P._lookPrev=a;
 if(Q()>0){ctx.shadowColor='rgba(255,226,190,.55)';ctx.shadowBlur=7;}
 const al0=blink?.45:1,loop=!n.endsWith('_die'),M=ATL_M[n],nf=M?M.f:8,f0=Math.floor(fr),fx=fr-f0;
 const okP=drawAtl(n,loop?f0%nf:f0,a,x,y-hop-bob,H,{alpha:al0,full:1});ctx.shadowBlur=0;ctx.shadowColor='transparent';
 if(okP&&Q()>0){if(loop&&fx>.08)drawAtl(n,(f0+1)%nf,a,x,y-hop-bob,H,{alpha:al0*fx*.7,full:1});
  const DF=P._dirFrom;if(DF&&DF.t>0){DF.t-=1/60;drawAtl(n,loop?f0%nf:f0,DF.a,x,y-hop-bob,H,{alpha:al0*Math.max(0,DF.t/.12)*.8,full:1});}}
 if(!okP)drawSprite(cls,14,P.moving?Math.floor(S.t*9)%4:0,x,y-hop,1.4,Math.cos(a)<0,false,'',blink?.45:1);
}
function drawWeaponsWorld(){
 const st=P.stats;
 for(const id in P.weapons){const w=WEAPONS[id],p=wp(id);
  const ca=st.area*clsA(id);
  if(w.type==='aura'){const R=p.rad*ca,pu=.5+.5*Math.sin(S.t*4);const gr=ctx.createRadialGradient(P.x,P.y,R*.3,P.x,P.y,R);gr.addColorStop(0,'rgba(0,0,0,0)');gr.addColorStop(1,w.col);ctx.globalAlpha=.08+.05*pu;ctx.fillStyle=gr;ctx.beginPath();ctx.arc(P.x,P.y,R,0,TAU);ctx.fill();ctx.globalAlpha=.35;ctx.strokeStyle=w.col;ctx.lineWidth=1.5;ctx.stroke();ctx.globalAlpha=1;}
  else if(w.type==='orbit'){const n=p.n+st.proj,R=p.rad*ca,sc=p.size*ca/24;
   for(let i=0;i<n;i++){const a=(P.ws[id]||0)+i*TAU/n,ax=P.x+Math.cos(a)*R,ay=P.y+Math.sin(a)*R;ctx.save();ctx.translate(ax,ay);
    if(w.icon==='runes'){ctx.globalAlpha=.35;circle(0,0,p.size*ca,w.col);ctx.globalAlpha=1;ctx.rotate(S.t*2);ctx.strokeStyle=w.col;ctx.lineWidth=2.5;ctx.beginPath();for(let k=0;k<6;k++){const b=k*TAU/6;ctx.lineTo(Math.cos(b)*9*sc*1.7,Math.sin(b)*9*sc*1.7);}ctx.closePath();ctx.stroke();}
    else{ctx.rotate(a*3);ctx.scale(sc*1.25,sc*1.25);ctx.fillStyle='#6a4a30';ctx.fillRect(-2,-14,4,28);ctx.fillStyle=w.col;ctx.beginPath();ctx.moveTo(2,-14);ctx.quadraticCurveTo(16,-10,14,4);ctx.lineTo(2,-2);ctx.fill();}
    ctx.restore();}}
 }
 for(const id in P.sum){if(!P.weapons[id])continue;const sz=wp(id).size*st.area*clsA(id);
  for(const s of P.sum[id]){const f=Math.floor(s.ph/1.7)%4,flip=Math.cos(s.fa)<0;shadow(s.x,s.y,sz);
   const lk=wp(id).look,ph=s.ph*1.3;let ok;
   if(id==='valhalla'||lk==='ancient')ok=drawAtl('warrior_run',ph%8,s.fa,s.x,s.y,sz*4.4,{tint:'#ffc040',spec:1,alpha:.7});
   else if(lk==='skel')ok=drawAtl('skel_run',ph%8,s.fa,s.x,s.y,sz*4.6,{tint:'#9fd6ff'});
   else if(id.startsWith('falcon'))ok=drawAtl('bat_run',ph%6,s.fa,s.x,s.y-18,sz*3.6,{tint:'#ffe0a0'});
   else ok=drawAtl('wolf_run',ph%6,s.fa,s.x,s.y,sz*3.4,{tint:'#9fd6ff',spec:1,alpha:.7});
   if(!ok){if(id==='valhalla'||lk==='ancient')drawSprite('warrior',14,f,s.x,s.y,sz/14,flip,false,'gold',.92);else if(lk==='skel')drawSprite('skel',12,f,s.x,s.y,sz/12,flip,false,'',.95);else if(id.startsWith('falcon'))drawSprite('bat',9,Math.floor(s.ph)%4,s.x,s.y-18,sz/9,flip,false,'',.95);else drawSprite('wolf',11,f,s.x,s.y,sz/11,flip,false,'spirit',.85);}}}
}
/* 분위기 입자 */
function betterTick(){const b=$('betterBtn');const B=S&&S.better;if(state!=='play'||!B||S.t-B.t>10||!P.bag.includes(B.it)||!isBetter(B.it)){if(B&&(S.t-B.t>10||!P.bag.includes(B.it)))S.better=null;if(b.classList.contains('show'))b.classList.remove('show');return;}
 const it=B.it,c=RARITY[it.rar].col,left=Math.ceil(10-(S.t-B.t)),key=it.id+'|'+left;if(b.dataset.k!==key){b.dataset.k=key;b.style.borderColor=c;b.innerHTML=`<span style="color:${c}">▲ 더 좋은 장비</span><b style="color:${c}">${esc(it.name)}</b><small>${RARITY[it.rar].name} · 눌러서 장착 (${left})</small><i class="bar" style="width:${left*10}%;background:${c}"></i>`;}
 if(!b.classList.contains('show'))b.classList.add('show');}
$('betterBtn').addEventListener('pointerdown',e=>{e.preventDefault();e.stopPropagation();const B=S&&S.better;if(!B)return;const i=P.bag.indexOf(B.it);S.better=null;$('betterBtn').classList.remove('show');if(i>=0)quickEquip(i);});
function updAmb(dt){
 horrorTick(dt);
 const A=actInfo(),want=A.amb==='fog'?18:A.amb==='sand'?70:A.amb==='snow'?100:80;
 const sx=P.x-S.lpx,sy=P.y-S.lpy;S.lpx=P.x;S.lpy=P.y;
 while(S.amb.length<want){const big=A.amb==='fog'&&S.amb.length<10;S.amb.push({x:rand(0,VW),y:rand(0,VH),vx:A.amb==='sand'?rand(160,320):rand(-12,12),vy:A.amb==='snow'?rand(30,70):A.amb==='ember'?rand(-60,-25):rand(-6,6),r:big?rand(120,220):A.amb==='fog'?rand(1.5,2.5):rand(1,2.5),big,ph:rand(0,TAU)});}
 for(const p of S.amb){p.ph+=dt*2;p.x+=(p.vx+(A.amb==='snow'?Math.sin(p.ph)*15:0))*dt-sx*(p.big?.3:1);p.y+=p.vy*dt-sy*(p.big?.3:1);
  const m=p.big?p.r:10;if(p.x<-m)p.x=VW+m;if(p.x>VW+m)p.x=-m;if(p.y<-m)p.y=VH+m;if(p.y>VH+m)p.y=-m;}
}
function drawAmb(){
 const A=actInfo();
 for(const p of S.amb){
  if(A.amb==='fog'){if(p.big){if(Q()===0)continue;const g=ctx.createRadialGradient(p.x,p.y,0,p.x,p.y,p.r);g.addColorStop(0,'rgba(170,190,160,.09)');g.addColorStop(1,'rgba(170,190,160,0)');ctx.fillStyle=g;ctx.fillRect(p.x-p.r,p.y-p.r,p.r*2,p.r*2);}else{ctx.globalAlpha=.4+.4*Math.sin(p.ph*2);circle(p.x,p.y,p.r,'#c8f080');ctx.globalAlpha=1;}}
  else if(A.amb==='sand'){ctx.strokeStyle='rgba(220,190,140,.28)';ctx.lineWidth=1.2;ctx.beginPath();ctx.moveTo(p.x,p.y);ctx.lineTo(p.x-14,p.y+1);ctx.stroke();}
  else if(A.amb==='snow'){ctx.globalAlpha=.75;circle(p.x,p.y,p.r,'#f4faff');ctx.globalAlpha=1;}
  else{ctx.globalAlpha=.5+.5*Math.sin(p.ph*3);circle(p.x,p.y,p.r,p.ph%2>1?'#ff8a3a':'#ff4020');ctx.globalAlpha=1;}
 }
}

/* ================= 고해상도 2D 스프라이트 (Mixamo 모델을 8방향으로 미리 렌더한 아틀라스) ================= */
const ATL_M={"warrior_run":{"cell":176,"f":8,"fx":88,"fy":132.5,"h":109},"zombie_run":{"cell":136,"f":8,"fx":68,"fy":102.3,"h":68},"skel_run":{"cell":136,"f":8,"fx":68,"fy":102.3,"h":85},"shade_run":{"cell":136,"f":8,"fx":68,"fy":102.3,"h":73},"wolf_run":{"cell":120,"f":6,"fx":60,"fy":93.8,"h":62},"warrior_idle":{"cell":176,"f":6,"fx":88,"fy":132.5,"h":112},"warrior_atk":{"cell":176,"f":8,"fx":88,"fy":132.5,"h":109},"warrior_die":{"cell":176,"f":8,"fx":88,"fy":124.5,"h":86},"warrior_spin":{"cell":176,"f":8,"fx":88,"fy":132.5,"h":107},"ranger_idle":{"cell":176,"f":6,"fx":88,"fy":132.5,"h":96},"ranger_run":{"cell":176,"f":8,"fx":88,"fy":132.5,"h":97},"ranger_atk":{"cell":176,"f":8,"fx":88,"fy":132.5,"h":106},"ranger_die":{"cell":176,"f":8,"fx":88,"fy":124.5,"h":79},"ranger_roll":{"cell":176,"f":8,"fx":88,"fy":132.5,"h":100},"mage_idle":{"cell":176,"f":6,"fx":88,"fy":107,"h":75},"mage_run":{"cell":176,"f":8,"fx":88,"fy":110,"h":86},"mage_atk":{"cell":176,"f":8,"fx":88,"fy":110,"h":94},"mage_die":{"cell":176,"f":8,"fx":88,"fy":108,"h":57},"zgirl_run":{"cell":136,"f":8,"fx":68,"fy":102.3,"h":65},"yaku_run":{"cell":136,"f":8,"fx":68,"fy":102.3,"h":68},"parasite_run":{"cell":136,"f":8,"fx":68,"fy":102.3,"h":70},"hulk_run":{"cell":184,"f":8,"fx":92,"fy":138.5,"h":104},"brute_run":{"cell":184,"f":8,"fx":92,"fy":138.5,"h":101},"mutant_run":{"cell":184,"f":8,"fx":92,"fy":138.5,"h":95},"spider_run":{"cell":120,"f":6,"fx":60,"fy":93.8,"h":83},"bat_run":{"cell":112,"f":6,"fx":56,"fy":87.5,"h":51},"scarab_run":{"cell":96,"f":6,"fx":48,"fy":75,"h":60},"bgrave_run":{"cell":272,"f":8,"fx":136,"fy":204.7,"h":135},"bgrave_atk":{"cell":272,"f":8,"fx":136,"fy":204.7,"h":141},"bdesert_run":{"cell":272,"f":8,"fx":136,"fy":204.7,"h":159},"bdesert_atk":{"cell":272,"f":8,"fx":136,"fy":204.7,"h":161},"bice_run":{"cell":272,"f":8,"fx":136,"fy":204.7,"h":141},"bice_atk":{"cell":272,"f":8,"fx":136,"fy":204.7,"h":144},"babyss_run":{"cell":272,"f":8,"fx":136,"fy":204.7,"h":148},"babyss_atk":{"cell":272,"f":8,"fx":136,"fy":204.7,"h":141}},PROP_M={"grave":{"cell":192,"fx":96,"fy":150,"hw":[[73,123],[76,118],[75,137],[179,192],[179,183],[103,58],[103,63],[128,93],[55,54],[62,69],[60,68],[83,68],[162,120],[46,73],[89,34],[91,129],[99,56],[48,50],[62,88],[104,46],[82,64]]},"desert":{"cell":192,"fx":96,"fy":150,"hw":[[73,123],[76,118],[75,137],[175,85],[175,117],[99,78],[123,79],[128,93],[55,54],[62,69],[60,68],[83,68],[162,120],[46,73],[89,34],[91,129],[99,56],[48,50],[62,88],[104,46],[82,56]]},"ice":{"cell":192,"fx":96,"fy":150,"hw":[[73,123],[76,118],[75,137],[134,89],[153,95],[95,60],[87,48],[128,93],[66,48],[66,48],[60,68],[83,68],[162,120],[46,73],[89,34],[91,129],[99,56],[48,50],[62,88],[104,46],[82,56]]},"abyss":{"cell":192,"fx":96,"fy":150,"hw":[[73,123],[76,118],[75,137],[153,94],[153,94],[112,55],[112,55],[128,93],[43,58],[43,58],[60,68],[83,68],[162,120],[46,73],[89,34],[91,129],[99,56],[48,50],[62,88],[104,46],[82,56]]}};
const ATL={},PROPS={},REFH={};
function atl(n){let a=ATL[n];if(a)return a;const m=ATL_M[n];if(!m)return null;a=ATL[n]={m,img:new Image(),ok:false,v:{}};a.img.onload=()=>{a.ok=true;};a.img.src='spr/'+n+'.webp';return a;}
function propAtl(th){let a=PROPS[th];if(a)return a;a=PROPS[th]={m:PROP_M[th],img:new Image(),ok:false};a.img.onload=()=>{a.ok=true;};a.img.src='spr/props_'+th+'.webp';return a;}
/* 필요한 것만 불러오고(현재 직업·막 몬스터·지형 보스·소품), 나머지는 해제한다 */
function atlKeep(){
 if(!P||!S)return;const A=actInfo(),keep=new Set();
 for(const k in ATL_M)if(k.startsWith(P.cls+'_'))keep.add(k);
 for(const [,t] of A.pool){const sp=ESPR[t];if(sp)keep.add(sp[0]+'_run');}for(const t of heavyPool()){const sp=ESPR[t];if(sp)keep.add(sp[0]+'_run');}
 const bn=BOSS_ATL[A.th];keep.add(bn+'_run');keep.add(bn+'_atk');keep.add('shade_run');/* v0.10.25 NPC 그림 */
 for(const k in ATL)if(!keep.has(k)&&!ATL[k].sticky){try{ATL[k].img.src='';}catch(e){}delete ATL[k];}
 for(const k of keep)atl(k);
 for(const t in PROPS)if(t!==A.th){delete PROPS[t];}propAtl(A.th);
 TVAR.length=0;}
let atlVarAct='';const TVAR=[];
function atlVar(a,key){
 const id=a.m.cell+'|'+a.img.src+'|'+key;let v=TVAR.find(x=>x.id===id);if(v){v.t=performance.now();return v;}
 const k=(a.m.cell>200?.45:.6)*(meta.set.q===0?.8:1),W=Math.round(a.img.naturalWidth*k),H=Math.round(a.img.naturalHeight*k);if(!W||!H)return null;
 const c=document.createElement('canvas');c.width=W;c.height=H;const g=c.getContext('2d');g.drawImage(a.img,0,0,W,H);
 const mul=key[0]==='*',col=mul?key.slice(1):key;
 if(key==='-'){v={id,c,k,t:performance.now()};TVAR.push(v);if(TVAR.length>(meta.set.q===0?24:12)){TVAR.sort((x,y)=>y.t-x.t);const old=TVAR.pop();old.c.width=old.c.height=0;}return v;}
 g.globalCompositeOperation=mul?'multiply':'color';g.globalAlpha=mul?1:.5;g.fillStyle=col;g.fillRect(0,0,W,H);g.globalAlpha=1;g.globalCompositeOperation='destination-in';g.drawImage(a.img,0,0,W,H);
 v={id,c,k,t:performance.now()};TVAR.push(v);
 if(TVAR.length>(meta.set.q===0?24:12)){TVAR.sort((x,y)=>y.t-x.t);const old=TVAR.pop();old.c.width=old.c.height=0;}
 return v;}
function refH(n){let h=REFH[n];if(h)return h;const p=n.slice(0,n.lastIndexOf('_')),r=ATL_M[p+'_idle']||ATL_M[p+'_run']||ATL_M[n];return REFH[n]=r.h;}
const atlDir=a=>((Math.round(a/(Math.PI/4))%8)+8)%8;
/* 아틀라스 한 칸 그리기: 발 위치(x,y)에 높이 H 픽셀로 */
function drawAtl(n,fr,ang,x,y,H,o){
 const a=atl(n);if(!a||!a.ok)return false;o=o||{};
 const m=a.m,c=m.cell,s=H/refH(n),f=Math.max(0,Math.min(m.f-1,Math.floor(fr))),d=atlDir(ang),tv=o.tint?atlVar(a,o.tint):null,src=tv?tv.c:a.img,q=tv?tv.k:1,sc=c*q,w=c*s,dx=x-m.fx*s,dy=y-m.fy*s,ga=ctx.globalAlpha;
 if(o.alpha!=null)ctx.globalAlpha=ga*o.alpha;
 ctx.drawImage(src,f*sc,d*sc,sc,sc,dx,dy,w,w);
 if(o.spec){ctx.globalCompositeOperation='lighter';ctx.globalAlpha=ga*.4;ctx.drawImage(src,f*sc,d*sc,sc,sc,dx,dy,w,w);}
 if(o.flash){ctx.globalCompositeOperation='lighter';ctx.globalAlpha=ga*.8;ctx.drawImage(src,f*sc,d*sc,sc,sc,dx,dy,w,w);}
 ctx.globalCompositeOperation='source-over';ctx.globalAlpha=ga;return true;}
/* 소품 아틀라스: 0~2 바위, 3~4 큰 장식, 5~6 비석·기둥, 7 화로, 8~9 항아리, 10 상자, 11 열린 상자, 12 성소 */
function drawProp(th,i,x,y,H,flip,byW){
 const a=propAtl(th);if(!a.ok)return false;const m=a.m,c=m.cell,hw=m.hw[i],s=H/((byW?hw[1]:hw[0])||1),w=c*s;
 ctx.save();ctx.translate(x,y);if(flip)ctx.scale(-1,1);ctx.drawImage(a.img,i*c,0,c,c,-m.fx*s,-m.fy*s,w,w);ctx.restore();return true;}
/* 몬스터 종류 → [아틀라스, 색조('*'는 곱하기), 반투명 영체] */
const ESPR_ADD={bonearcher:['skel','#c8b890'],gravecaster:['shade','#70b050'],bogspitter:['spider','#5a8a30'],sandslinger:['skel','#c8a060'],scarabpriest:['shade','#30b0a0'],frostarcher:['skel','#90c8ff'],iceshaman:['shade','#70b0ff'],hellcaster:['shade','#c02818'],emberimp:['parasite','#ff9040']};
/* v0.9.80 골렘류(돌 골렘·바위 거인·용암 골렘·나무정령) 체력 약 -35% · 거대 몬스터: 막 테마별 6종, 스테이지마다 1~3마리. 느리지만 크고 단단하며, 발밑 예고 후 내려찍기 */
Object.assign(ETYPES,{
 h_grave:{n:'무덤 거한',r:32,hp:250,spd:42,dmg:26,xp:30,col:'#7a8a6a',armor:.75,kbRes:.08,heavy:1,th:'grave'},
 h_bone:{n:'뼈 거수',r:30,hp:230,spd:48,dmg:24,xp:28,col:'#d8d0b0',armor:.8,kbRes:.1,heavy:1,charge:1,th:'grave'},
 h_sand:{n:'모래 거상',r:34,hp:275,spd:38,dmg:28,xp:32,col:'#c0a060',armor:.7,kbRes:.06,heavy:1,quake:1,th:'desert'},
 h_frost:{n:'서리 거인',r:33,hp:265,spd:40,dmg:27,xp:30,col:'#a0c8ff',armor:.75,kbRes:.08,heavy:1,trail:'frost',th:'ice'},
 h_infernal:{n:'지옥 파괴자',r:33,hp:260,spd:44,dmg:28,xp:30,col:'#c03020',armor:.75,kbRes:.08,heavy:1,trail:'fire',th:'abyss'},
 h_bog:{n:'늪 거수',r:31,hp:240,spd:44,dmg:25,xp:28,col:'#5a7a3a',armor:.8,kbRes:.1,heavy:1,trail:'poison',summon:'plaguerat',th:'grave'}
});
const HEAVY_N=BALANCE.HEAVY_N;/* 스테이지별 거대 몬스터 수(1막 1스테이지는 0) */
const heavyPool=()=>{const th=actInfo().th,L=Object.keys(ETYPES).filter(k=>ETYPES[k].heavy&&ETYPES[k].th===th);return L.length?L:['h_grave','h_bone'];};
function spawnHeavy(){const t=pick(heavyPool());const before=S.enemies.length;spawnEnemy(t,false);const e=S.enemies[before];if(e){e.heavyE=1;toast(`<b style="color:#ff9a4a">거대 몬스터 · ${ETYPES[t].n}</b> 출현`);}}
const ESPR={zombie:['zombie'],skel:['skel'],bat:['bat'],wolf:['wolf','*#8c8078'],shaman:['shade','#c94f9a'],archer:['skel','#b8a070'],imp:['parasite','#ff6a2a'],spider:['spider'],spiderling:['spider','#8a6a50'],bomber:['yaku','#9aaa40'],ghost:['shade','#a8c8e8',1],scarab:['scarab'],shield:['skel','#8a95a8'],brute:['brute'],golem:['hulk','#8a8478'],lich:['shade','#7a5ab0'],
 bog:['yaku','#3f7a2a'],plaguerat:['scarab','#7a5a3a'],treant:['hulk','#3a5a1a'],wraith:['shade','#6a3aa0',1],cultist:['shade','#b01818'],bonelord:['skel','#c8a040'],mummy:['zgirl','#d8c8a0'],scorpion:['spider','#d07020'],jackal:['wolf','*#6a5030'],sandmage:['shade','#d0a020'],stonegiant:['hulk','#a09070'],
 frostwolf:['wolf','#a0d0ff'],icewraith:['shade','#40b0ff',1],yeti:['brute','#e8f2ff'],draugr:['yaku','#4a7090'],stormcaller:['shade','#4080ff'],hellhound:['wolf','#d03010'],demon:['parasite','#b01020'],fireelem:['shade','#ff6a10',1],witch:['shade','#7020b0'],lavagolem:['hulk','#e04010'],hellknight:['mutant','#901818']};
Object.assign(ESPR,{h_grave:['hulk','#7a8a6a'],h_bone:['brute','#d8d0b0'],h_sand:['hulk','#c0a060'],h_frost:['hulk','#a0c8ff'],h_infernal:['mutant','#c03020'],h_bog:['mutant','#5a7a3a']});
Object.assign(ESPR,ESPR_ADD);
Object.assign(ESPR,{leap_grave:['zombie','#7a2a2a'],leap_desert:['spider','#c09050'],leap_ice:['wolf','#a0c0e0'],leap_abyss:['mutant','#a02040'],fly_grave:['bat','#3a3040'],fly_desert:['bat','#d8b030'],fly_ice:['bat','#90d0ff'],fly_abyss:['bat','#c03050']});/* v0.10.21 */
const EHK={zombie:4.7,skel:4.7,shade:4.8,yaku:4.7,zgirl:4.7,parasite:4.5,brute:3.8,hulk:3.7,mutant:4.3,wolf:3.9,spider:3.3,bat:4.2,scarab:3.8};
const BOSS_ATL={grave:'bgrave',desert:'bdesert',ice:'bice',abyss:'babyss'};
const HXC={};
function hx(c){if(!c||c[0]!=='#')return [255,160,80];let v=HXC[c];if(v)return v;const h=c.replace('#','');v=HXC[c]=h.length===3?[...h].map(k=>parseInt(k+k,16)):[0,2,4].map(i=>parseInt(h.slice(i,i+2),16));return v;}

/* ================= 공포 연출: 빛 지도·핏자국·번개·심장 박동·필름 노이즈 ================= */
const AMB_L={grave:[118,124,140],desert:[168,150,132],ice:[128,140,168],abyss:[138,96,116]};
const BRI=[{n:'어둡게',a:-38,t:.9},{n:'보통',a:0,t:1},{n:'밝게',a:42,t:1.2}];
let LC=null,LG=null,GRAIN=null;
const TORCH=()=>Math.pow(1/ZOOM,.7)*(1-(S.campK||0)*.18)*(BRI[meta.set.bri].t*420+Math.min(60,(P.stats.magnet||130)*.08))*(P.hp/P.stats.maxHp<.3?.85:1);
function lightPass(ox,oy,vis){
 const QL=Q(),q=QL===0?.25:QL===1?.35:.5,w=Math.ceil(VW*q),h=Math.ceil(VH*q);
 if(!LC||LC.width!==w||LC.height!==h){LC=document.createElement('canvas');LC.width=w;LC.height=h;LG=LC.getContext('2d');}
 const A=actInfo(),am=AMB_L[A.th]||AMB_L.grave,lt=Math.max(0,S.lit||0),dk=(A.dark-.55)*25-BRI[meta.set.bri].a-(ZOOM<1?16:0);
 const mix=(v,t)=>Math.round(Math.max(0,v-dk)*(1-lt)+t*lt);
 LG.setTransform(1,0,0,1,0,0);LG.globalCompositeOperation='source-over';LG.fillStyle=`rgb(${mix(am[0],200)},${mix(am[1],210)},${mix(am[2],240)})`;LG.fillRect(0,0,w,h);
 LG.setTransform(q,0,0,q,-ox*q,-oy*q);LG.globalCompositeOperation='lighter';
 const L=(x,y,R,c,i)=>{if(!(R>0)||!Number.isFinite(x+y))return;if(x<ox-R||y<oy-R||x>ox+VW+R||y>oy+VH+R)return;const g=LG.createRadialGradient(x,y,0,x,y,R);g.addColorStop(0,`rgba(${c[0]},${c[1]},${c[2]},${i})`);g.addColorStop(.42,`rgba(${c[0]},${c[1]},${c[2]},${i*.5})`);g.addColorStop(1,`rgba(${c[0]},${c[1]},${c[2]},0)`);LG.fillStyle=g;LG.fillRect(x-R,y-R,R*2,R*2);};
 const fl=1+Math.sin(S.t*11)*.035+Math.sin(S.t*27.3)*.02+(Math.random()-.5)*.03;
 L(P.x,P.y-24,TORCH()*fl,[255,196,132],1);L(P.x,P.y-24,160*fl,[255,220,170],.7);
 for(const c of vis){for(const o of c.obs)if(o.t==='brazier')L(o.x,o.y-30,220*(1+Math.sin(S.t*9+o.v*20)*.06),[255,130,50],.95);
  if(c.deco)for(const o of c.deco)if(o.k===17)L(o.x,o.y-10,110*(1+Math.sin(S.t*13+o.v*9)*.08),[255,170,80],.6);
  for(const o of c.objs){if(o.done)continue;if(o.t==='shrine')L(o.x,o.y-70,150,hx(SHRINES[o.kind].col),.7);else if(o.t==='altar')L(o.x,o.y-70,170,[176,122,255],.8);else if(o.t==='chest')L(o.x,o.y-10,90,[255,200,80],.45);}
  if(A.th==='abyss')for(const hz of c.haz)L(hz.x,hz.y,hz.r*1.9,[255,90,30],.6);}
 if(S.portal)L(S.portal.x,S.portal.y,300,[110,160,255],1);
 if(S.boss&&!S.boss.dead)L(S.boss.x,S.boss.y-40,200,hx(S.boss.color),.45);
 if(QL===0){ctx.save();ctx.setTransform(1,0,0,1,0,0);const d0=cv.width/VW;ctx.scale(d0,d0);ctx.globalCompositeOperation='multiply';ctx.drawImage(LC,0,0,VW,VH);ctx.restore();return;}
 let n=QL===1?45:0;for(const p of S.proj){if(n++>70)break;if(p.k==='shot'&&(p.look==='arrow'||p.look==='bolt'||p.look==='dagger'))continue;L(p.x,p.y,p.lob?60:80,hx(p.col||'#ffa040'),.45);}
 n=0;for(const b of S.eproj){if(n++>80)break;L(b.x,b.y,60,hx(b.color||'#ff4040'),.55);}
 for(const b of S.beams)L(b.x+Math.cos(b.a)*b.len/2,b.y+Math.sin(b.a)*b.len/2,b.len*.6,hx(b.col),.4);
 for(const f of S.fx){const k=Math.max(0,Math.min(1,f.life/f.max));if(f.k==='boom')L(f.x,f.y,f.R*2.3,hx(f.color&&f.color[0]==='#'?f.color:'#ff9040'),.9*k);else if(f.k==='smite'||f.k==='bolt')L(f.x,f.y,160,[190,210,255],.7*k);}
 for(const s of S.estrikes)L(s.x,s.y,s.R*1.1,[255,60,30],s.mob?.08:.18);
 for(const q2 of S.pools)L(q2.x,q2.y,q2.r*1.3,hx(q2.col&&q2.col[0]==='#'?q2.col:'#80a0ff'),.3);
 for(const g of S.pick)if(g.k==='item')L(g.x,g.y,70,hx(RARITY[g.it.rar].col),.35);
 ctx.save();ctx.setTransform(1,0,0,1,0,0);const d=cv.width/VW;ctx.scale(d,d);ctx.globalCompositeOperation='multiply';ctx.drawImage(LC,0,0,VW,VH);ctx.restore();
}
/* v0.10.55 효과 투명도(설정 30~100%): efa(1)~efa(0) 구간의 globalAlpha에만 배율을 곱함 — 적 공격 예고·투사체·HUD는 그대로 */
let EFA=1;const _GA=typeof CanvasRenderingContext2D!=='undefined'&&Object.getOwnPropertyDescriptor(CanvasRenderingContext2D.prototype,'globalAlpha');
if(_GA&&ctx instanceof CanvasRenderingContext2D)Object.defineProperty(ctx,'globalAlpha',{get(){return _GA.get.call(this)/EFA;},set(v){_GA.set.call(this,Math.min(1,v)*EFA);},configurable:true});
function efa(on){if(!_GA)return;const v=on?Math.max(.3,Math.min(1,(meta.set.efa||100)/100)):1;if(v===EFA)return;const a=ctx.globalAlpha;EFA=v;ctx.globalAlpha=a;}
/* v0.10.53 바닥 그을음(피 자국 대체, 아트 규칙 0-2) + 원소별 처치 연출(타격감 규칙 5장).
   연출 전용 난수 VR을 써서 게임 난수(Math.random)를 건드리지 않음 → 같은 시드 봇 결과가 연출 때문에 바뀌지 않음 */
const VR=rng32(0x5eed1),DFX=BALANCE.DFX;
const DFX_EL={fire:'ember',ice:'ice',light:'light',holy:'holy',arcane:'stone',phys:'ash',blood:'ash',poison:'smoke',dark:'smoke'};
const DFX_SMK={poison:['#2f4a1c','#7aa838'],dark:['#24152e','#8a48b0'],ghost:['#1c2a38','#9fd6ff']};
function addScorch(x,y,r,big){const B=S.scorch||(S.scorch=[]);while(B.length&&S.t-B[0].t>DFX.scorch)B.shift();B.push({x:x+(VR()-.5)*8,y:y+(VR()-.5)*6,r:r*(big?2:.8+VR()*.4),a:VR()*TAU,t:S.t,s:(VR()*1e9)|0});if(B.length>(Q()===0?50:160))B.shift();}
function drawScorch(inV){const B=S.scorch;if(!B)return;const lo=Q()===0,F=DFX.scorch;
 for(const b of B){if(!inV(b.x,b.y,60))continue;const age=S.t-b.t,al=Math.max(0,.6*(1-age/F));if(al<=0)continue;const R=rng32(b.s);ctx.globalAlpha=al;ctx.fillStyle='#0c0907';
  ctx.beginPath();ctx.ellipse(b.x,b.y,b.r,b.r*.5,b.a,0,TAU);ctx.fill();
  if(!lo){ctx.fillStyle='#2c2622';for(let i=0;i<6;i++){const a=R()*TAU,d=b.r*(.5+R()*.9);ctx.fillRect(b.x+Math.cos(a)*d-1,b.y+Math.sin(a)*d*.5-1,2+R()*2,2);}
   if(age<1.5){ctx.globalAlpha=(1-age/1.5)*.8;ctx.fillStyle='#ff7a30';for(let i=0;i<3;i++){const a=R()*TAU,d=b.r*R()*.7;ctx.fillRect(b.x+Math.cos(a)*d-1,b.y+Math.sin(a)*d*.5-1,2,2);}}}}
 ctx.globalAlpha=1;}
function addDfx(e,el){const L=S.dfx||(S.dfx=[]);const ghost=(ETYPES[e.type]||{}).ghost,lv=e.boss?2:e.elite?1:0;let t=ghost?'smoke':DFX_EL[el]||'ash',n=DFX.n[lv];if(Q()===0)n=Math.ceil(n/2);
 const over=(S.dfxN||0)>=DFX.cap;if(over){if(S.dfxN>=DFX.cap*2)return;t='ash';n=3;}/* 상한을 넘으면 짧은 기본형 '재' */
 const H=e._H||e.r*3,d=over?.22:DFX.dur[t];S.dfxN=(S.dfxN||0)+1;
 L.push({t,x:e.x,y:e.y,r:e.r,H,life:d,max:d,n,s:(VR()*1e9)|0,c:ghost?'ghost':el==='poison'?'poison':'dark'});
 if(Q()>0&&!e.boss&&(S.dfxS||0)<DFX.shard.cap){S.dfxS=(S.dfxS||0)+1;L.push({t:'shard',x:e.x,y:e.y-H*.5,life:DFX.shard.t,max:DFX.shard.t,s:(VR()*1e9)|0});}}/* 룬 빛 조각 — 플레이어에게 빨려 들어감(연출만) */
function drawDfx(inV){const L=S.dfx;if(!L||!L.length)return;const fl=meta.set.fls;
 for(const f of L){if(f.t!=='shard'&&!inV(f.x,f.y,140))continue;const k=Math.max(0,Math.min(1,f.life/f.max)),u=1-k,age=f.max-f.life,R=rng32(f.s),cy=f.y-(f.H||0)*.45,gy=i=>f.y+3+(i%5)*2;
  if(f.t==='ember'){ctx.globalCompositeOperation='lighter';
   if(u<.35){ctx.globalAlpha=(1-u/.35)*.5;ctx.fillStyle='#ff8a30';ctx.beginPath();ctx.ellipse(f.x,cy,f.r*(1+u),f.H*.45*(1-u*.6),0,0,TAU);ctx.fill();ctx.globalAlpha*=.8;ctx.fillStyle='#ffe0a0';ctx.beginPath();ctx.ellipse(f.x,cy,f.r*.45,f.H*.2,0,0,TAU);ctx.fill();}
   for(let i=0;i<f.n;i++){const ox=(R()-.5)*f.r*1.6,oy=-R()*f.H*.9,vx=(R()-.5)*60,vy=-35-R()*80,sz=1.5+R()*2.5;ctx.globalAlpha=k;ctx.fillStyle=u<.3?'#ffe6a0':u<.65?'#ffa040':'#c0401a';ctx.fillRect(f.x+ox+vx*age-sz/2,f.y+oy+vy*age+30*age*age-sz/2,sz,sz);}
   ctx.globalCompositeOperation='source-over';}
  else if(f.t==='ice'){if(u<.2){ctx.globalAlpha=(1-u/.2)*(fl?.6:.25);ctx.fillStyle='#e8f8ff';ctx.beginPath();ctx.ellipse(f.x,cy,f.r*1.05,f.H*.5,0,0,TAU);ctx.fill();}
   for(let i=0;i<f.n;i++){const a=R()*TAU,sp=60+R()*130,sz=3+R()*f.r*.35,rot=R()*TAU+age*(R()-.5)*16;const x=f.x+Math.cos(a)*sp*age,y=Math.min(gy(i),cy+Math.sin(a)*sp*age*.7+300*age*age);
    ctx.globalAlpha=Math.min(1,k*1.6);ctx.save();ctx.translate(x,y);ctx.rotate(rot);ctx.fillStyle=i%3?'#8fd0ff':'#effaff';ctx.beginPath();ctx.moveTo(0,-sz);ctx.lineTo(sz*.42,sz*.5);ctx.lineTo(-sz*.42,sz*.5);ctx.closePath();ctx.fill();ctx.restore();}}
  else if(f.t==='light'||f.t==='holy'){const c1=f.t==='holy'?'#ffe9a0':'#fff8d0',c2=f.t==='holy'?'#ffc040':'#ffe34d';ctx.globalCompositeOperation='lighter';
   const k2=k*k*k;ctx.globalAlpha=k2*(fl?.4:.15);ctx.fillStyle=c2;ctx.beginPath();ctx.arc(f.x,cy,f.r*(1.6+u),0,TAU);ctx.fill();ctx.globalAlpha=k2*(fl?.7:.25);ctx.fillStyle=c1;ctx.beginPath();ctx.arc(f.x,cy,f.r*.9*k,0,TAU);ctx.fill();
   ctx.strokeStyle=c2;ctx.lineWidth=2;ctx.globalAlpha=k;ctx.beginPath();const m=Math.max(5,f.n*.7|0);for(let i=0;i<m;i++){const a=R()*TAU,d0=f.r*(.4+u*1.8),d1=d0+6+R()*f.r*1.3*k;ctx.moveTo(f.x+Math.cos(a)*d0,cy+Math.sin(a)*d0*.8);ctx.lineTo(f.x+Math.cos(a)*d1,cy+Math.sin(a)*d1*.8);}ctx.stroke();
   ctx.globalCompositeOperation='source-over';}
  else if(f.t==='stone'){if(u<.45){const a=1-u/.45;ctx.globalAlpha=.7*a+.15;ctx.fillStyle='#57515f';ctx.beginPath();ctx.ellipse(f.x,cy,f.r*.95,f.H*.48,0,0,TAU);ctx.fill();
    ctx.strokeStyle='#c8a0ff';ctx.lineWidth=1.5;ctx.globalAlpha=Math.min(1,u/.15);ctx.beginPath();for(let i=0;i<4;i++){let x=f.x+(R()-.5)*f.r*.5,y=cy-f.H*.42;ctx.moveTo(x,y);for(let j=0;j<3;j++){x+=(R()-.5)*f.r*.7;y+=f.H*.28;ctx.lineTo(x,y);}}ctx.stroke();}
   else{const t2=(u-.45)*f.max;for(let i=0;i<f.n;i++){const ox=(R()-.5)*f.r*1.4,oy=(R()-.5)*f.H*.8,vx=(R()-.5)*100,vy=-50-R()*60,sz=3+R()*f.r*.3;ctx.globalAlpha=Math.min(1,k*2.2);ctx.fillStyle=i%2?'#6a6478':'#48424f';ctx.fillRect(f.x+ox+vx*t2-sz/2,Math.min(gy(i),cy+oy+vy*t2+520*t2*t2)-sz/2,sz,sz*.8);}}}
  else if(f.t==='smoke'){const C=DFX_SMK[f.c]||DFX_SMK.dark;for(let i=0;i<f.n;i++){const ox=(R()-.5)*f.r*1.4,oy=(R()-.5)*f.H*.7,vx=(R()-.5)*34,vy=-20-R()*34,rr=f.r*(.3+R()*.3)*(1+u*1.5);ctx.globalAlpha=k*.45;ctx.fillStyle=i%3?C[0]:C[1];ctx.beginPath();ctx.arc(f.x+ox+vx*age,cy+oy+vy*age,rr,0,TAU);ctx.fill();}}
  else if(f.t==='ash'){if(u<.3){ctx.globalAlpha=(1-u/.3)*.6;ctx.fillStyle='#625a54';ctx.beginPath();ctx.ellipse(f.x,cy,f.r*.9,f.H*.45,0,0,TAU);ctx.fill();}
   for(let i=0;i<f.n;i++){const ox=(R()-.5)*f.r*1.5,oy=(R()-.5)*f.H*.8,vx=(R()-.5)*60+20,vy=-15-R()*40,sz=2+R()*3;ctx.globalAlpha=Math.min(1,k*1.4);ctx.fillStyle=i%3?'#a39a92':'#5c5550';ctx.fillRect(f.x+ox+vx*age-sz/2,cy+oy+vy*age-sz/2,sz,sz);}}
  else if(f.t==='shard'){const e2=u*u*(3-2*u),tx=P.x,ty=P.y-28,mx=(f.x+tx)/2,my=(f.y+ty)/2,dx=tx-f.x,dy=ty-f.y,dl=Math.hypot(dx,dy)||1,bend=(R()-.5)*1.2*Math.min(dl,240),cx2=mx-dy/dl*bend,cy2=my+dx/dl*bend-40;
   const q=1-e2,x=q*q*f.x+2*q*e2*cx2+e2*e2*tx,y=q*q*f.y+2*q*e2*cy2+e2*e2*ty,sz=3.2*(1-u*.4);ctx.globalCompositeOperation='lighter';ctx.globalAlpha=.85;ctx.fillStyle='#ffd060';ctx.beginPath();ctx.moveTo(x,y-sz*1.4);ctx.lineTo(x+sz,y);ctx.lineTo(x,y+sz*1.4);ctx.lineTo(x-sz,y);ctx.closePath();ctx.fill();ctx.globalAlpha=.9;ctx.fillStyle='#fff6d0';ctx.fillRect(x-1,y-1,2,2);ctx.globalCompositeOperation='source-over';}}
 ctx.globalAlpha=1;}
/* 어둠 속에서 빛나는 눈 */
function drawEyes(){
 if(Q()===0)return;const R2=(TORCH()*.55)**2;let n=PERF.low||Q()===1?140:0;ctx.globalCompositeOperation='lighter';
 for(const e of S.enemies){if(e.dead||!e._H)continue;const dx=e.x-P.x,dy=e.y-P.y;if(dx*dx+dy*dy<R2||Math.abs(dx)>VW/2+40||Math.abs(dy)>VH/2+60)continue;if(Math.sin(e.fa)<-.35)continue;if(++n>260)break;
  const T=ESPR[e.type],c=e.boss?'#ff3020':T&&T[0]==='shade'?'#c070ff':T&&(T[0]==='wolf'||T[0]==='spider')?'#ffb020':'#ff2a1a',hy=e.y-e._H*(T&&(T[0]==='wolf'||T[0]==='spider'||T[0]==='scarab')?.55:.86),sx=Math.cos(e.fa)*e.r*.22,sp=Math.max(1.6,e.r*.13),bl=(Math.sin(e.ph*.37+e.x)>.96)?.2:1;
  ctx.globalAlpha=.22*bl;circle(e.x+sx,hy,sp*1.7,c);ctx.globalAlpha=.95*bl;ctx.fillStyle=c;ctx.fillRect(e.x+sx-sp*1.6,hy-1,sp*1.1,2);ctx.fillRect(e.x+sx+sp*.5,hy-1,sp*1.1,2);}
 ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';}
function drawGrain(){
 if(PERF.low||Q()<2)return;
 if(!GRAIN){const c=document.createElement('canvas');c.width=c.height=192;const g=c.getContext('2d'),im=g.createImageData(192,192);for(let i=0;i<im.data.length;i+=4){const v=Math.random()*255;im.data[i]=im.data[i+1]=im.data[i+2]=v;im.data[i+3]=Math.random()<.5?28:0;}g.putImageData(im,0,0);GRAIN=ctx.createPattern(c,'repeat');}
 ctx.save();ctx.globalAlpha=.32;ctx.globalCompositeOperation='overlay';ctx.translate(-Math.random()*192,-Math.random()*192);ctx.fillStyle=GRAIN;ctx.fillRect(0,0,VW+192,VH+192);ctx.restore();}
function horrorTick(dt){
 const A=actInfo();
 S.lit=Math.max(0,(S.lit||0)-dt*3.2);
 if(S.litT===undefined)S.litT=rand(10,25);
 S.litT-=dt;if(S.litT<=0){S.litT=A.th==='desert'?rand(40,80):rand(14,34);S.lit=meta.set.fls?1:0;S.lit2=meta.set.fls?.18:0;S.thunder=rand(.5,1.4);}
 if(S.lit2>0){S.lit2-=dt;if(S.lit2<=0)S.lit=.8;}
 if(S.thunder>0){S.thunder-=dt;if(S.thunder<=0)SFX('thunder');}
 const hpk=P.hp/P.stats.maxHp,low=hpk<.3&&P.hp>0,HD=BALANCE.HITDIR,lv=hpk<HD.low[1]?2:hpk<HD.low[0]?1:0;if(lv>(S.hbLv||0)&&P.hp>0){S.hbBig=S.t;S.hbT=0;}S.hbLv=lv;/* v0.10.54 25%·10%를 내려가는 순간 한 번 강하게 */S.hbT=(S.hbT||0)-dt;if(low&&S.hbT<=0){S.hbT=lv===2?HD.hbFast:.86;S.hbP=S.t;SFX('heart');}
 S.whT=(S.whT===undefined?rand(20,40):S.whT)-dt;if(S.whT<=0){S.whT=rand(25,55);SFX('whisper');}
}

/* 타격 이펙트 (pixelfx의 방향성 십자 섬광·치명타 별 터짐 기법을 고해상도로 옮김) */
function hitRay(L,w){ctx.beginPath();ctx.moveTo(0,-w);ctx.quadraticCurveTo(L*.35,-w*.45,L,0);ctx.quadraticCurveTo(L*.35,w*.45,0,w);ctx.closePath();ctx.fill();}
function hitSpark(f,k){const u=1-k,g=f.s*(u<.25?.6+u/.25*.5:1.1-(u-.25)*.4);
 ctx.save();ctx.translate(f.x,f.y);ctx.rotate(f.a);ctx.globalCompositeOperation='lighter';
 ctx.globalAlpha=k*.85;ctx.fillStyle=u<.35?'#fff6d0':'#ffb040';
 hitRay(34*g,3.2*g);ctx.rotate(Math.PI);hitRay(10*g,3*g);ctx.rotate(Math.PI/2);hitRay(17*g,3.4*g);ctx.rotate(Math.PI);hitRay(12*g,3*g);
 ctx.rotate(-Math.PI/2);ctx.globalAlpha=k;ctx.fillStyle='#fff';ctx.beginPath();const r=4.2*g;ctx.moveTo(r,0);ctx.lineTo(0,r);ctx.lineTo(-r,0);ctx.lineTo(0,-r);ctx.fill();
 ctx.restore();ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';}
function critBurst(f,k){const u=1-k,o=u<.18?u/.18*1.3:1.3-Math.min(.3,(u-.18)*1.2),R=26*f.s*o;
 ctx.save();ctx.translate(f.x,f.y);ctx.rotate(f.a);ctx.globalCompositeOperation='lighter';
 ctx.globalAlpha=k;ctx.fillStyle=u<.2?'#ffffff':'#ffd23a';ctx.beginPath();for(let i=0;i<20;i++){const a=i*TAU/20,rr=i%2?R*.38:R*(i%4?.8:1.15);ctx.lineTo(Math.cos(a)*rr,Math.sin(a)*rr);}ctx.closePath();ctx.fill();
 ctx.fillStyle='#fff';ctx.beginPath();ctx.arc(0,0,R*.28,0,TAU);ctx.fill();
 ctx.strokeStyle='#ff9a2e';ctx.lineWidth=3*k;const rr=R*(1.1+u*1.2);for(let i=0;i<6;i++){const a=i*TAU/6+u;ctx.beginPath();ctx.arc(0,0,rr,a,a+.6);ctx.stroke();}
 ctx.restore();ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';}
/* ================= 메인 렌더 ================= */
/* 바닥 캐시: 보이는 청크들을 화면+여백 크기 한 장으로 합쳐 두고, 많이 움직였을 때만 다시 만든다(그리기 호출 8~12회 → 1회) */
const GC={x:0,y:0,w:0,h:0,key:'',m:220};let GCV=null,GCX=null;
function groundCache(ox,oy,vis,A){
 if(meta.set.q===2)return false;
 const s=Math.min(1.5,cv.width/VW),m=GC.m,w=VW+m*2,h=VH+m*2,key=S.act+'|'+VW+'|'+VH+'|'+s;
 if(!GCV){GCV=document.createElement('canvas');GCX=GCV.getContext('2d');}
 if(GC.S!==S||GC.ch!==chunks){GC.S=S;GC.ch=chunks;GC.key='';}
 if(key===GC.key&&ox>=GC.x&&oy>=GC.y&&ox+VW<=GC.x+GC.w&&oy+VH<=GC.y+GC.h)return true;
 GC.key=key;GC.x=ox-m;GC.y=oy-m;GC.w=w;GC.h=h;GCV.width=Math.ceil(w*s);GCV.height=Math.ceil(h*s);
 GCX.setTransform(s,0,0,s,-GC.x*s,-GC.y*s);GCX.fillStyle=rgba(A.g);GCX.fillRect(GC.x,GC.y,w,h);
 const cx0=Math.floor(GC.x/CH),cy0=Math.floor(GC.y/CH),cx1=Math.floor((GC.x+w)/CH),cy1=Math.floor((GC.y+h)/CH);
 for(let cy=cy0;cy<=cy1;cy++)for(let cx=cx0;cx<=cx1;cx++){const c=getChunk(cx,cy);GCX.drawImage(chunkCanvas(c),cx*CH,cy*CH);}
 return true;}
function render(){efa(0);
 const A=actInfo(),sh=Math.min(10,(S.shake||0)*BALANCE.FXSET.shk[meta.set.shk|0]),ox=P.x-VW/2+(VR()-.5)*2*sh,oy=P.y-VH/2+(VR()-.5)*2*sh;/* v0.10.55 흔들림 3단계(기본 끄기 — 그동안 화면에 흔들림이 적용되지 않았음) */
 ctx.fillStyle=rgba(A.g);ctx.fillRect(0,0,VW,VH);
 const vis=visChunks(60);
 if(groundCache(ox,oy,vis,A))ctx.drawImage(GCV,GC.x-ox,GC.y-oy,GC.w,GC.h);
 else for(const c of vis)ctx.drawImage(chunkCanvas(c),c.cx*CH-ox,c.cy*CH-oy);
 ctx.save();ctx.translate(-ox,-oy);
 const inV=(x,y,m)=>x>ox-m&&x<ox+VW+m&&y>oy-m&&y<oy+VH+m;
 if(A.th==='abyss'){ctx.globalCompositeOperation='lighter';for(const c of vis)for(const h of c.haz){const pu=.12+.08*Math.sin(S.t*2+h.ph);const g=ctx.createRadialGradient(h.x,h.y,0,h.x,h.y,h.r*1.6);g.addColorStop(0,`rgba(255,110,30,${pu})`);g.addColorStop(1,'rgba(255,80,20,0)');ctx.fillStyle=g;ctx.fillRect(h.x-h.r*1.6,h.y-h.r*1.6,h.r*3.2,h.r*3.2);}ctx.globalCompositeOperation='source-over';}
 drawScorch(inV);
 for(const q of S.traps){ctx.globalAlpha=q.arm>0?.5:1;circle(q.x,q.y,11,'#3a2a1a');ctx.strokeStyle=q.col;ctx.lineWidth=2;ctx.beginPath();for(let i=0;i<8;i++){const a=i*TAU/8;ctx.moveTo(q.x+Math.cos(a)*6,q.y+Math.sin(a)*6);ctx.lineTo(q.x+Math.cos(a)*13,q.y+Math.sin(a)*13);}ctx.stroke();circle(q.x,q.y,3.5,Math.sin(q.ph*2)>0?'#ff4020':'#802010');ctx.globalAlpha=1;}
 for(const q of S.turrets){shadow(q.x,q.y,14);circle(q.x,q.y,14,'#5a2a1a');for(let h=0;h<q.heads;h++){const a=q.fa+(h-(q.heads-1)/2)*.5,hx=q.x+Math.cos(a)*10,hy=q.y-14+Math.sin(a)*6;ctx.strokeStyle='#a04020';ctx.lineWidth=6;ctx.beginPath();ctx.moveTo(q.x,q.y-4);ctx.lineTo(hx,hy);ctx.stroke();circle(hx,hy,6,'#d05a2a');circle(hx+Math.cos(a)*3,hy-1,1.6,'#ffe040');}ctx.globalAlpha=Math.min(1,q.life);ctx.fillStyle='rgba(0,0,0,.5)';ctx.fillRect(q.x-14,q.y+18,28,3);ctx.fillStyle=q.col;ctx.fillRect(q.x-14,q.y+18,28*q.life/q.max,3);ctx.globalAlpha=1;}
 const visW=visChunks(440);
 for(const c of visW)for(const o of c.obs)if(o.t==='wall'&&o.x+o.w>ox-40&&o.x<ox+VW+40&&o.y+o.h>oy-60&&o.y<oy+VH+40)drawOb(o,A);
 const DL=[];
 for(const c of visW){for(const o of c.obs)if(o.t!=='wall'&&inV(o.x,o.y,160))DL.push([o.y+o.r*.35,0,o]);for(const o of c.objs)if(inV(o.x,o.y,160))DL.push([o.y+o.r*.35,1,o]);if(c.deco)for(const o of c.deco)if(inV(o.x,o.y,160))DL.push([o.y,5,o]);}
 for(const e of S.enemies)if(inV(e.x,e.y,90))DL.push([e.y,2,e]);
 DL.push([P.y,3,P]);
 DL.sort((a,b)=>a[0]-b[0]);
 for(const d of DL){if(d[1]===5)drawDeco(d[2],A);else if(d[1]===0)drawOb(d[2],A);else if(d[1]===1)drawObj(d[2],A);else if(d[1]===2)drawEnemy(d[2]);else drawPlayer();}
 ctx.restore();
 lightPass(ox,oy,vis);
 ctx.save();ctx.translate(-ox,-oy);
 for(const c of visW)for(const o of c.objs){if(o.t!=='shrine'||!o.done||!o.readyAt||!inV(o.x,o.y,80))continue;const left=Math.ceil(o.readyAt-S.t);ctx.font=font(700,12);ctx.textAlign='center';ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.8)';ctx.strokeText(`다시 활성까지 ${left}초`,o.x,o.y-96);ctx.fillStyle='#c8c0b0';ctx.fillText(`다시 활성까지 ${left}초`,o.x,o.y-96);}
 /* v0.9.51 상자: 빛기둥 + 깜빡이는 금색 외곽선 */
 for(const c of visW)for(const o of c.objs){if(o.t!=='chest'||o.done||!inV(o.x,o.y,80))continue;const pu=.55+.45*Math.sin(S.t*4+o.x);ctx.globalCompositeOperation='lighter';const g=ctx.createLinearGradient(0,o.y-150,0,o.y);g.addColorStop(0,'rgba(255,200,80,0)');g.addColorStop(1,`rgba(255,200,80,${.22+.12*pu})`);ctx.fillStyle=g;ctx.fillRect(o.x-9,o.y-150,18,150);ctx.globalCompositeOperation='source-over';ctx.strokeStyle=`rgba(255,215,90,${.5+.4*pu})`;ctx.lineWidth=2.5;ctx.beginPath();ctx.ellipse(o.x,o.y-2,o.r*1.7,o.r*.75,0,0,TAU);ctx.stroke();}
 /* v0.9.52 내 캐릭터: 발밑 직업색 고리 + 머리 위 작은 표식 */
 {const cc=CLASSES[P.cls].color,pu=.6+.4*Math.sin(S.t*3);ctx.strokeStyle=cc;ctx.globalAlpha=.85;ctx.lineWidth=3;ctx.beginPath();ctx.ellipse(P.x,P.y+2,P.r*1.9,P.r*.8,0,0,TAU);ctx.stroke();ctx.globalAlpha=.25*pu;ctx.fillStyle=cc;ctx.fill();ctx.globalAlpha=.9;ctx.fillStyle=cc;const hy=P.y-(P._H||60)-14-(P.hop||0);ctx.beginPath();ctx.moveTo(P.x,hy+8);ctx.lineTo(P.x-7,hy);ctx.lineTo(P.x+7,hy);ctx.closePath();ctx.fill();ctx.globalAlpha=1;}
 if(S.arena){const Ar=S.arena,dd=Math.hypot(P.x-Ar.x,P.y-Ar.y);if(dd>Ar.R-Math.hypot(VW,VH)/2-40){
  ctx.beginPath();ctx.rect(ox-20,oy-20,VW+40,VH+40);ctx.arc(Ar.x,Ar.y,Ar.R,0,TAU,true);ctx.fillStyle='#050304';ctx.fill();
  const pu=.55+.25*Math.sin(S.t*2.2);ctx.strokeStyle=`rgba(200,40,50,${pu})`;ctx.lineWidth=5;ctx.setLineDash([26,18]);ctx.lineDashOffset=-S.t*20;ctx.beginPath();ctx.arc(Ar.x,Ar.y,Ar.R,0,TAU);ctx.stroke();ctx.setLineDash([]);
  ctx.strokeStyle='rgba(255,90,90,.18)';ctx.lineWidth=18;ctx.beginPath();ctx.arc(Ar.x,Ar.y,Ar.R-8,0,TAU);ctx.stroke();}}
 efa(1);
 /* v0.9.43 플레이어 장판 표시를 연하게: 채움 최대 0.13, 무늬 선 0.4 → 몬스터·보스가 가려지지 않게 */
 for(const q of S.pools){ctx.globalAlpha=Math.min(FX_A.fill,q.life/q.max*.3);circle(q.x,q.y,q.r,q.col);ctx.globalAlpha=FX_A.line;
  if(q.look==='singularity'){ctx.strokeStyle=q.col;ctx.lineWidth=2;for(let i=0;i<3;i++){ctx.beginPath();ctx.arc(q.x,q.y,q.r*(1-((S.t*.8+i/3)%1)),0,TAU);ctx.stroke();}circle(q.x,q.y,10,'#100018');}
  else if(q.look==='curse'){ctx.strokeStyle=q.col;ctx.lineWidth=2;ctx.beginPath();ctx.arc(q.x,q.y,q.r*.85,0,TAU);ctx.stroke();ctx.save();ctx.translate(q.x,q.y);ctx.rotate(S.t*.8);ctx.beginPath();for(let k=0;k<5;k++){const a=-Math.PI/2+k*TAU*2/5;ctx.lineTo(Math.cos(a)*q.r*.8,Math.sin(a)*q.r*.8);}ctx.closePath();ctx.stroke();ctx.restore();}
  else if(q.look==='plague'){for(let k=0;k<7;k++){const a=k*.9+S.t*.4,d=q.r*(.25+.5*((k*31%10)/10));ctx.globalAlpha=.18;circle(q.x+Math.cos(a)*d,q.y+Math.sin(a)*d,q.r*.35,q.col);}ctx.globalAlpha=1;}
  else if(q.look==='blizzard'){ctx.fillStyle='#f0faff';for(let i=0;i<10;i++){const a=i*2.4+S.t*.7,d=q.r*((i*37%100)/100);ctx.fillRect(q.x+Math.cos(a)*d,q.y+Math.sin(a)*d-((S.t*120+i*30)%60),3,3);}}}
 ctx.globalAlpha=1;
 efa(0);
 if(S.portal){const p=S.portal,gb=ctx.createLinearGradient(0,p.y-420,0,p.y);gb.addColorStop(0,'rgba(120,180,255,0)');gb.addColorStop(1,'rgba(140,200,255,.45)');ctx.fillStyle=gb;ctx.fillRect(p.x-16-Math.sin(S.t*3)*3,p.y-420,32+Math.sin(S.t*3)*6,420);}
 if(S.portal){const p=S.portal;for(let i=0;i<3;i++){ctx.strokeStyle=`rgba(120,180,255,${.8-i*.22})`;ctx.lineWidth=4;ctx.beginPath();ctx.ellipse(p.x,p.y,26+i*7+Math.sin(S.t*4+i)*3,36+i*8,0,0,TAU);ctx.stroke();}circle(p.x,p.y,20,'rgba(60,110,220,.55)');}
 for(const g of S.pick){if(!inV(g.x,g.y,100))continue;
  if(g.k==='xp'){const c=g.v>=20?'#ff5a5a':g.v>=5?'#5ae07a':'#4aa3ff',s=g.v>=20?7:g.v>=5?6:4.5;ctx.fillStyle=c;ctx.beginPath();ctx.moveTo(g.x,g.y-s);ctx.lineTo(g.x+s*.7,g.y);ctx.lineTo(g.x,g.y+s);ctx.lineTo(g.x-s*.7,g.y);ctx.fill();}
  else if(g.k==='potion'){circle(g.x,g.y+2,6,'#d0302a');ctx.fillStyle='#e8dcc4';ctx.fillRect(g.x-2,g.y-8,4,5);}
  else if(g.k==='soul'){circle(g.x,g.y,7,'rgba(159,214,255,.35)');circle(g.x,g.y,4,'#9fd6ff');}
  else if(g.k==='magnet'){ctx.strokeStyle='#ffd24a';ctx.lineWidth=3;ctx.beginPath();ctx.arc(g.x,g.y,7,Math.PI,0,true);ctx.stroke();}
  else{const c=RARITY[g.it.rar].col,gr=ctx.createLinearGradient(0,g.y-70,0,g.y);gr.addColorStop(0,'rgba(0,0,0,0)');gr.addColorStop(1,c);ctx.globalAlpha=.55;ctx.fillStyle=gr;ctx.fillRect(g.x-3,g.y-70,6,70);ctx.globalAlpha=1;
   ctx.fillStyle=c;ctx.beginPath();ctx.moveTo(g.x,g.y-8);ctx.lineTo(g.x+7,g.y);ctx.lineTo(g.x,g.y+8);ctx.lineTo(g.x-7,g.y);ctx.fill();
   if((g.x-P.x)**2+(g.y-P.y)**2<260*260){ctx.font=font(700,12);ctx.textAlign='center';const w=ctx.measureText(g.it.name).width+10;ctx.fillStyle='rgba(0,0,0,.75)';ctx.fillRect(g.x-w/2,g.y-92,w,18);ctx.fillStyle=c;ctx.fillText(g.it.name,g.x,g.y-79);}}
 }
 efa(1);
 for(const s of S.strikes){const k=Math.max(0,Math.min(1,1-s.t/s.max));
  if(s.look==='fissure'||s.look==='boom'){ctx.globalAlpha=.35+k*.5;circle(s.x,s.y,s.R*.35+k*s.R*.3,s.col);ctx.globalAlpha=1;continue;}
  if(s.look==='arrowrain'){ctx.strokeStyle='#c8ff9a';ctx.lineWidth=2;ctx.beginPath();ctx.moveTo(s.x-(1-k)*40,s.y-(1-k)*160);ctx.lineTo(s.x-(1-k)*40+6,s.y-(1-k)*160+18);ctx.stroke();continue;}
  ctx.strokeStyle=s.col;ctx.globalAlpha=.8;ctx.lineWidth=2;ctx.beginPath();ctx.arc(s.x,s.y,s.R,0,TAU);ctx.stroke();ctx.globalAlpha=.12+k*.25;circle(s.x,s.y,s.R*k,s.col);ctx.globalAlpha=1;
  if(s.look==='star'){ctx.strokeStyle='#e0f0ff';ctx.lineWidth=3;ctx.beginPath();ctx.moveTo(s.x-(1-k)*90,s.y-(1-k)*240);ctx.lineTo(s.x-(1-k)*90+10,s.y-(1-k)*240+26);ctx.stroke();}
  else{circle(s.x-(1-k)*120,s.y-(1-k)*220,9+s.R*.06,'#ffd28a');circle(s.x-(1-k)*120,s.y-(1-k)*220,5,'#fff2c0');}}
 efa(0);
 for(const f of S.fx)if(f.k==='ghost'){ctx.globalAlpha=f.life/f.max*.5;circle(f.x,f.y,P.r,CLASSES[P.cls].color);ctx.globalAlpha=1;}
 efa(1);/* v0.10.55 내 무기·투사체·광선·처치 연출·불꽃 = 효과 투명도 적용(적 공격 예고·투사체는 제외) */
 drawWeaponsWorld();
 for(const p of S.proj){
  if(p.k==='boomer'&&p.look==='shield'){ctx.save();ctx.translate(p.x,p.y);ctx.rotate(p.spin*.5);circle(0,0,p.r,'#6a7a9a');circle(0,0,p.r*.7,p.col);ctx.fillStyle='#ffd24a';ctx.fillRect(-2,-p.r*.6,4,p.r*1.2);ctx.fillRect(-p.r*.6,-2,p.r*1.2,4);ctx.restore();continue;}
  if(p.k==='boomer'){ctx.save();ctx.translate(p.x,p.y);ctx.rotate(p.spin);ctx.strokeStyle=p.col;ctx.lineWidth=3;ctx.beginPath();ctx.arc(0,0,p.r,0,TAU*.75);ctx.stroke();ctx.fillStyle=p.col;ctx.beginPath();ctx.moveTo(p.r,0);ctx.lineTo(p.r+6,-4);ctx.lineTo(p.r,-8);ctx.fill();ctx.restore();continue;}
  if(p.k==='shot'){const l=Math.hypot(p.vx,p.vy),ux=p.vx/l,uy=p.vy/l;
   if(p.look==='spear'){ctx.strokeStyle=p.col;ctx.lineWidth=p.r*.5;ctx.beginPath();ctx.moveTo(p.x-ux*p.r*4,p.y-uy*p.r*4);ctx.lineTo(p.x,p.y);ctx.stroke();ctx.fillStyle='#fff';ctx.beginPath();ctx.moveTo(p.x+ux*p.r*1.2,p.y+uy*p.r*1.2);ctx.lineTo(p.x-uy*p.r*.6,p.y+ux*p.r*.6);ctx.lineTo(p.x+uy*p.r*.6,p.y-ux*p.r*.6);ctx.fill();}
   else if(p.look==='shard'){ctx.fillStyle=p.col;ctx.beginPath();ctx.moveTo(p.x+ux*9,p.y+uy*9);ctx.lineTo(p.x-uy*3,p.y+ux*3);ctx.lineTo(p.x-ux*6,p.y-uy*6);ctx.lineTo(p.x+uy*3,p.y-ux*3);ctx.fill();}
   else if(p.look==='wave'){ctx.save();ctx.translate(p.x,p.y);ctx.rotate(Math.atan2(uy,ux));ctx.globalAlpha=.85;ctx.strokeStyle=p.col;ctx.lineWidth=p.r*.45;ctx.beginPath();ctx.arc(-p.r*.6,0,p.r*1.3,-1.1,1.1);ctx.stroke();ctx.strokeStyle='#fff';ctx.lineWidth=2;ctx.stroke();ctx.restore();ctx.globalAlpha=1;}
   else if(p.look==='bolt'){ctx.strokeStyle='#5a4020';ctx.lineWidth=4;ctx.beginPath();ctx.moveTo(p.x-ux*14,p.y-uy*14);ctx.lineTo(p.x,p.y);ctx.stroke();ctx.fillStyle=p.col;ctx.beginPath();ctx.moveTo(p.x+ux*7,p.y+uy*7);ctx.lineTo(p.x-uy*4,p.y+ux*4);ctx.lineTo(p.x+uy*4,p.y-ux*4);ctx.fill();}
   else if(p.look==='missile'||p.look==='orb'){const rr=p.look==='orb'?p.r:p.r*.9;ctx.globalAlpha=.35;circle(p.x-ux*rr,p.y-uy*rr,rr*1.3,p.col);ctx.globalAlpha=1;circle(p.x,p.y,rr,p.col);circle(p.x,p.y,rr*.45,'#fff');}
   else if(p.look==='net'){ctx.save();ctx.translate(p.x,p.y);ctx.rotate(S.t*3);ctx.strokeStyle=p.col;ctx.lineWidth=1.5;ctx.globalAlpha=.85;for(let k=0;k<4;k++){ctx.beginPath();ctx.moveTo(-p.r,(k-1.5)*p.r*.5);ctx.lineTo(p.r,(k-1.5)*p.r*.5);ctx.moveTo((k-1.5)*p.r*.5,-p.r);ctx.lineTo((k-1.5)*p.r*.5,p.r);ctx.stroke();}ctx.restore();ctx.globalAlpha=1;}
   else if(p.look==='dagger'){ctx.strokeStyle=p.col;ctx.lineWidth=3;ctx.beginPath();ctx.moveTo(p.x-ux*10,p.y-uy*10);ctx.lineTo(p.x+ux*4,p.y+uy*4);ctx.stroke();ctx.strokeStyle='#6a4a30';ctx.beginPath();ctx.moveTo(p.x-ux*10,p.y-uy*10);ctx.lineTo(p.x-ux*14,p.y-uy*14);ctx.stroke();}
   else{ctx.strokeStyle='#e8dcc4';ctx.lineWidth=2.5;ctx.beginPath();ctx.moveTo(p.x-ux*16,p.y-uy*16);ctx.lineTo(p.x,p.y);ctx.stroke();circle(p.x,p.y,2.5,p.col);}
   continue;}
  if(p.lob){const k=1-p.life/p.max,hgt=Math.sin(Math.PI*k)*46;circle(p.x,p.y,5,'rgba(0,0,0,.3)');circle(p.x,p.y-hgt,7,p.col);circle(p.x-2,p.y-hgt-2,2.5,'#fff');continue;}
  circle(p.x-p.vx*.03,p.y-p.vy*.03,7,'rgba(255,120,40,.35)');circle(p.x,p.y,8,p.col);circle(p.x,p.y,4,'#ffe0a0');
 }
 /* v0.10.40 광선 모양별 그리기: tele 예고선 · slash 두꺼운 참격(가운데가 넓은 초승달 띠) · bolt 날아가는 화살·볼트와 잔상 · flow 흐르는 줄기 */
 for(const b of S.beams){const k=Math.max(0,Math.min(1,b.life/b.max));ctx.save();ctx.translate(b.x,b.y-10);ctx.rotate(b.a);
  if(b.sty==='tele'){ctx.globalAlpha=.45+.5*(1-k);ctx.strokeStyle='#fff';ctx.lineWidth=3;ctx.setLineDash([10,8]);ctx.beginPath();ctx.moveTo(0,-b.w/2);ctx.lineTo(b.len,-b.w/2);ctx.moveTo(0,b.w/2);ctx.lineTo(b.len,b.w/2);ctx.stroke();ctx.setLineDash([]);ctx.globalAlpha=.22+.3*(1-k);ctx.fillStyle=b.col;ctx.fillRect(0,-b.w/2,b.len,b.w);}
  else if(b.sty==='slash'){const W=b.w*(0.7+0.5*(1-k)),Lx=b.len;ctx.globalAlpha=.85*k;ctx.fillStyle=b.col;ctx.beginPath();ctx.moveTo(0,0);ctx.quadraticCurveTo(Lx*.5,-W*.9,Lx,0);ctx.quadraticCurveTo(Lx*.5,-W*.15,0,0);ctx.fill();
   ctx.globalAlpha=k;ctx.fillStyle='#fff';ctx.beginPath();ctx.moveTo(Lx*.05,-W*.08);ctx.quadraticCurveTo(Lx*.5,-W*.62,Lx*.97,-W*.04);ctx.quadraticCurveTo(Lx*.5,-W*.3,Lx*.05,-W*.08);ctx.fill();
   ctx.globalAlpha=.35*k;ctx.strokeStyle=b.col;ctx.lineWidth=3;ctx.beginPath();ctx.moveTo(0,W*.1);ctx.lineTo(Lx,W*.1);ctx.stroke();}
  else if(b.sty==='bolt'){const pr=Math.min(1,(1-k)*1.6),hx0=b.len*pr,tl=Math.min(hx0,b.len*.55),hv=b.look==='arb',hs=hv?26:20,bw=Math.max(10,b.w*.8);
   const g=ctx.createLinearGradient(hx0-tl,0,hx0,0);g.addColorStop(0,'rgba(255,255,255,0)');g.addColorStop(1,b.col);ctx.globalAlpha=.95*Math.max(.35,k);ctx.fillStyle=g;ctx.fillRect(hx0-tl,-bw/2,tl,bw);
   ctx.globalAlpha=.9*Math.max(.35,k);ctx.fillStyle='#fff';ctx.fillRect(hx0-tl*.8,-1.5,tl*.8,3);
   ctx.globalAlpha=1;ctx.fillStyle='#fff';ctx.strokeStyle=b.col;ctx.lineWidth=3;ctx.beginPath();ctx.moveTo(hx0+hs,0);ctx.lineTo(hx0-hs*.45,-hs*.5);ctx.lineTo(hx0-hs*.1,0);ctx.lineTo(hx0-hs*.45,hs*.5);ctx.closePath();ctx.stroke();ctx.fill();
   ctx.fillStyle=b.col;ctx.fillRect(hx0-hs*1.8,-2.5,hs*1.5,5);if(pr>=1){ctx.globalAlpha=.3*k;ctx.fillStyle=b.col;ctx.fillRect(0,-bw/2,b.len,bw);}}
  else if(b.sty==='flow'){const t=S.t*9;ctx.globalAlpha=.28;ctx.fillStyle=b.col;ctx.fillRect(0,-b.w/2,b.len,b.w);
   ctx.globalAlpha=.55;for(let x=-(t*12%28);x<b.len;x+=28){ctx.fillRect(Math.max(0,x),-b.w/3,Math.min(14,b.len-x),b.w/1.5);}
   ctx.globalAlpha=.9;ctx.fillStyle='#fff';const cw=b.w/4*(0.85+0.15*Math.sin(t));ctx.fillRect(0,-cw/2,b.len,cw);ctx.beginPath();ctx.arc(b.len,0,b.w*.35,0,TAU);ctx.globalAlpha=.5;ctx.fillStyle=b.col;ctx.fill();}
  else{ctx.globalAlpha=.35*k+.2;ctx.fillStyle=b.col;ctx.fillRect(0,-b.w/2,b.len,b.w);ctx.globalAlpha=.9;ctx.fillStyle='#fff';ctx.fillRect(0,-b.w/7,b.len,b.w/3.5);}
  ctx.restore();ctx.globalAlpha=1;}
 for(const t of S.torn){ctx.globalAlpha=Math.min(1,t.life*2)*.55;for(let i=0;i<4;i++){ctx.strokeStyle=t.col;ctx.lineWidth=3;ctx.beginPath();ctx.ellipse(t.x,t.y-i*t.r*.3,t.r*(1-i*.18),t.r*.35*(1-i*.15),t.ph+i,0,TAU*.8);ctx.stroke();}ctx.globalAlpha=1;}
 drawDfx(inV);
 for(const f of S.fx){const k=Math.max(0,Math.min(1,f.life/f.max));
  if(f.k==='spark'){ctx.globalAlpha=k;ctx.fillStyle=f.color;ctx.fillRect(f.x-2,f.y-2,4,4);}
  else if(f.k==='ember'){ctx.globalCompositeOperation='lighter';ctx.globalAlpha=k*.9;ctx.fillStyle=k>.6?'#ffe0a0':f.color;ctx.fillRect(f.x-1.5,f.y-1.5,3,3);ctx.globalCompositeOperation='source-over';}
  else if(f.k==='hspark')hitSpark(f,k);
  else if(f.k==='crit')critBurst(f,k);
  else if(f.k==='boom'){ctx.globalAlpha=k*.7;circle(f.x,f.y,f.R*(1.1-k*.3),f.color);ctx.globalAlpha=k;circle(f.x,f.y,f.R*.4*k,'#fff1c0');}
  else if(f.k==='ring'){ctx.globalAlpha=k;ctx.strokeStyle=f.color;ctx.lineWidth=5*k+1;ctx.beginPath();ctx.arc(f.x,f.y,f.R*(1-k*.6),0,TAU);ctx.stroke();}
  else if(f.k==='smite'){ctx.globalAlpha=k;ctx.strokeStyle=f.color;ctx.lineWidth=6*k+1;ctx.beginPath();ctx.moveTo(f.x+rand(-8,8),f.y-420);ctx.lineTo(f.x+rand(-12,12),f.y-200);ctx.lineTo(f.x,f.y);ctx.stroke();}
  else if(f.k==='slam'){ctx.globalAlpha=k;ctx.strokeStyle=f.color;ctx.lineWidth=8*k+2;ctx.beginPath();ctx.arc(f.x,f.y,f.R*(1.2-k*.6),0,TAU);ctx.stroke();ctx.strokeStyle='#3a2010';ctx.lineWidth=3;ctx.beginPath();for(let i=0;i<7;i++){const a=i*TAU/7;ctx.moveTo(f.x,f.y);ctx.lineTo(f.x+Math.cos(a)*f.R*.9,f.y+Math.sin(a)*f.R*.9);}ctx.stroke();}
  else if(f.k==='thrust'){const k2=f.life/f.max,ext=Math.min(1,(1-k2)*3.2),L=f.len*ext;ctx.save();ctx.translate(f.x,f.y);ctx.rotate(f.a);ctx.globalAlpha=Math.min(1,k2*1.6);
   const g=ctx.createLinearGradient(0,0,L,0);g.addColorStop(0,'rgba(255,255,255,0)');g.addColorStop(.7,f.color);g.addColorStop(1,'#ffffff');ctx.fillStyle=g;ctx.beginPath();ctx.moveTo(10,-f.w*.45);ctx.lineTo(L-14,-f.w*.25);ctx.lineTo(L+10,0);ctx.lineTo(L-14,f.w*.25);ctx.lineTo(10,f.w*.45);ctx.closePath();ctx.fill();ctx.restore();ctx.globalAlpha=1;}
  else if(f.k==='slash'){const k2=1-k,half=(f.arc||1.6)/2,sweep=-half+k2*half*2.4;ctx.save();ctx.translate(f.x,f.y);ctx.rotate(f.a);
   const gr=ctx.createRadialGradient(0,0,f.len*.25,0,0,f.len);gr.addColorStop(0,'rgba(120,0,10,0)');gr.addColorStop(.7,f.color);gr.addColorStop(1,'rgba(255,200,200,.9)');
   ctx.globalAlpha=k*.85;ctx.fillStyle=gr;ctx.beginPath();ctx.arc(0,0,f.len,-half,Math.min(half,sweep));ctx.arc(0,0,f.len*.55,Math.min(half,sweep),-half,true);ctx.closePath();ctx.fill();
   ctx.globalAlpha=k;ctx.strokeStyle='#ffe0e0';ctx.lineWidth=3;ctx.beginPath();ctx.arc(0,0,f.len,Math.max(-half,sweep-.5),Math.min(half,sweep));ctx.stroke();
   for(let i2=0;i2<5;i2++){const a2=-half+Math.random()*half*2,r2=f.len*(.6+Math.random()*.4);ctx.fillStyle='#ff2a3a';ctx.fillRect(Math.cos(a2)*r2,Math.sin(a2)*r2,3,3);}ctx.restore();}
  else if(f.k==='xline'){ctx.save();ctx.translate(f.x,f.y);ctx.rotate(f.a);ctx.globalAlpha=k*.85;ctx.fillStyle=f.color;ctx.fillRect(-f.len/2,-f.w,f.len,f.w*2);ctx.globalAlpha=k;ctx.fillStyle='#fff';ctx.fillRect(-f.len/2,-f.w*.25,f.len,f.w*.5);ctx.restore();}
  else if(f.k==='bolt'){ctx.globalAlpha=k;for(const [w,c] of [[5,f.color],[2,'#fff']]){ctx.strokeStyle=c;ctx.lineWidth=w;ctx.beginPath();f.pts.forEach(([x,y],i)=>{if(!i)ctx.moveTo(x,y);else{const [px,py]=f.pts[i-1];ctx.lineTo((px+x)/2+rand(-10,10),(py+y)/2+rand(-10,10));ctx.lineTo(x,y);}});ctx.stroke();}}
  ctx.globalAlpha=1;
 }
 efa(0);
 /* v0.10.56 적 공격 레이어: 예고·장판·파동·광선·투사체를 내 이펙트 위에 그림(타격감 규칙 원칙 4) — 장판은 흰 점선 무늬, 투사체는 심연 적색 + 흰 테두리 + 원래 색 심 */
 for(const q of S.epools){const k=Math.min(1,q.life/q.max*2)*(q.warn>0?.45:1);ctx.globalAlpha=.32*k;circle(q.x,q.y,q.r,q.col);ctx.globalAlpha=.6*k;ctx.strokeStyle=q.col;ctx.lineWidth=2;ctx.beginPath();ctx.arc(q.x,q.y,q.r*(.8+.1*Math.sin(S.t*5+q.x)),0,TAU);ctx.stroke();ctx.globalAlpha=.85*k;ctx.strokeStyle='#fff';ctx.lineWidth=1.5;ctx.setLineDash([7,6]);ctx.lineDashOffset=-S.t*20;ctx.beginPath();ctx.arc(q.x,q.y,q.r,0,TAU);ctx.stroke();ctx.setLineDash([]);ctx.globalAlpha=1;}
 for(const w of S.ewaves){if(w.delay>0)continue;ctx.globalAlpha=.75*(1-w.r/w.max)+.2;ctx.strokeStyle=w.col;ctx.lineWidth=w.w;ctx.beginPath();if(w.gap!=null)ctx.arc(w.x,w.y,w.r,w.gap+w.gw,w.gap-w.gw+TAU);else ctx.arc(w.x,w.y,w.r,0,TAU);ctx.stroke();ctx.strokeStyle='#fff';ctx.lineWidth=3;ctx.stroke();ctx.globalAlpha=1;}
 for(const b of S.ebeams){for(let i=0;i<b.n;i++){const a=b.a+i*TAU/b.n;ctx.save();ctx.translate(b.b.x,b.b.y);ctx.rotate(a);if(b.t<0){ctx.globalAlpha=.35+.25*Math.sin(S.t*30);ctx.fillStyle='#ff3030';ctx.fillRect(0,-3,b.len,6);}else{ctx.globalAlpha=.55;ctx.fillStyle=b.col;ctx.fillRect(0,-b.w/2,b.len,b.w);ctx.globalAlpha=.95;ctx.fillStyle='#fff';ctx.fillRect(0,-b.w/7,b.len,b.w/3.5);}ctx.restore();}ctx.globalAlpha=1;}
 for(const s of S.estrikes){const k=Math.max(0,Math.min(1,1-s.t/s.max)),ma=s.mob?.6:1;ctx.strokeStyle=`rgba(255,80,50,${.55*ma})`;ctx.lineWidth=1.5;ctx.beginPath();ctx.arc(s.x,s.y,s.R,0,TAU);ctx.stroke();ctx.fillStyle=`rgba(255,70,40,${(.04+k*.16)*ma})`;ctx.beginPath();ctx.arc(s.x,s.y,s.R*Math.min(1,k),0,TAU);ctx.fill();}
 for(const b of S.eproj){circle(b.x,b.y,b.r+3,'#e8213c');ctx.strokeStyle='#fff';ctx.lineWidth=1.5;ctx.beginPath();ctx.arc(b.x,b.y,b.r+3,0,TAU);ctx.stroke();circle(b.x,b.y,b.r*.6,b.color);circle(b.x,b.y,b.r*.25,'#fff');}
 ctx.textAlign='center';
 for(const n of S.nums){ctx.globalAlpha=Math.min(1,n.life*2.5);const pop=n.life>.6?1+(n.life-.6)*(n.crit?6:2.5):1;ctx.font=n.crit?font(800,Math.round(23*pop)):font(700,Math.round(16*pop));ctx.lineWidth=4;ctx.strokeStyle='rgba(0,0,0,.8)';ctx.strokeText(n.v,n.x,n.y);ctx.fillStyle=n.me?'#ff5a5a':n.crit?'#ffe34d':n.dc?n.dc:n.bl?'#ff4a5a':'#fff';ctx.fillText(n.v,n.x,n.y);}
 ctx.globalAlpha=1;
 drawEyes();
 ctx.restore();
 drawAmb();
 const fl=1+Math.sin(S.t*7)*.015,vg=ctx.createRadialGradient(VW/2,VH/2,Math.min(VW,VH)*.2*fl,VW/2,VH/2,Math.max(VW,VH)*.72);vg.addColorStop(0,'rgba(0,0,0,0)');vg.addColorStop(1,`rgba(0,0,0,${A.dark*(meta.set.bri===2?.35:meta.set.bri===0?.7:.5)})`);ctx.fillStyle=vg;ctx.fillRect(0,0,VW,VH);
 if(A.th==='abyss'){ctx.fillStyle=`rgba(120,10,40,${.06+.04*Math.sin(S.t*1.5)})`;ctx.fillRect(0,0,VW,VH);}
 if(S.hbP!==undefined&&P.hp/P.stats.maxHp<.3){const k=Math.max(0,1-(S.t-S.hbP)/.5),hv=ctx.createRadialGradient(VW/2,VH/2,Math.min(VW,VH)*.25,VW/2,VH/2,Math.max(VW,VH)*.7);hv.addColorStop(0,'rgba(120,0,0,0)');const bk=Math.max(0,1-(S.t-(S.hbBig??-9))/.9);hv.addColorStop(1,`rgba(150,0,0,${Math.min(.85,.25+.35*k+.35*bk)})`);ctx.fillStyle=hv;ctx.fillRect(0,0,VW,VH);}
 drawGrain();
 drawHitDir();
 if(S.hurt>0){ctx.fillStyle=`rgba(180,20,20,${S.hurt*(meta.set.fls?.6:.18)})`;ctx.fillRect(0,0,VW,VH);}
 if(S.flash>0&&meta.set.fls){ctx.fillStyle=`rgba(255,230,190,${S.flash*.5})`;ctx.fillRect(0,0,VW,VH);}
 drawPortalGuide();
 drawOffscreen();
 hudSpace(true);
 if(joy.on){ctx.globalAlpha=.4;ctx.strokeStyle='#e8dcc4';ctx.lineWidth=2;ctx.beginPath();ctx.arc(joy.ox,joy.oy,50,0,TAU);ctx.stroke();circle(joy.ox+joy.dx*40,joy.oy+joy.dy*40,20,'#e8dcc4');ctx.globalAlpha=1;}
 try{drawHUD();if(meta.set.fps)drawPerf();}finally{hudSpace(false);}
}

const W2S=(x,y)=>[x-P.x+VW/2,y-P.y+VH/2,true];
/* 화면 밖 보스·챔피언 위치를 가장자리 화살표로 */
/* v0.10.54 피격 방향: 공격한 쪽 화면 가장자리에 붉은 빛(타격감 규칙 6장) */
function drawHitDir(){const H=S.hitDir;if(!H||!H.length)return;const D=BALANCE.HITDIR,cx=VW/2,cy=VH/2;
 for(const h of H){const k=1-(S.t-h.t)/D.t;if(k<=0)continue;const c=Math.cos(h.a),s=Math.sin(h.a),t=Math.min(Math.abs(c)>1e-3?cx/Math.abs(c):1e9,Math.abs(s)>1e-3?cy/Math.abs(s):1e9),ex=cx+c*t,ey=cy+s*t;
  const g=ctx.createRadialGradient(ex,ey,0,ex,ey,D.R);g.addColorStop(0,`rgba(235,30,30,${(meta.set.fls?.6:.35)*k})`);g.addColorStop(.55,`rgba(200,10,10,${(meta.set.fls?.25:.15)*k})`);g.addColorStop(1,'rgba(150,0,0,0)');ctx.fillStyle=g;ctx.fillRect(ex-D.R,ey-D.R,D.R*2,D.R*2);
  ctx.save();ctx.translate(cx+c*(t-34),cy+s*(t-34));ctx.rotate(h.a);ctx.globalAlpha=.9*k;ctx.fillStyle='#ff5040';ctx.beginPath();ctx.moveTo(14,0);ctx.lineTo(-6,-12);ctx.lineTo(-1,0);ctx.lineTo(-6,12);ctx.closePath();ctx.fill();ctx.restore();}
 ctx.globalAlpha=1;if(S.t-H[H.length-1].t>D.t)S.hitDir.length=0;}
function drawOffscreen(){
 for(const e of S.enemies){if(e.dead||!(e.boss||e.champ))continue;const sx=e.x-P.x+VW/2,sy=e.y-P.y+VH/2;if(sx>0&&sx<VW&&sy>0&&sy<VH)continue;
  const a=Math.atan2(e.y-P.y,e.x-P.x),m=46,ex=Math.max(m,Math.min(VW-m,VW/2+Math.cos(a)*VW)),ey=Math.max(m+40,Math.min(VH-m-60,VH/2+Math.sin(a)*VH)),pu=.6+.4*Math.sin(S.t*6);
  ctx.save();ctx.translate(ex,ey);ctx.rotate(a);ctx.globalAlpha=pu;ctx.fillStyle=e.boss?'#ff4030':'#ff9a2e';ctx.beginPath();ctx.moveTo(16,0);ctx.lineTo(-8,-11);ctx.lineTo(-3,0);ctx.lineTo(-8,11);ctx.closePath();ctx.fill();ctx.restore();
  ctx.globalAlpha=1;ctx.font=font(700,11);ctx.textAlign='center';ctx.lineWidth=3;ctx.strokeStyle='rgba(0,0,0,.85)';const t=(e.boss?'보스 ':'챔피언 ')+Math.round(Math.hypot(e.x-P.x,e.y-P.y)/10)+'m';ctx.strokeText(t,ex,ey+26);ctx.fillStyle='#ffd0c0';ctx.fillText(t,ex,ey+26);}
}
