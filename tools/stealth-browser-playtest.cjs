// Physical-input checks. Canvas metadata is read-only; no gameplay methods or save state are injected.
const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH||'playwright');
const fs=require('node:fs/promises'),path=require('node:path'),assert=require('node:assert/strict');
const partialStorageFailure=process.argv.includes('--partial-storage-failure');
const startupReadFailure=process.argv.includes('--startup-read-failure');
if(startupReadFailure&&(process.env.TEST_PROFILE||process.env.TEST_STORAGE_STATE||!process.argv.includes('--serve-local')||process.argv.slice(2).some(x=>!['--serve-local','--startup-read-failure'].includes(x)))){
 console.error('Startup read-fault test requires isolated fresh local export and no alternate route/profile/storage');process.exit(2);
}
if(partialStorageFailure&&(process.env.TEST_PROFILE||process.env.TEST_STORAGE_STATE||!process.argv.includes('--serve-local')||process.argv.slice(2).some(x=>!['--serve-local','--partial-storage-failure'].includes(x)))){
 console.error('Partial-storage fault test requires isolated fresh local export and no alternate route/profile/storage');process.exit(2);
}
(async()=>{
 const out=path.resolve(process.env.TEST_OUTPUT||'.stealth-playtest');await fs.mkdir(out,{recursive:true});
 const browser=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
 const context=await browser.newContext({viewport:{width:1440,height:900}}),p=await context.newPage();
 if(process.argv.includes('--storage-failure'))await context.addInitScript(()=>{const original=Storage.prototype.setItem;Storage.prototype.setItem=function(key,value){if(key.startsWith('homicidal-tendencies-godot.'))throw new DOMException('Simulated quota failure','QuotaExceededError');return original.call(this,key,value)}});
 if(partialStorageFailure)await context.addInitScript(()=>{
  const original=Storage.prototype.setItem;
  const fault={blocked:true,attempts:0};
  window.__syntheticSidecarQuotaFault=fault;
  Storage.prototype.setItem=function(key,value){
   if(key==='homicidal-tendencies-godot.social.v1'&&fault.blocked){fault.attempts++;throw new DOMException('Synthetic isolated social sidecar quota failure','QuotaExceededError');}
   return original.call(this,key,value);
  };
 });
 const errors=[],logs=[],samples=[];p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error')logs.push(m.text())});
 let lastSeen=false;const sightings=[];
 const state=async()=>{const v=JSON.parse(await p.locator('canvas').getAttribute('data-game-state'));samples.push(v.fps);if(v.location==='archive'&&v.social?.exercise_seen&&!lastSeen){const sighting={position:v.position,guard:v.guard};sightings.push(sighting);console.log('VISUAL RECORD',JSON.stringify(sighting))}lastSeen=!!v.social?.exercise_seen;return v};
 const wait=ms=>p.waitForTimeout(ms);
 const ready=()=>p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});
 const shot=async name=>{await wait(200);await p.screenshot({path:path.join(out,name+'.png')})};
 const choose=async label=>{const labels=(await state()).choices,i=typeof label==='number'?label:labels.indexOf(label);assert(i>=0,'Missing '+label+' in '+JSON.stringify(labels));for(let n=0;n<i;n++)await p.keyboard.press('Tab');await p.keyboard.press('Enter');await wait(200)};
 const walk=async(key,ms)=>{await p.keyboard.down(key);await wait(ms);await p.keyboard.up(key);await wait(120)};
 let mx=0,my=0;
 async function turn(yaw,pitch=0){for(let n=0;n<5;n++){const v=await state();if(Math.abs(v.yaw-yaw)<.025&&Math.abs(v.pitch-pitch)<.025)return;mx+=(v.yaw-yaw)/.002;my+=(v.pitch-pitch)/.002;await p.mouse.move(mx,my);await wait(200)}assert(Math.abs((await state()).yaw-yaw)<.05,'Camera rotation failed')}
 async function go(axis,target){console.log('GO',axis,target);for(let n=0;n<120;n++){const v=await state(),d=target-v.position[axis];if(Math.abs(d)<.1)return;const a=v.yaw,dirs={w:[-Math.sin(a),-Math.cos(a)],s:[Math.sin(a),Math.cos(a)],d:[Math.cos(a),-Math.sin(a)],a:[-Math.cos(a),Math.sin(a)]};const key=Object.keys(dirs).sort((l,r)=>dirs[r][axis===0?0:1]*Math.sign(d)-dirs[l][axis===0?0:1]*Math.sign(d))[0];await walk(key,Math.min(250,Math.max(25,Math.abs(d)*220)))}throw Error('Blocked route '+axis+' '+target+' '+JSON.stringify(await state()))}
 async function collision(){
  await choose(0);await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,1.3);await go(2,3);
  await walk('d',1600);assert((await state()).position[0]<1.8,'Walked through divider');
  await p.keyboard.press('c');await wait(250);assert((await state()).crouched);
  await p.keyboard.down('x');await walk('d',1000);let v=await state();assert(v.position[0]<1.8&&v.camera_position[0]<1.95,'Crouch/peek crossed divider');await p.keyboard.up('x');
  await p.keyboard.press('v');await turn(Math.PI/2,.3);await wait(250);v=await state();assert(v.third_person&&v.camera_position[0]<1.95,'Third-person camera entered divider');assert.equal(v.avatar_visible,false);await shot('divider-camera');
  await p.keyboard.press('v');await p.keyboard.press('c');await turn(0,0);await go(2,0);await go(0,-.6);await go(2,1.8);await walk('s',1500);assert((await state()).position[2]<2.32,'Walked through desk');await shot('desk-block');
  await go(2,0);await go(0,-5.3);await go(2,5.4);await walk('d',1600);assert((await state()).position[0]<-3.79,'Crossed glass');await shot('glass-block');
  await go(0,-5.3);await go(2,0);await go(0,11.9);await walk('d',1600);assert((await state()).position[0]<12.66,'Crossed external wall');
  await p.keyboard.press('v');await turn(Math.PI/2,0);await wait(250);assert((await state()).camera_position[0]<12.8,'Camera entered external wall');assert.equal((await state()).avatar_visible,false);await shot('wall-camera');
  await go(0,11);await until(v=>v.avatar_visible);await shot('clear-third-person');await p.keyboard.press('v');
  await go(0,11.5);await go(2,5);await turn(Math.PI,-.12);await p.keyboard.press('e');await wait(250);await go(2,8);await shot('doorway-pass');
  await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);return {collision:true,final:await state()};
 }
 async function until(predicate,timeout=60000){const start=Date.now();while(Date.now()-start<timeout){const v=await state();if(predicate(v))return v;await wait(150)}throw Error('State wait expired '+JSON.stringify(await state()))}
 async function archive(){
  await choose('Archive stealth exercise');await choose('Enter exercise');await until(v=>v.location==='archive'&&v.guard);
  const first=(await state()).guard.position;await wait(3500);let v=await state();assert(Math.hypot(v.guard.position[0]-first[0],v.guard.position[2]-first[2])>.2,'Observer failed to patrol');await shot('patrol');
  if(!process.argv.includes('--clean-only')){
  await turn(0,0);await p.keyboard.press('c');await until(v=>v.crouched);await go(0,5.7);await go(2,.95);
  await until(v=>v.guard.position[0]>3.5&&v.guard.position[2]<-1&&Math.cos(v.guard.yaw)<-.8,90000);
  assert(!(await state()).guard.visible,'Low cover should hide the crouched body');await shot('crouch-cover');
  await p.keyboard.press('c');await until(v=>!v.crouched&&v.guard.visible);await shot('standing-exposed');
  await p.keyboard.press('c');await until(v=>v.crouched&&!v.guard.visible);await go(2,1.6);await p.keyboard.press('c');await until(v=>!v.crouched);
  await turn(0,0);await go(0,0);await go(2,0);
  await until(v=>v.guard.awareness>25&&v.guard.mode==='Investigating',90000);const noticed=(await state()).guard.awareness;await shot('detection');
  await go(2,1.6);await go(0,-6);await until(v=>!v.guard.visible);await shot('cover');
  await until(v=>v.guard.awareness<noticed,20000);
  await until(v=>v.guard.mode==='Searching',30000);await shot('search');
  await until(v=>['Patrolling','Observing','Returning'].includes(v.guard.mode),30000);
  await go(0,0);await go(2,0);await until(v=>v.dialog==='EXERCISE HALTED',120000);assert((await state()).social.exercise_catches===1);assert.equal((await state()).stage,0);await shot('caught');
  await choose('Retry exercise');await until(v=>v.location==='archive'&&v.guard&&v.dialog==='');assert(!(await state()).social.exercise_caught);
  }
  await turn(0,0);await go(0,-7.8);await go(2,-7);
  // Cross the north aisle only while the observer faces east/south on its far side.
  await until(v=>v.guard.position[0]<-2.5&&v.guard.position[2]<-2.7&&Math.sin(v.guard.yaw)<-.6,90000);
  await go(0,-.7);await turn(Math.PI,-.48);await p.keyboard.press('e');await until(v=>v.dialog==='SEALED DECOY RECORD');await choose('Secure the decoy record');assert((await state()).social.exercise_carried);await shot('objective');
	 await turn(0,0);await go(0,-7.8);await go(2,4.8);await go(0,-6);await shot('return-with-record');
  // Reload while carrying the objective; resume via the normal menu and exercise brief.
  await p.reload();await ready();assert((await state()).social.exercise_carried);assert.equal((await state()).stage,0);
  await choose('Archive stealth exercise');await choose('Enter exercise');await until(v=>v.location==='archive'&&v.guard&&v.dialog==='');
  await turn(Math.PI,-.4);await p.keyboard.press('e');await until(v=>v.dialog==='EXERCISE COMPLETE');assert((await state()).social.exercise_completed);assert((await state()).social.exercise_unobserved,'No unobserved completion recorded');await shot('complete');
  await choose('Return to Miami Metro');await until(v=>v.location==='metro'&&v.dialog==='');await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
  await p.reload();await ready();assert((await state()).social.exercise_completed);assert((await state()).social.exercise_catches===(process.argv.includes('--clean-only')?0:1));
  return {stealth:true,final:await state()};
 }
 async function social(){
  await choose(0);await turn(0,0);await go(0,-5.3);await go(2,0);await go(0,6.8);
  await until(v=>v.doakes_visible,20000);
  // Repeated visible crouch/stand actions; no internal suspicion setters.
  for(let i=0;i<8;i++){await p.keyboard.press('c');await wait(450)}
  await until(v=>v.social.question_pending);let v=await state();const suspicious=v.social.suspicion;assert(v.social.scrutiny>0);await shot('doakes-scrutiny');
  await p.reload();await ready();assert((await state()).social.question_pending);assert((await state()).social.scrutiny>0);await choose(0);
  // Collect the actual file as legitimate work, then explain it in conversation.
  await p.keyboard.press('e');await until(v=>v.dialog.includes('PAGE 1'));await choose('Next page');await choose('Record document and close');
  assert((await state()).social.suspicion<suspicious,'Case work failed to reduce suspicion');
  await turn(0,0);await go(0,-5.3);await go(2,0);await go(0,9);await turn(0,-.1);await p.keyboard.press('e');await until(v=>v.dialog==='JAMES DOAKES');
  await choose("Discuss Doakes's concerns");await choose('Explain the recorded case work');assert(!(await state()).social.question_pending);await shot('doakes-response');await choose('End conversation');
  const stored=await p.evaluate(()=>JSON.parse(localStorage.getItem('homicidal-tendencies-godot.social.v1')));assert.equal(stored.questions_answered,1);assert.equal(stored.question_pending,false);
  await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);assert(!(await state()).body.includes('storage write failed'));
  await p.reload();await ready();assert.equal((await state()).social.questions_answered,1);assert.equal((await state()).social.question_pending,false);return {social:true,final:await state()};
 }
 async function startupReadGuard(){
  // Earn state through real game input, then deliberately corrupt only this
  // test context's localStorage. No user profile or supplied save is loaded.
  const caseKey='homicidal-tendencies-godot.case.v2',socialKey='homicidal-tendencies-godot.social.v1',finaleKey='homicidal-tendencies-godot.finale.v1',controlsKey='homicidal-tendencies-godot.controls.v1';
  const initial=await state();
  const progressSuffixes=['case.v2','wetland.v1','social.v1','story.v1','relationships.v1','forensics.v1'];
  if(initial.finale)progressSuffixes.push('finale.v1');
  const keys=[...progressSuffixes,'controls.v1'].map(x=>'homicidal-tendencies-godot.'+x);
  const bytes=()=>p.evaluate(keys=>Object.fromEntries(keys.map(k=>[k,localStorage.getItem(k)])),keys);
  const warning='STORAGE READ WARNING: Existing checkpoint could not be loaded: case (unreadable), social (unreadable)'+(initial.finale?', finale (unreadable)':'')+'. No investigation records have been replaced.';
  const retry='Retry loading investigation';
  const guardedChoices=[retry,'Settings and controls','About this preview','Inspect the Miami Metro cast','Start a fresh investigation'];
  if(initial.choices.includes('How to investigate'))guardedChoices.push('How to investigate');
  async function guard(){
   const v=await until(v=>v.dialog==='HOMICIDAL TENDENCIES');
   assert(v.body.includes(warning),v.body);assert.deepEqual(v.choices,guardedChoices);assert.equal(v.player_active,false);
   return v;
  }
  async function freshPrompt(){
   await choose('Start a fresh investigation');
   const v=await until(v=>v.dialog==='REOPEN THE CASE?');
   assert(v.body.includes('Existing checkpoint data could not be loaded. Starting fresh will replace the existing investigation records'),v.body);
   assert.deepEqual(v.choices,['Keep current case','Start fresh case']);
  }
  async function reloadTitle(){await p.reload();await ready();return until(v=>v.dialog==='HOMICIDAL TENDENCIES');}
  assert.equal(initial.stage,0);assert.deepEqual(initial.evidence,[]);
  await choose(0);await p.keyboard.press('e');await until(v=>v.dialog.includes('PAGE 1'));
  await choose('Next page');await choose('Record document and close');
  const earned=await until(v=>v.evidence.includes('file')&&v.social.work_credits.includes('file'));
  await p.keyboard.press('Escape');await until(v=>v.dialog==='PAUSED');await choose('Main menu');await until(v=>v.dialog==='HOMICIDAL TENDENCIES');
  const original=await bytes();assert(JSON.parse(original[caseKey]).evidence.includes('file'));assert(JSON.parse(original[socialKey]).work_credits.includes('file'));
  const corrupt={...original,[caseKey]:JSON.stringify({...JSON.parse(original[caseKey]),stage:'synthetic invalid field'}),[socialKey]:JSON.stringify({...JSON.parse(original[socialKey]),version:999})};
  if(initial.finale)corrupt[finaleKey]=JSON.stringify({...initial.finale,version:999});
  const faultKeys=[caseKey,socialKey,...(initial.finale?[finaleKey]:[])];
  async function fault(){await p.evaluate(({faultKeys,corrupt})=>{for(const key of faultKeys)localStorage.setItem(key,corrupt[key])},{faultKeys,corrupt});}
  await fault();await reloadTitle();await guard();assert.deepEqual(await bytes(),corrupt);
  await shot('startup-read-guard');
  // Retry while corruption still exists must not unblock or replace bytes.
  await choose(retry);await guard();assert.deepEqual(await bytes(),corrupt);
  // Restore only the test context's previously earned originals, then
  // exercise the actual retry-read action (not a simulated progress update).
  await p.evaluate(({faultKeys,original})=>{for(const key of faultKeys){if(original[key]===null)localStorage.removeItem(key);else localStorage.setItem(key,original[key]);}},{faultKeys,original});
  await choose(retry);
  const restored=await until(v=>v.dialog==='HOMICIDAL TENDENCIES'&&v.choices.includes('Continue case'));
  assert(!restored.body.includes('STORAGE READ WARNING'));assert.deepEqual(restored.evidence,earned.evidence);assert.deepEqual(restored.social,earned.social);assert.deepEqual(await bytes(),original);
  await shot('startup-read-restored');
  // Repeat synthetic corruption to test cancellation and intentional replacement.
  await fault();await reloadTitle();await guard();
  await freshPrompt();await choose('Keep current case');await guard();
  assert.deepEqual(await bytes(),corrupt);await shot('startup-read-cancel-preserved');
  await freshPrompt();assert.deepEqual(await bytes(),corrupt);await choose('Start fresh case');
  const fresh=await until(v=>v.dialog==='HOMICIDAL TENDENCIES'&&v.choices.includes('Begin case'));
  assert.equal(fresh.stage,0);assert.deepEqual(fresh.evidence,[]);assert.deepEqual(fresh.social.work_credits,[]);assert.equal(fresh.trust,2);assert(!fresh.body.includes('STORAGE READ WARNING'));
  const reset=await bytes();assert.equal(JSON.parse(reset[caseKey]).version,2);assert.deepEqual(JSON.parse(reset[caseKey]).evidence,[]);
  assert.equal(JSON.parse(reset[socialKey]).version,1);assert.deepEqual(JSON.parse(reset[socialKey]).work_credits,[]);assert.equal(reset[controlsKey],original[controlsKey]);
  for(const suffix of progressSuffixes){const key='homicidal-tendencies-godot.'+suffix;assert(typeof reset[key]==='string'&&reset[key].length>0,'Expected explicit fresh record '+key);}
  if(initial.finale)assert.deepEqual(JSON.parse(reset[finaleKey]),fresh.finale);
  await reloadTitle();const reloaded=await state();assert.equal(reloaded.stage,0);assert.deepEqual(reloaded.evidence,[]);assert.deepEqual(reloaded.social,fresh.social);
  assert(reloaded.choices.includes('Begin case')&&!reloaded.body.includes('STORAGE READ WARNING'));assert.deepEqual(await bytes(),reset);
  await shot('startup-read-confirmed-fresh-reloaded');
  return {syntheticCheckpointCorruption:true,isolatedFreshContext:true,physicalInput:true,invalidCaseField:true,futureSocialVersion:true,futureFinaleVersion:!!initial.finale,noSilentOverwrite:true,retryWhileInvalidGuarded:true,restoredEarnedProgress:true,cancelPreservedCorruption:true,explicitFreshReset:true,controlsPreserved:true,reloadVerified:true,final:reloaded};
 }
 async function partialFailure(){
  const warning=/STORAGE WARNING: Could not save: social./i;
  const retry='Retry saving current investigation';
  const durable=()=>p.evaluate(()=>({
   case:JSON.parse(localStorage.getItem('homicidal-tendencies-godot.case.v2')),
   social:JSON.parse(localStorage.getItem('homicidal-tendencies-godot.social.v1')),
   syntheticAttempts:window.__syntheticSidecarQuotaFault.attempts
  }));
  const before=await state();assert.equal(before.stage,0);assert.deepEqual(before.evidence,[]);
  await choose(0);await p.keyboard.press('e');await until(v=>v.dialog.includes('PAGE 1'));
  await choose('Next page');await choose('Record document and close');
  const recorded=await until(v=>v.evidence.includes('file')&&v.social.work_credits.includes('file'));
  const failing=await durable();
  assert(failing.syntheticAttempts>0,'Expected selected-sidecar write fault');
  assert(failing.case.evidence.includes('file'),'Later case write must succeed');
  assert(!failing.social?.work_credits?.includes('file'),'Synthetic social write must not be durable yet');
  await p.keyboard.press('Escape');const paused=await until(v=>v.dialog==='PAUSED');
  assert.match(paused.body,warning);assert.match(paused.body,/older progress may return after reload/i);
  assert(paused.choices.includes(retry),'Pause must expose a current-investigation retry');
  await shot('partial-storage-sticky-warning');
  // Remove only the test-induced write denial. No game save is written or
  // modified by the harness; the actual retry button persists current records.
  await p.evaluate(()=>{window.__syntheticSidecarQuotaFault.blocked=false});
  await choose(retry);
  const recovered=await until(v=>v.dialog==='PAUSED'&&!warning.test(v.body)&&!v.choices.includes(retry));
  assert.deepEqual(recovered.evidence,recorded.evidence);
  assert.deepEqual(recovered.social.work_credits,recorded.social.work_credits);
  const now=await durable();assert.deepEqual(now.case.evidence,recovered.evidence);assert.deepEqual(now.social.work_credits,recovered.social.work_credits);
  await shot('partial-storage-retry-success');
  await p.waitForFunction(()=>!document.pointerLockElement);
  await p.reload();await ready();
  const reloaded=await state();assert.equal(reloaded.dialog,'HOMICIDAL TENDENCIES');
  assert.deepEqual(reloaded.evidence,recovered.evidence);assert.deepEqual(reloaded.social,recovered.social);
  assert(!reloaded.choices.includes(retry));assert(!warning.test(reloaded.body));
  await shot('partial-storage-reloaded');
  return {syntheticQuotaFailure:true,restrictedKey:'social.v1',physicalInput:true,otherCaseWriteSucceeded:true,stickyWarningAfterCaseWrite:true,explicitRetryPreservedProgress:true,reloadVerified:true,final:reloaded};
 }
 async function storageFailure(){
  await choose(0);await p.keyboard.press('e');await until(v=>v.dialog.includes('PAGE 1'));await choose('Next page');await choose('Record document and close');
  await p.keyboard.press('j');await until(v=>v.dialog==='CASE NOTEBOOK');assert((await state()).body.includes('storage write failed'));assert((await state()).evidence.includes('file'));
  await choose('Close notebook');await p.keyboard.press('Escape');await until(v=>v.dialog==='PAUSED');assert((await state()).body.includes('Suspicion/exercise changes are session-only'));await shot('storage-warning');await p.waitForFunction(()=>!document.pointerLockElement);
  return {simulatedQuotaFailure:true,final:await state()};
 }
 let local;
 try{
  if(process.argv.includes('--serve-local'))local=await require('./test-server.cjs').start();
  await p.goto(local?.url||process.argv.find(v=>/^https?:/.test(v))||'http://127.0.0.1:8910/');await ready();
  const result=startupReadFailure?await startupReadGuard():partialStorageFailure?await partialFailure():process.argv.includes('--storage-failure')?await storageFailure():process.argv.includes('--stealth')?await archive():process.argv.includes('--social')?await social():await collision();
  assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);await fs.writeFile(path.join(out,'result.json'),JSON.stringify({...result,errors,logs,sightings,fpsSamples:samples,physicalInput:true},null,2));console.log('PLAYER INPUT PASS');
 }catch(e){console.error(e);console.error(await state().catch(()=>null));await shot('failure');throw e}
 finally{await p.evaluate(()=>document.exitPointerLock?.()).catch(()=>{});await context.close();await browser.close();await local?.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
