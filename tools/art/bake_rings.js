// Draws game/art/rings.png: node tools/art/bake_rings.js  (needs Playwright + Chromium)
// The circles under healed and buffed units and under stunned, frozen and slowed ones
// (approved by Wesley, 2026-12-24). Nine 256 px cells side by side: heal ring, heal plus, faster attacks,
// more damage, less damage taken, stunned, frozen, slowed, berserk (claw marks, picked 2026-12-24). Ring radius = 84 px.
const {chromium}=require('playwright'),path=require('path'),fs=require('fs');
(async()=>{const b=await chromium.launch(),p=await b.newPage();
const s=await p.evaluate(()=>{
 const N=256,R=84,r=R/1.75,T=Math.PI*2,INK='#0d0f12',C={heal:'#6be85f',haste:'#ffd34d',dmg:'#ff6a3a',shield:'#7fc8ff',stun:'#ffd34d',ice:'#bff1ff',slow:'#58d6e8'};
 const c=document.createElement('canvas');c.width=N*9;c.height=N;const g=c.getContext('2d');g.lineCap=g.lineJoin='round';
 const cell=(i,f)=>{g.save();g.translate(N*i+N/2,N/2);f();g.restore()};
 const soft=(col,a)=>{const q=g.createRadialGradient(0,0,R*.2,0,0,R*1.1);q.addColorStop(0,col+Math.round(a*255).toString(16).padStart(2,'0'));q.addColorStop(1,col+'00');g.fillStyle=q;g.beginPath();g.arc(0,0,R*1.1,0,7);g.fill()};
 // coloured line with an ink edge
 const line=(col,w,path)=>{for(const[k,l]of[[INK,w+r*.17],[col,w]]){g.beginPath();path();g.strokeStyle=k;g.lineWidth=l;g.stroke()}};
 cell(0,()=>{soft(C.heal,.4);line(C.heal,r*.13,()=>g.arc(0,0,R,0,7))});
 cell(1,()=>{const k=N*.4,P=[[-.33,-1],[.33,-1],[.33,-.33],[1,-.33],[1,.33],[.33,.33],[.33,1],[-.33,1],[-.33,.33],[-1,.33],[-1,-.33],[-.33,-.33]];
  g.beginPath();P.forEach(q=>g.lineTo(q[0]*k,q[1]*k));g.closePath();g.strokeStyle=INK;g.lineWidth=k*.36;g.stroke();g.fillStyle=C.heal;g.fill()});
 cell(2,()=>{soft(C.haste,.32);g.globalAlpha=.45;line(C.haste,r*.07,()=>g.arc(0,0,R,0,7));g.globalAlpha=1;for(let i=0;i<4;i++)line(C.haste,r*.2,()=>g.arc(0,0,R,i*T/4,i*T/4+.75))});
 cell(3,()=>{soft(C.dmg,.32);line(C.dmg,r*.1,()=>g.arc(0,0,R*.95,0,7));for(let i=0;i<8;i++){const a=i*T/8,A=(d,q)=>[Math.cos(a+d)*R*q,Math.sin(a+d)*R*q],P=[A(-.17,.98),A(0,i%2?1.2:1.36),A(.17,.98)];
  g.beginPath();P.forEach(q=>g.lineTo(...q));g.closePath();g.strokeStyle=INK;g.lineWidth=r*.17;g.stroke();g.fillStyle=C.dmg;g.fill()}});
 cell(4,()=>{soft(C.shield,.32);line(C.shield,r*.17,()=>{for(let i=0;i<6;i++)g.lineTo(Math.cos(i*T/6)*R*1.05,Math.sin(i*T/6)*R*1.05);g.closePath()})});
 const shape=(P,f)=>{g.beginPath();P.forEach(q=>g.lineTo(...q));g.closePath();g.strokeStyle=INK;g.lineWidth=r*.12;g.stroke();g.fillStyle=f;g.fill()};
 const around=(n,q,f)=>{for(let i=0;i<n;i++){const a=i*T/n;g.save();g.rotate(a);g.translate(q,0);f(i);g.restore()}};
 cell(5,()=>{soft(C.stun,.45);line(C.stun,r*.1,()=>g.arc(0,0,R,0,7));around(5,R,()=>shape([...Array(10)].map((_,i)=>{const s=r*(i%2?.17:.38);return[Math.cos(i*T/10)*s,Math.sin(i*T/10)*s]}),C.stun))});
 cell(6,()=>{soft(C.ice,.45);line(C.ice,r*.12,()=>g.arc(0,0,R*.95,0,7));around(10,R*.95,i=>{const s=r*(i%2?.38:.62);shape([[0,-.32],[.75,-.2],[1.15,0],[.7,.24],[0,.32]].map(q=>[q[0]*s,q[1]*s]),i%2?'#8fdcf2':C.ice)})});
 cell(7,()=>{soft(C.slow,.45);line(C.slow,r*.09,()=>g.arc(0,0,R,0,7));around(3,R,()=>line('#d8fbff',r*.09,()=>{for(let i=0;i<3;i++){const x=Math.cos(i*T/6)*r*.32,y=Math.sin(i*T/6)*r*.32;g.moveTo(-x,-y);g.lineTo(x,y)}}))});
 cell(8,()=>{soft('#f0283c',.5);const a0=.5,a1=T/3-.5;for(let i=0;i<3;i++)line('#a3122a',r*.13,()=>g.arc(0,0,R,i*T/3+a0,i*T/3+a1));
  around(3,R,()=>{g.rotate(1.1);const s=r*.57;for(const i of[-1,0,1]){const l=i?.8:1.05,y=i*.36*s;g.beginPath();g.moveTo(-l*s,y);g.quadraticCurveTo(0,y-.3*s,l*s,y+.05*s);g.quadraticCurveTo(0,y+.04*s,-l*s,y);g.closePath();g.strokeStyle=INK;g.lineWidth=r*.12;g.stroke();g.fillStyle='#f0283c';g.fill()}})});
 return c.toDataURL('image/png')});
fs.writeFileSync(path.join(__dirname,'../../game/art/rings.png'),Buffer.from(s.split(',')[1],'base64'));await b.close()})()
