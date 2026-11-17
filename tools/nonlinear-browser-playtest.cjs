const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH || 'playwright');
const fs=require('node:fs/promises');const path=require('node:path');const assert=require('node:assert/strict');
(async()=>{const out=path.resolve(process.env.TEST_OUTPUT || '.playtest');await fs.mkdir(out,{recursive:true});const b=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});const c=await b.newContext({viewport:{width:1440,height:900}});const p=await c.newPage();const errors=[],logs=[];p.setDefaultTimeout(10000);p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error')logs.push(m.text())});
const state=()=>p.locator('canvas').getAttribute('data-game-state').then(JSON.parse);const shot=async n=>{await p.waitForTimeout(200);await p.screenshot({path:path.join(out,n+'.png')});};const choose=async n=>{for(let i=0;i<n;i++)await p.keyboard.press('Tab');await p.keyboard.press('Enter');await p.waitForTimeout(150)};const walk=async(k,ms)=>{await p.keyboard.down(k);await p.waitForTimeout(ms);await p.keyboard.up(k);await p.waitForTimeout(100)};
async function go(axis,target){console.log("GO",axis,target);for(let i=0;i<100;i++){const v=(await state()).position[axis];if(Math.abs(v-target)<0.1)return;const a=(await state()).yaw;const directions={w:[-Math.sin(a),-Math.cos(a)],s:[Math.sin(a),Math.cos(a)],d:[Math.cos(a),-Math.sin(a)],a:[-Math.cos(a),Math.sin(a)]};const k=Object.keys(directions).sort((l,r)=>directions[r][axis===0?0:1]*Math.sign(target-v)-directions[l][axis===0?0:1]*Math.sign(target-v))[0];await walk(k,Math.min(100,Math.max(20,Math.abs(v-target)*220)));await p.waitForTimeout(150);}throw Error('Navigation failed '+axis+' -> '+target+' '+JSON.stringify(await state()));}
let mx=0,my=0;async function turn(yaw,pitch){for(let attempt=0;attempt<3;attempt++){await p.waitForTimeout(150);const v=await state();if(Math.abs(v.yaw-yaw)<0.025&&Math.abs(v.pitch-pitch)<0.025)return;mx+=(v.yaw-yaw)/0.002;my+=(v.pitch-pitch)/0.002;await Promise.race([p.mouse.move(mx,my),new Promise((_,reject)=>setTimeout(()=>reject(Error("Mouse event timed out")),5000))]);await p.waitForTimeout(200);}const got=await state();assert(Math.abs(got.yaw-yaw)<0.05,'Mouse yaw failed '+JSON.stringify(got));}
async function pick(label){const labels=(await state()).choices;const i=labels.indexOf(label);assert(i>=0,'Missing choice '+label+' '+JSON.stringify(labels));await choose(i);}
async function doc(id){
 await turn(0,-.1);
 await go(0,-5.3);await go(2,.0);
 if(id==='file'){await go(2,5.4);await go(0,-8.5);await turn(0,-.32);}
 else if(id==='sample'){await go(2,-2.3);await go(0,-7.35);await go(2,-4);await turn(0,-.4);}
 else if(id==='lab'){await go(0,-10);await go(2,-.5);await turn(Math.PI/2,-.28);}
 else{await go(0,3.05);await go(2,5.2);await go(0,{transfer:-.6,access:3.9,duty:8.4}[id]);await turn(0,-.31);}
 await p.keyboard.press('e');await p.waitForTimeout(250);assert.match((await state()).dialog,/PAGE 1/);await shot('doc-'+id);
 while((await state()).choices.includes('Next page'))await pick('Next page');
 await pick('Record document and close');assert((await state()).evidence.includes(id));
 // Leave desks along the same clear route used to approach.
 await turn(0,-.1);
 if(['transfer','access','duty'].includes(id)){await go(0,3.05);await go(2,0);}else if(id==='sample'){await go(2,-2.3);await go(0,-5.3);}else if(id==='file'){await go(0,-5.3);}else await go(0,-5.3);
}
async function npc(id){await turn(0,0);await go(0,-5.3);await go(2,-.4);await go(0,{batista:1.3,debra:6.5,doakes:9,masuka:-6}[id]);if(id==='debra')await turn(Math.PI,0);await p.keyboard.press('e');await p.waitForTimeout(200);assert.match((await state()).dialog,/BATISTA|DEBRA|DOAKES|MASUKA/);}
let local;try{
 if(process.argv.includes('--serve-local'))local=await require('./test-server.cjs').start();
 await p.goto(local?.url||process.argv.slice(2).find(v=>/^https?:/.test(v))||'http://127.0.0.1:8910/');
 await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});
 await choose(0);
 const wrong=process.argv.includes('--wrong');
 for(const id of (wrong?['access','duty','transfer','lab','sample','file']:['lab','transfer','file','sample']))await doc(id);
 await npc('doakes');assert((await state()).choices.includes('Question the intact seal and route'));await pick('Ask what you personally observed');await pick('End conversation');
 if(wrong){await p.keyboard.press('j');await pick('File allegation: Voss deliberately diverted the sample');assert.equal((await state()).trust,0);await pick('Review notebook');await pick('Close notebook');}
 await p.keyboard.press('j');await pick('Compare dispatch and intake');await pick('Compare analysis and transport');
 assert.match((await state()).body,/CONFIRMED RECORDS/);assert.match((await state()).body,/INTERPRETATIONS/);await shot('notebook');
 assert(!(await state()).body.includes('storage write failed'),'Successful checkpoint must not show a false save warning');
 await pick('Hypothesis: clerical error and authorized rerouting');await pick('Review notebook');await pick('Close notebook');
 if(wrong){await npc('batista');assert(!(await state()).choices.includes('Submit the supported finding'));await pick('End conversation');await p.keyboard.press('j');await pick('Compare access, duty and witness');await pick('Close notebook');await npc('batista');await pick('Correct the unsupported allegation');assert.equal((await state()).trust,1);await pick('End conversation');}
 // Read the actual durable checkpoint, without injecting game or mission state.
 const checkpoint=await p.evaluate(()=>JSON.parse(localStorage.getItem('homicidal-tendencies-godot.case.v2')));
 assert.equal(checkpoint.stage,4);assert.equal(checkpoint.trust,wrong?1:2);assert.equal(checkpoint.corrected,wrong);
 await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert.equal((await state()).stage,4);assert.equal((await state()).trust,wrong?1:2);await choose(0);
 await npc('batista');await pick('Submit the supported finding');assert.equal((await state()).stage,5);await shot('complete');await pick('End conversation');await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert.equal((await state()).stage,5);assert.equal((await state()).corrected,wrong);
 if(process.argv.includes('--exercise-roundtrip')){
  const completed=await state();await pick('Archive stealth exercise');await pick('Enter exercise');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard,{},{timeout:30000});
  await p.keyboard.press('Escape');await p.waitForTimeout(200);await pick('Return to Miami Metro');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='metro');
  assert.equal((await state()).stage,5);assert.deepEqual((await state()).evidence,completed.evidence);assert.equal((await state()).trust,completed.trust);
  await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 }
 assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);await fs.writeFile(path.join(out,'result.json'),JSON.stringify({wrong,final:await state(),errors,logs,physicalInput:true},null,2));console.log('NONLINEAR CASE PASS',wrong?'recovery':'clean');
}catch(e){console.error({errors,logs,state:await state().catch(()=>null)});await shot('failure');throw e;}finally{await p.evaluate(()=>document.exitPointerLock?.()).catch(()=>{});await c.close();await b.close();await local?.close();}})().catch(e=>{console.error(e);process.exitCode=1});
