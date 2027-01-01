// The loading screen's picture (picked by Wesley, 2026-12-24: basic troops at the gate, maxed ones at the front,
// lightning and cannon hitting the boss). No text: the title and the bar are drawn by game/scripts/loading.gd.
// scene.js = the painted battle from the art mocks. Run: node tools/art/opening.js -> game/art/opening.webp
const path=require('path'),fs=require('fs'),{chromium}=require('playwright');
const page=`<!doctype html><canvas id=c width=1080 height=2340></canvas><script src="file://${__dirname}/units.js"></script><script src="file://${__dirname}/evo.js"></script><script src="file://${__dirname}/scene.js"></script><script>
RAD.warden=.78;const P2=Math.PI,HERO=['captain','ranger','chaplain','warlord','sharpshooter','sage','champion','stormcaller','oracle','warden'];
let RATE=142.5,cur=5,mode=1980,q=1;const rnd=()=>{q=(q*16807)%2147483647;return q/2147483647};
for(const id in EV){const f=U[id],z=HERO.includes(id)?.78:.9;U[id]=p=>{p.g.save();p.g.scale(z,z);cur?EV[id](p,cur):f(p);p.g.restore()}}
// look of each troop: any (mode 0), or basic at the wall and maxed at the front (mode 1)
const u0=unit;unit=(g,sty,id,x,y,...r)=>{cur=HERO.includes(id)?5:mode?Math.max(0,Math.min(5,Math.round((mode-y)/RATE+rnd()*1.2-.6))):[0,0,0,1,2,3,5,5][Math.floor(rnd()*8)];if(id=='cannon'&&mode)r[1]=-Math.PI/2;u0(g,sty,id,x,y,...r)};
TH.ember.night=.5;TH.ember.floor='#747c86';TH.ember.floor2='#666f79';
LANES.push([[-2,4.6,13.4],[8,4.6,13.4],[12,4.2,13.8],[16,4.6,13.2],[21,4.2,13.8],[26,4.6,13.4],[29.5,3.4,14.6],[40,2.4,15.6]]);
LANES.push([[-2,4,14],[9,4,14],[13,2.4,15.6],[24,2.2,15.8],[28,3.4,14.6],[40,2.4,15.6]]);
LANES.push([[-2,3,15],[12,2.6,15.4],[22,1.8,16.2],[29,1.2,16.8],[40,1,17]]);
const T1=['swordsman','shield','knight','berserker','spearman'],T2=['militia','archer','crossbow','mage','slinger','swordsman','spearman'],O=['grunt','grunt','grunt','goblin','orc_archer','brute','shield_orc','shaman'];
const FRONT=['swordsman','shield','knight','berserker','spearman','militia'],MIX=['militia','militia','archer','archer','spearman','spearman','swordsman','swordsman','shield','crossbow','mage','slinger','berserker','knight'];
// the cannon's shot at the boss: flash and smoke at the muzzle, ball with a trail
function shot(cv){const g=cv.getContext('2d'),k=cv.height/36,X=x=>(cv.width-18*k)/2+x*k,Y=y=>y*k,c=(x,y,r,f,l=.11)=>{g.beginPath();g.arc(X(x),Y(y),r*k,0,7);g.fillStyle=f;g.fill();if(l){g.lineWidth=l*k;g.strokeStyle='#0d0f12';g.stroke()}};
 const q=g.createRadialGradient(X(14.2),Y(12),0,X(14.2),Y(12),2.6*k);q.addColorStop(0,'rgba(255,180,80,.55)');q.addColorStop(1,'rgba(255,150,50,0)');g.fillStyle=q;g.fillRect(X(11),Y(9),7*k,6*k);
 for(const[x,y,r]of[[14.5,11.5,.36],[14.6,12.55,.38],[14.1,11.2,.24],[14.15,12.85,.25]])c(x,y,r,'#8d949c');
 g.beginPath();for(let i=0;i<14;i++){const a=i/14*6.283+Math.PI,r=i%2?.32:(i==0?1.15:.75);g[i?'lineTo':'moveTo'](X(14.2+Math.cos(a)*r),Y(12+Math.sin(a)*r))}g.closePath();g.fillStyle='#f5923a';g.fill();g.lineJoin='round';g.lineWidth=.13*k;g.strokeStyle='#0d0f12';g.stroke();c(14.2,12,.24,'#ffe27a',0);
 const t=g.createLinearGradient(X(12.5),0,X(13.4),0);t.addColorStop(0,'rgba(255,200,110,.95)');t.addColorStop(1,'rgba(255,170,70,0)');g.fillStyle=t;g.beginPath();g.moveTo(X(12.5),Y(11.8));g.lineTo(X(13.5),Y(12));g.lineTo(X(12.5),Y(12.3));g.fill();
 c(12.45,12.05,.3,'#3a4048',.12);c(12.36,11.95,.09,'#aeb7c2',0)}
const S={lane:5,seed:9,uk:1.8,mode:1320,fires:[],deco:22,towers:[['lightning',1.9,12,1.45],['cannon',16.1,12,1.45]],
 fixed:[['champion',9,17.8,0,1],['warboss',9,12.2,P2,.95]],
 groups:[[FRONT,16,18.6,10,0,1],[MIX,18.6,30.4,60,0,1],[O,-1,14.8,58,P2,1]],hits:[[5.4,15.4,.7],[9,14.7,.9],[12.6,15.4,.7]],shot:1,blasts:[[11.1,12.3,.95]],zaps:[[[2.4,11.4],[4.8,12.7],[7.6,11.9]]],arrows:[[11.6,13.8,-.2]]};
S.sty='ember';q=S.seed*77;scene(c,S);shot(c)</script>`;
(async()=>{const b=await chromium.launch({args:['--allow-file-access-from-files']}),p=await b.newPage(),f=path.join(require('os').tmpdir(),'opening.html');
p.on('pageerror',e=>{throw e});fs.writeFileSync(f,page);await p.goto('file://'+f);
const u=await p.evaluate(()=>c.toDataURL('image/webp',.9));
fs.writeFileSync(path.join(__dirname,'../../game/art/opening.webp'),Buffer.from(u.split(',')[1],'base64'));await b.close()})();
