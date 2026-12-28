// Draws the nine places from code: node tools/art/bake_places.js [data] [things] [life] [walls] [arenas]  (needs Playwright + Chromium; nothing = all)
// data   -> game/data/layouts.json (paths, gates, tower clearings of the 90 maps) and game/data/places/<place>.json (what stands where)
// things -> game/art/places/<place>[_snow|_ash|_leaves].webp, with the cells in game/data/places/<place>.json
// life   -> birds, butterflies, duck: game/art/places/life.webp; walls -> the castle in the stones of each place; cells in game/data/places/life.json
// arenas -> the fields of the three events: art/places/siege.webp, horde.webp (Ground.ARENAS) and art/hunt_crater.webp, hunt_floor.webp (HuntView)
// Drawings: places/ambientes.js (things, ground as Wesley approved it), caminhos.js (paths), arenas.js (events), page.js (sheets).
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),R=path.join(__dirname,'../..'),G=path.join(R,'game'),P=path.join(__dirname,'places');
const ONLY=process.argv.slice(2),want=n=>!ONLY.length||ONLY.includes(n),J=f=>JSON.parse(fs.readFileSync(f)),url=(f,m='png')=>`data:image/${m};base64,`+fs.readFileSync(f).toString('base64');
const K=36;// px per S of the sprites: a phone 1080 px wide shows about 30, one with 1440 px about 40
const MANY={oak:6,tree:5,pine:4,bush:4,plank:3,skull:2,wreck:2},SKIES={campos:['snow'],floresta:['snow','leaves'],montanha:['snow'],lava:['ash']};
const open=exports.open=async()=>{const b=await chromium.launch(),p=await b.newPage();p.on('pageerror',e=>{console.error(e.stack);process.exitCode=1});await p.goto('about:blank');
 for(const f of['units.js','evo.js','evo_towers.js','scene.js'])await p.addScriptTag({path:path.join(__dirname,f)});
 const wrap=(f,out)=>p.addScriptTag({content:'(()=>{'+fs.readFileSync(path.join(P,f),'utf8')+`;${out}})()`});await wrap('gates.js','window.bones=bones');await wrap('drummer.js','window.novo=novo');
 const m=J(G+'/data/atlas.json'),B=J(G+'/data/balance.json');
 await p.evaluate(async([L,A,im,ev,hb])=>{const load=u=>new Promise(r=>{const i=new Image;i.onload=()=>r(i);i.src=u});window.LAYOUTS=L;window.ATL=A;window.EVB=ev;window.HB=hb;window.IMG={};for(const k in im)IMG[k]=await load(im[k])},[J(P+'/old_layouts.json'),{banners:m.banners,fire:m.fire},{banners:url(G+'/art/banners.png'),fire:url(G+'/art/fire.png'),bosses:url(G+'/art/hunt_bosses.png')},B.events,J(G+'/data/hunt_atlas.json')]);
 for(const f of['caminhos.js','ambientes.js','page.js','arenas.js'])await p.addScriptTag({path:path.join(P,f)});return[b,p]};
