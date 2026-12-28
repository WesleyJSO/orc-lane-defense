// The orc drummer facing the player's castle (down). Drawn for that side, never turned: light from above, the drum's side in front.
// q: '' standing, 'wind' sticks up, 'hit' sticks on the skin
const tamb=(p,x,y,a,b,h,o={})=>{const g=p.g;p.sh(g=>{g.moveTo(x-a,y);g.lineTo(x-a*.94,y+h);g.ellipse(x,y+h,a*.94,b,0,Math.PI,0,true);g.lineTo(x+a,y);g.closePath()},'rust',{cy:y+h*.55,b:.5});
 g.save();g.lineJoin='round';g.strokeStyle='#e4ddc8';g.lineWidth=.07;g.beginPath();const n=o.n||5;for(let i=0;i<=n*2;i++){const t=Math.PI*(1-(i+.0)/(n*2)),X=x+a*.93*Math.cos(t),s=b*Math.sin(t);g[i?'lineTo':'moveTo'](X,y+s+(i%2?h*.86:h*.2))}g.stroke();g.restore();
 p.ell(x,y,a,b,'bone');p.ell(x,y+.01,a*.34,b*.34,'red',{flat:1,lw:.07})};
const pau=(p,d,hx,hy,tx,ty,skin='orc')=>{p.bar(d*hx,hy,d*tx,ty,.13,'wood');p.circ(d*tx,ty,.16,'bone',{flat:1});p.circ(d*hx,hy,.24,skin,{flat:1})};
const braco=(p,d,sx,sy,hx,hy)=>p.bar(d*sx,sy,d*hx,hy,.26,'orc');
const presa=(p,y,r)=>{for(const d of[-1,1])p.poly([[d*.34*r/.5,y+.03],[d*.36*r/.5,y-.2],[d*.14*r/.5,y+.05]],'bone',{lw:.08})};
const rosto=(p,y,r)=>{for(const d of[-1,1])p.poly([[d*r*.72,y-.12],[d*(r+.5),y-.3],[d*r*.8,y+.24]],'orc');p.circ(0,y,r,'orc');
 for(const d of[-1,1])p.circ(d*r*.4,y+r*.1,.11,'bolt',{flat:1,lw:.07});p.ln(-r*.68,y-r*.22,-.07,y+r*.0,.13);p.ln(r*.68,y-r*.22,.07,y+r*.0,.13);p.ln(-r*.34,y+r*.68,r*.34,y+r*.68,.08);presa(p,y+r*.74,r)};
const pes=(p,x,y)=>{for(const d of[-1,1])p.ell(d*x,y,.27,.24,'orcD',{flat:1})};
const NOVO={
 D(p,q){const w=q=='wind',h=q=='hit';p.ell(0,-.2,1.05,.58,'orc');p.ln(-.72,-.5,.62,.17,.2,'leather');
  tamb(p,0,1.0,1.04,.62,.6,{n:6});for(const d of[-1,1])p.poly([[d*.32,-.3],[d*.92,-.24],[d*.35,.08]],'orc');p.circ(0,-.1,.48,'orc');for(const d of[-1,1])p.poly([[d*.32,.24],[d*.21,.6],[d*.08,.32]],'bone',{lw:.09});
  for(const d of[-1,1])pau(p,d,w?1.18:1.02,w?-.12:.2,w?.88:.36,w?.62:h?1.1:.98)},
 A(p,q){const w=q=='wind',h=q=='hit';pes(p,.42,.2);p.ell(0,-.12,1.05,.58,'orc');p.ln(-.72,-.42,.62,.25,.2,'leather');
  tamb(p,0,1.0,.84,.52,.34);for(const d of[-1,1])p.poly([[d*.32,-.22],[d*.9,-.16],[d*.35,.16]],'orc');p.circ(0,-.02,.47,'orc');for(const d of[-1,1])p.poly([[d*.3,.32],[d*.19,.66],[d*.07,.4]],'bone',{lw:.09});
  for(const d of[-1,1])pau(p,d,w?1.12:.98,w?-.02:.26,w?.72:.32,w?.86:h?1.12:1.0)},
 B(p,q){const w=q=='wind',h=q=='hit',b=h?.05:w?-.05:0;pes(p,.42,1.22);p.ell(0,.42,.88,.74,'orc');p.ln(-.6,-.02,.55,.6,.2,'leather');
  tamb(p,0,.72,.74,.36,.42);rosto(p,-.42+b,.56);
  for(const d of[-1,1]){const hx=w?1.12:.98,hy=w?-.12:.42;braco(p,d,.78,.12,hx,hy);pau(p,d,hx,hy,w?.72:.3,w?-.62:h?.78:.6)}},
 C(p,q){const w=q=='wind',h=q=='hit',b=h?.06:w?-.05:0;p.ell(0,.12,1.02,.66,'orc');p.ln(-.7,-.2,.65,.3,.2,'leather');
  tamb(p,0,.86,1.0,.48,.62,{n:6});rosto(p,-.5+b,.56);
  for(const d of[-1,1]){const hx=w?1.2:1.04,hy=w?-.3:.3;braco(p,d,.86,-.02,hx,hy);pau(p,d,hx,hy,w?.86:.36,w?-.85:h?.92:.72)}}};
function novo(g,k,q,x,y,r){const p=new Pen(g,'ember');g.save();g.translate(x,y);g.scale(r,r);g.fillStyle='rgba(13,15,18,.42)';g.beginPath();g.ellipse(.14,k=='D'?1.25:k=='A'?.55:k=='B'?1.05:1.2,1.2,k=='A'?1.0:.62,0,0,7);g.fill();NOVO[k](p,q);g.restore()}
function hoje(g,q,x,y,r){unit(g,'ember','drummer',x,y,r,Math.PI,{pose:q})}
