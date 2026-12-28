// Draws every sprite atlas of the game from code: node tools/art/bake.js  (needs Playwright + Chromium)
// Only some of them: node tools/art/bake.js towers props icons  (units poses towers props base fire banners melee drummer gate stages tower_stages icons)
// units.js = top-down unit and tower drawings, evo.js and evo_towers.js = their evolved looks (stages), icons.js = SVG icons, bake.html = props, wall, ground patterns.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const {FLAT}=require('./icons.js'),OUT=path.join(__dirname,'../../game/art');
const ONLY=process.argv.slice(2),want=n=>!ONLY.length||ONLY.includes(n);
(async()=>{const b=await chromium.launch(),p=await b.newPage();p.on('pageerror',e=>{console.error(e.stack);process.exitCode=1});
await p.goto('file://'+path.join(__dirname,'bake.html'));fs.mkdirSync(OUT,{recursive:true});
const png=(n,d)=>fs.writeFileSync(path.join(OUT,n+'.png'),Buffer.from(d.split(',')[1],'base64')),ATLAS=path.join(OUT,'../data/atlas.json'),meta=ONLY.length?JSON.parse(fs.readFileSync(ATLAS)):{};
for(const n of['units','poses','towers','props','base','fire','banners','melee','drummer','gate'].filter(want)){const[d,m]=await p.evaluate(n=>window[n](),n);png(n,d);meta[n]=m}
// art/stages/<unit>.png: troops in 112 px cells, heroes (drawn bigger) in 160 px cells
if(want('stages')){fs.mkdirSync(path.join(OUT,'stages'),{recursive:true});meta.stages={};const HEROES=['captain','ranger','chaplain','warlord','sharpshooter','sage','champion','stormcaller','oracle','warden'];
for(const id of await p.evaluate(()=>stageIds())){const[d,m]=await p.evaluate(([id,S])=>stage(id,S),[id,HEROES.includes(id)?160:112]);png('stages/'+id,d);meta.stages[id]=m}}
// art/stages/<tower>.png: towers with stars, one picture per layer (Art.draw_tower)
if(want('stages')||want('tower_stages')){fs.mkdirSync(path.join(OUT,'stages'),{recursive:true});for(const id of await p.evaluate(()=>towerIds())){const[d,m]=await p.evaluate(id=>towerStage(id),id);png('stages/'+id,d);meta.stages[id]=m}}
if(want('fire'))png('fire_blue',await p.evaluate(()=>fire_blue()));
for(const n of['pattern','noise'])png(n,await p.evaluate(n=>window[n](),n));
png('button',await p.evaluate(()=>button(false)));png('button_down',await p.evaluate(()=>button(true)));
if(want('icons')){const svgs=Object.entries(FLAT).map(([k,v])=>[k,`<svg xmlns="http://www.w3.org/2000/svg" width="88" height="88" viewBox="-1 -1 50 50" stroke="#0d0f12" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" fill="none">${v[1]}</svg>`]);
const[d,m]=await p.evaluate(l=>icons(l),svgs);png('icons',d);meta.icons=m}
fs.writeFileSync(ATLAS,JSON.stringify(meta));await b.close()})()