const save=(f,d)=>fs.writeFileSync(path.join(G,'art/places',f),Buffer.from(d.split(',')[1],'base64'));
if(require.main===module)(async()=>{const[b,p]=await open(),places=await p.evaluate(()=>Object.keys(AMB.A)),file=k=>path.join(G,'data/places',k+'.json');
 for(const d of['art/places','data/places'])fs.mkdirSync(path.join(G,d),{recursive:true});
 if(want('data')){const layouts=[],made={},todo=[...places];
  // four browsers side by side: about half a second per map
  await Promise.all([0,1,2,3].map(async()=>{const[b2,q]=await open();await q.evaluate(()=>{AMB.wide=true});for(let k;k=todo.shift();){made[k]=[];for(let v=0;v<10;v++)made[k].push(await q.evaluate(([k,v,s])=>mapData(k,v,s),[k,v,v?19:1080/34]))}await b2.close()}));
  for(const k of places){const maps=made[k];layouts.push(...maps.map(m=>m.layout));
   // few variants of each thing: the most used ones stand in for the others
   const use={},size={};for(const m of maps)for(const[n,,,s,v]of m.items){(use[n]=use[n]||{})[v]=(use[n][v]||0)+1;size[n]=Math.max(size[n]||0,s)}
   const sprites=[],at={};for(const n of Object.keys(use).sort()){const vs=Object.keys(use[n]).map(Number).sort((a,b)=>use[n][b]-use[n][a]||a-b),keep=vs.slice(0,MANY[n]||4);for(const v of keep){at[n+v]=sprites.length;sprites.push([n,v,size[n]])}for(const v of vs)if(!keep.includes(v))at[n+v]=at[n+keep[v%keep.length]]}
   const old=fs.existsSync(file(k))?J(file(k)):{};
   fs.writeFileSync(file(k),JSON.stringify({sprites,cells:old.cells||{},maps:maps.map(m=>({...m.scene,items:m.items.map(([n,x,y,s,v,a,l])=>{const o=[at[n+v],+x.toFixed(2),+y.toFixed(2),+s.toFixed(2)];if(a!==undefined)o.push(+a.toFixed(3),+(l===undefined?1:l).toFixed(2));return o})}))}));
   console.log(k,sprites.length,'sprites',maps.map(m=>m.items.length+'/'+m.layout.clear.length).join(' '))}
  fs.writeFileSync(path.join(G,'data/layouts.json'),'[\n'+layouts.map(l=>JSON.stringify(l)).join(',\n')+'\n]\n')}
 if(want('things')){const sw=await p.evaluate(()=>AMB.SWAY),few=places.filter(k=>ONLY.includes(k));for(const k of few.length?few:places){const D=J(file(k));D.sway=D.sprites.map(q=>sw[q[0]]||0);D.cells={};for(const sky of['clear',...(SKIES[k]||[])]){const[d,c,size]=await p.evaluate(([k,s,l,K])=>sheet(k,s,l,K,1024),[k,sky,D.sprites,K]);const n=k+(sky=='clear'?'':'_'+sky);save(n+'.webp',d);D.cells[sky]=c;console.log(n,size.join('x'),fs.statSync(path.join(G,'art/places',n+'.webp')).size>>10,'KB')}fs.writeFileSync(file(k),JSON.stringify(D))}}
 const META=path.join(G,'data/places/life.json'),meta=fs.existsSync(META)?J(META):{};
 if(want('life')){const[d,m]=await p.evaluate(()=>life());save('life.webp',d);meta.life=m}
 if(want('walls')){const[d,m]=await p.evaluate(([l,K])=>walls(l,K),[[...places.map(k=>[k]),...Object.entries(SKIES).flatMap(([k,l])=>l.filter(s=>s!='leaves').map(s=>[k,s]))],32]);save('walls.webp',d);meta.walls=m}
 fs.writeFileSync(META,JSON.stringify(meta));
 if(want('arenas'))for(const[k,area,Z,f,floor]of[['siege',[-10,-10,38,46],30,'places/siege.webp'],['horde',[-5,-6,42,52],30,'places/horde.webp'],['hunt',[-5,-4,28,29],48,'hunt_crater.webp'],['hunt',[1.8,5.2,14.4,14.4],56,'hunt_floor.webp',true]]){const d=await p.evaluate(([k,area,Z,floor])=>{const c=document.createElement('canvas');c.width=Math.round(area[2]*Z);c.height=Math.round(area[3]*Z);ARENA[k][0](c,Z,{area,floor});return c.toDataURL('image/webp',.92)},[k,area,Z,floor]);save('../'+f,d);console.log(f,fs.statSync(path.join(G,'art',f)).size>>10,'KB')}
 // Godot packs these pictures as WebP with a little loss: about a fifth of the size
 for(const f of [...fs.readdirSync(path.join(G,'art/places')).filter(f=>f.endsWith('.webp')).map(f=>'places/'+f),'hunt_crater.webp','hunt_floor.webp']){const i=path.join(G,'art',f+'.import');if(!fs.existsSync(i))fs.writeFileSync(i,`[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://art/${f}"\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/lossy_quality=0.9\nmipmaps/generate=true\nmipmaps/limit=-1\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\ndetect_3d/compress_to=0\n`)}
 await b.close()})();
