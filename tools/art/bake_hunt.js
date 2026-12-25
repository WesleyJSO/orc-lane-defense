// Draws the Warlord Hunt pictures from code: node tools/art/bake_hunt.js  (needs Playwright + Chromium)
// -> game/art/hunt_crater.png, hunt_floor.png, hunt_bosses.png + game/data/hunt_atlas.json. Drawings in hunt.html.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),G=path.join(__dirname,'../../game');
(async()=>{const b=await chromium.launch(),p=await b.newPage();p.on('pageerror',e=>{console.error(e.stack);process.exitCode=1});p.on('console',m=>console.log(m.text()));
await p.goto('file://'+path.join(__dirname,'hunt.html'));
const png=(n,d)=>fs.writeFileSync(path.join(G,'art/hunt_'+n+'.png'),Buffer.from(d.split(',')[1],'base64'));
const pads=JSON.parse(fs.readFileSync(G+'/data/balance.json')).events.hunt.pads;
png('crater',await p.evaluate(a=>crater(a),pads));png('floor',await p.evaluate(()=>window.floor()));
const[d,m]=await p.evaluate(()=>bosses());png('bosses',d);fs.writeFileSync(G+'/data/hunt_atlas.json',JSON.stringify(m));await b.close()})()
