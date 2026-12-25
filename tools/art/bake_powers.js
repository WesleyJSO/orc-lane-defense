// Draws game/art/powers.png: node tools/art/bake_powers.js  (needs Playwright + Chromium)
// Pictures of the hero abilities (approved by Wesley, 2026-12-24), used by scripts/hero_fx.gd.
// 256 px cells, 6 per row, in the order of the enum in hero_fx.gd. Radius 1 = 108 px.
const {chromium}=require('playwright'),path=require('path'),fs=require('fs');
(async()=>{const b=await chromium.launch(),p=await b.newPage();p.on('pageerror',e=>{console.error(e.stack);process.exitCode=1});
for(const f of['units.js','scene.js'])await p.addScriptTag({path:path.join(__dirname,f)});
const s=await p.evaluate(()=>{
 const N=256,K=108,COLS=6,T2=Math.PI*2,INK='#0d0f12',GOLD='#ffd34d',CREAM='#f4ead2',TEAL='#7ff0e4',PURP='#c3a0ff',BOLT='#ffe169';
 const c=document.createElement('canvas');c.width=N*COLS;c.height=N*3;const g=c.getContext('2d');g.lineCap=g.lineJoin='round';
 let n=0;const cell=f=>{g.save();g.beginPath();g.rect(n%COLS*N,Math.floor(n/COLS)*N,N,N);g.clip();g.translate((n%COLS+.5)*N,(Math.floor(n/COLS)+.5)*N);g.scale(K,K);f(new Pen(g,'ember'));g.restore();n++};
 const line=(P,col,w,ink=.05)=>{for(const[k,l]of ink?[[INK,w+ink*2],[col,w]]:[[col,w]]){g.beginPath();P.forEach(q=>g.lineTo(...q));g.strokeStyle=k;g.lineWidth=l;g.stroke()}};
 const circ=(r,col,w,ink=.03)=>{for(const[k,l]of[[INK,w+ink*2],[col,w]]){g.beginPath();g.arc(0,0,r,0,7);g.strokeStyle=k;g.lineWidth=l;g.stroke()}};
 const poly=(P,col,lw=.06)=>{g.beginPath();P.forEach(q=>g.lineTo(...q));g.closePath();if(lw){g.strokeStyle=INK;g.lineWidth=lw;g.stroke()}g.fillStyle=col;g.fill()};
 const star=(r,k,col,q,lw)=>poly([...Array(k*2)].map((_,i)=>{const a=i*Math.PI/k-Math.PI/2,s=i%2?r*q:r;return[Math.cos(a)*s,Math.sin(a)*s]}),col,lw);
 const R=rng(5),RND=[...Array(60)].map(()=>R());
 // the seeded cracks of the approved mock
 const CR=[...Array(9)].map((_,i)=>{const a=i*T2/9+RND[i]*.4,P=[[0,0]];for(let k=1;k<5;k++){const r=k/4*(.72+RND[i+10]*.28),b=a+(RND[i*4+k]-.5)*.5;P.push([Math.cos(b)*r,Math.sin(b)*r])}return P});
 cell(p=>{const sh=q=>w=>{w.moveTo(-q,-.75*q);w.quadraticCurveTo(0,-1.1*q,q,-.75*q);w.quadraticCurveTo(q,.35*q,0,1.05*q);w.quadraticCurveTo(-q,.35*q,-q,-.75*q);w.closePath()};p.sh(sh(1),'gold',{b:1,lw:.12});p.sh(sh(.74),'red',{flat:1,lw:.08});p.bar(0,-.55,0,.5,.13,'gold');p.bar(-.42,-.2,.42,-.2,.13,'gold')}); // SHIELD
 cell(()=>{const q=g.createRadialGradient(0,0,.45,0,0,1);q.addColorStop(0,hexA(TEAL,.03));q.addColorStop(1,hexA(TEAL,.5));g.fillStyle=q;g.beginPath();g.arc(0,0,1,0,7);g.fill();circ(1,TEAL,.075,.045);for(const[k,w]of[[INK,.17],['#fff',.09]]){g.beginPath();g.arc(0,0,.74,-2.8,-1.95);g.strokeStyle=k;g.globalAlpha=k==INK?.5:1;g.lineWidth=w;g.stroke()}}); // BUBBLE
 cell(()=>{const H=[...Array(6)].map((_,i)=>[Math.cos(i*T2/6),Math.sin(i*T2/6)]);g.strokeStyle='#eafffc';g.lineWidth=.08;for(const h of H){g.beginPath();g.moveTo(h[0]*.45,h[1]*.45);g.lineTo(...h);g.stroke()}g.beginPath();H.forEach(h=>g.lineTo(h[0]*.45,h[1]*.45));g.closePath();g.stroke();g.beginPath();g.arc(0,0,1,0,7);g.fillStyle='rgba(200,255,250,.35)';g.fill()}); // FACETS
 cell(()=>{g.fillStyle=hexA('#4b3670',.45);g.beginPath();g.arc(0,0,1,0,7);g.fill();circ(1,PURP,.05,.018);circ(.8,hexA(PURP,.7),.018,.01);for(let i=0;i<12;i++){const b=i*T2/12,q=i%3?.9:.84;line([[Math.cos(b)*q,Math.sin(b)*q],[Math.cos(b)*.95,Math.sin(b)*.95]],i%3?PURP:GOLD,i%3?.03:.058,.02)}}); // CLOCK
 const hand=(l,w)=>()=>poly([[w,0],[0,-l],[-w,0],[0,.14]],GOLD,.045);
 cell(hand(.5,.075));cell(hand(.76,.052)); // HOUR, MINUTE
 const trail=(w0,col)=>()=>{const m=26,P=[],Q=[];for(let i=0;i<=m;i++){const b=-Math.PI/2-i*.07,w=(1-i/m)*w0;P.push([Math.cos(b)*.96,Math.sin(b)*.96]);Q.unshift([Math.cos(b)*(.96-w),Math.sin(b)*(.96-w)])}poly([...P,...Q],col,.055);const e=P.slice(0,17);poly([...e,...e.map((p,i)=>[p[0]+(Q[m-i][0]-p[0])*.32,p[1]+(Q[m-i][1]-p[1])*.32]).reverse()],'#fffbe6',0)};
 cell(trail(.26,GOLD));cell(trail(.15,CREAM)); // TRAIL, TRAIL2: the tip points up, the tail lies behind a turn to the right
 cell(()=>{for(const P of CR)line(P,INK,.075,0)});cell(()=>{for(const P of CR){line(P,'#c8441c',.045,0);line(P,'#ffb04a',.02,0)}}); // CRACK, CRACK_HOT
 cell(()=>{g.fillStyle=hexA('#17130f',.8);g.beginPath();for(let k=0;k<18;k++){const a=k*T2/18,r=k%2?.6:.8+RND[k]*.2;g.lineTo(Math.cos(a)*r,Math.sin(a)*r)}g.fill()}); // SCORCH
 cell(p=>{p.poly([[-.9,.2],[-.5,-.7],[.3,-.9],[.9,-.2],[.6,.7],[-.3,.85]],'stone',{lw:.24});p.ln(-.4,-.5,.1,-.1,.13)}); // ROCK
 cell(()=>{circ(.74,'#ff3b30',.075,.035);for(let i=0;i<4;i++){const a=i*T2/4;line([[Math.cos(a)*.52,Math.sin(a)*.52],[Math.cos(a)*.98,Math.sin(a)*.98]],'#ff3b30',.075,.035)}}); // AIM
 cell(()=>{star(1,9,BOLT,.45,.1);star(.6,9,'#fff',.45,0)});cell(()=>star(1,4,'#fff6c8',.3,.12)); // FLASH, SPARKLE
 cell(()=>{poly([[0,-1],[.52,0],[0,1],[-.52,0]],'#d6fffa',.1);poly([[0,-1],[0,1],[-.52,0]],'#a4ebe4',0)}); // CRYSTAL
 // BEAM: fills the whole cell, soft at both sides
 cell(()=>{const e=N/K/2,q=g.createLinearGradient(-e,0,e,0);q.addColorStop(0,hexA(GOLD,0));q.addColorStop(.28,hexA(GOLD,.35));q.addColorStop(.5,'rgba(255,248,214,.95)');q.addColorStop(.72,hexA(GOLD,.35));q.addColorStop(1,hexA(GOLD,0));g.fillStyle=q;g.fillRect(-e,-e,2*e,2*e)});
 cell(()=>star(1,5,GOLD,.45,.2)); // BADGE on the banner
 return c.toDataURL('image/png')});
fs.writeFileSync(path.join(__dirname,'../../game/art/powers.png'),Buffer.from(s.split(',')[1],'base64'));await b.close()})()
