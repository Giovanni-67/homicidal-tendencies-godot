const fs=require('node:fs/promises');const path=require('node:path');const assert=require('node:assert/strict');
// From a clean export: node tools/nonlinear-browser-playtest.cjs --full-campaign
// Missing Sample -> supervised Mile Nine follow-up -> witnessed Second
// Signature ending, including every chapter's save/reload check.
const fullCampaign=process.argv.includes('--full-campaign');
const resumeForensicsRecovery=process.argv.includes('--resume-forensics-recovery');
const resumeForensics=process.argv.includes('--resume-forensics')||resumeForensicsRecovery;
const resumeFreshReset=process.argv.includes('--resume-fresh-reset');
const resumeArchive=process.argv.includes('--resume-archive-roundtrip');
const resumePrivateEnding=process.argv.includes('--resume-private-ending');
const finaleOfficial=process.argv.includes('--resume-finale-official'),finaleDark=process.argv.includes('--resume-finale-dark');
const resumeFinale=finaleOfficial||finaleDark;
const resumeCourtReview=process.argv.includes('--resume-court-review');
const resumeAfterHours=process.argv.includes('--resume-after-hours');
const resumeEncounter=process.argv.includes('--resume-after-hours-encounter');
const resumeKnows=process.argv.includes('--resume-someone-knows')||resumeAfterHours;
const resumeCalibration=process.argv.includes('--resume-calibration');
if(resumeCalibration||resumeKnows||resumeEncounter){
 const allowed=new Set(['--serve-local',resumeEncounter?'--resume-after-hours-encounter':resumeAfterHours?'--resume-after-hours':resumeKnows?'--resume-someone-knows':'--resume-calibration']);
 if(process.argv.slice(2).some(x=>!allowed.has(x))||process.env.TEST_PROFILE||!process.env.TEST_STORAGE_STATE||!/^\d{1,5}$/.test(process.env.TEST_PORT||'')||Number(process.env.TEST_PORT)<1||Number(process.env.TEST_PORT)>65535||!process.argv.includes('--serve-local')){console.error('Optional vignette requires an earned local checkpoint, matching TEST_PORT and no other route flags.');process.exit(2);}
}
const resumeApartmentVisual=process.argv.includes('--resume-apartment-visual');
if(resumeApartmentVisual){
 const allowed=new Set(['--serve-local','--resume-apartment-visual']);
 if(process.argv.slice(2).some(x=>!allowed.has(x))||process.env.TEST_PROFILE||!process.env.TEST_STORAGE_STATE||!/^\d{1,5}$/.test(process.env.TEST_PORT||'')||Number(process.env.TEST_PORT)<1||Number(process.env.TEST_PORT)>65535||!process.argv.includes('--serve-local')){
  console.error('Apartment visual acceptance requires an earned local chapter-three checkpoint and matching local origin.');process.exit(2);
 }
}
if(resumeCourtReview){
 const allowed=new Set(['--serve-local','--resume-court-review']);
 if(process.argv.slice(2).some(x=>!allowed.has(x))||process.env.TEST_PROFILE||!process.env.TEST_STORAGE_STATE||!/^\d{1,5}$/.test(process.env.TEST_PORT||'')||Number(process.env.TEST_PORT)<1||Number(process.env.TEST_PORT)>65535||!process.argv.includes('--serve-local')){
  console.error('Court review requires an earned local completed-finale checkpoint, matching TEST_PORT, --serve-local and no other flags.');process.exit(2);
 }
}
if(resumeFinale){
 const allowed=new Set(['--serve-local',finaleOfficial?'--resume-finale-official':'--resume-finale-dark']);
 if(finaleOfficial&&finaleDark||process.argv.slice(2).some(x=>!allowed.has(x))||process.env.TEST_PROFILE||!process.env.TEST_STORAGE_STATE||!/^\d{1,5}$/.test(process.env.TEST_PORT||'')||Number(process.env.TEST_PORT)<1||Number(process.env.TEST_PORT)>65535||!process.argv.includes('--serve-local')){
  console.error('Finale continuation requires an independently earned local chapter-three ending checkpoint, matching TEST_PORT, --serve-local and exactly one route.');process.exit(2);
 }
}
if(resumePrivateEnding){
 const allowed=new Set(['--serve-local','--resume-private-ending']);
 const conflict=process.argv.slice(2).find(x=>!allowed.has(x));
 if(conflict||process.env.TEST_PROFILE||!process.env.TEST_STORAGE_STATE||!/^\d{1,5}$/.test(process.env.TEST_PORT||'')||Number(process.env.TEST_PORT)<1||Number(process.env.TEST_PORT)>65535||!process.argv.includes('--serve-local')){
  console.error('Private ending acceptance requires an earned local preparation checkpoint, matching TEST_PORT, --serve-local and no alternate route/profile/URL');process.exit(2);
 }
 // The established actual-input story route resumes before preparation, not
 // before the case or by assigning an outcome.
 process.argv.push('--resume-story','--story','--private-story','--preparation-checkpoint');
}
if(resumeArchive){
 const allowed=new Set(['--serve-local','--resume-archive-roundtrip']);
 const conflict=process.argv.slice(2).find(x=>!allowed.has(x));
 if(conflict||process.env.TEST_PROFILE||!process.env.TEST_STORAGE_STATE||!process.env.TEST_PORT||!process.argv.includes('--serve-local')){console.error('Archive roundtrip acceptance requires earned local TEST_STORAGE_STATE, matching TEST_PORT, --serve-local and no alternate route flags');process.exit(2);}
}
const compactForensics=process.argv.includes('--forensics-compact');
const resumeAftermath=process.argv.includes('--forensics-aftermath-only')&&resumeForensics;
if(compactForensics&&resumeAftermath){console.error('Compact lab and aftermath replay must be independent');process.exit(2);}
if(compactForensics&&!resumeForensics){console.error('--forensics-compact requires --resume-forensics');process.exit(2);}
if(resumeFreshReset){
 const allowed=new Set(['--serve-local','--resume-fresh-reset']);
 const conflict=process.argv.slice(2).find(x=>!allowed.has(x));
 if(conflict||process.env.TEST_PROFILE||!process.env.TEST_STORAGE_STATE||!process.env.TEST_PORT||!process.argv.includes('--serve-local')){console.error('Fresh-reset acceptance requires an earned local TEST_STORAGE_STATE, its TEST_PORT, --serve-local and no other route flags:',conflict||'profile, storage or port');process.exit(2);}
}
// Focused optional lab acceptance from a genuinely earned local campaign checkpoint.
// No records are assigned or edited by this route; TEST_PORT must match the saved origin.
if(resumeForensics){
 if(resumeForensicsRecovery){
  const allowed=new Set(['--serve-local','--resume-forensics-recovery']);
  if(process.argv.slice(2).some(x=>!allowed.has(x))){console.error('Returned-report recovery requires its own earned local checkpoint route.');process.exit(2);}
 }
 const conflict=['--full-campaign','--resume-fresh-reset','--resume-story','--resume-wetland','--wetland','--finish-wetland','--wrong','--story','--reactive','--audio','--forensics-hosted','--forensics-recovery','--forensics-profile-only','--travel-cycles','--exercise-roundtrip','--restart-in-field','--settings-test','--interiors','--layout','--polish'].find(x=>process.argv.includes(x));
 if(conflict||process.env.TEST_PROFILE||!process.env.TEST_STORAGE_STATE||!process.env.TEST_PORT||!process.argv.includes('--serve-local')||process.argv.slice(2).some(x=>/^https?:/.test(x))){console.error('Optional lab resume requires TEST_STORAGE_STATE, matching TEST_PORT, --serve-local and no alternate-route flags. Conflict:',conflict||'profile, storage, port or URL');process.exit(2);}
 if(!process.argv.includes('--forensics'))process.argv.push('--forensics');
 if(resumeForensicsRecovery){process.argv.push('--forensics-recovery');process.argv.push('--resume-forensics');}
}
if(fullCampaign){
 const forbidden=['--resume-fresh-reset','--resume-forensics','--resume-wetland','--resume-story','--decision-checkpoint','--preparation-checkpoint','--finish-wetland','--private-story','--wrong','--restart-in-field','--travel-cycles','--exercise-roundtrip','--settings-test','--audio','--forensics','--interiors','--layout','--polish','--reactive','--ending-only'];
 const conflict=forbidden.find(flag=>process.argv.includes(flag));
 if(process.env.TEST_STORAGE_STATE||process.env.TEST_PROFILE||conflict||process.argv.slice(2).some(arg=>/^https?:/.test(arg))){
  console.error('Full campaign requires a fresh browser context, the local export and no resume/alternate-route flags. Conflict:',conflict||'profile, storage or URL');process.exit(2);
 }
 for(const flag of ['--serve-local','--wetland','--wetland-caught','--story'])if(!process.argv.includes(flag))process.argv.push(flag);
}
if(process.argv.includes('--dialogue-continuity')){
 const allowed=new Set(['--serve-local','--dialogue-continuity']);
 const conflict=process.argv.slice(2).find(x=>!allowed.has(x));
 if(conflict||process.env.TEST_PROFILE||process.env.TEST_STORAGE_STATE||!process.argv.includes('--serve-local')){console.error('Dialogue continuity requires a fresh, local browser context and no alternate-route flags.');process.exit(2);}
}
const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH || 'playwright');
(async()=>{const out=path.resolve(process.env.TEST_OUTPUT || (fullCampaign?path.join('.playtest','campaign-'+Date.now()):'.playtest'));await fs.mkdir(out,{recursive:true});if(fullCampaign)await fs.writeFile(path.join(out,'campaign-progress.json'),JSON.stringify({complete:false,scope:"first-three-chapters",stages:[]},null,2));const options={executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true};const b=process.env.TEST_PROFILE?null:await chromium.launch(options);const c=process.env.TEST_PROFILE?await chromium.launchPersistentContext(path.resolve(process.env.TEST_PROFILE),{...options,viewport:{width:(compactForensics||resumeCalibration||resumeKnows||resumeEncounter)?1280:1440,height:(compactForensics||resumeCalibration||resumeKnows||resumeEncounter)?800:900}}):await b.newContext({viewport:{width:(compactForensics||resumeCalibration||resumeKnows||resumeEncounter)?1280:1440,height:(compactForensics||resumeCalibration||resumeKnows||resumeEncounter)?800:900},...(process.env.TEST_STORAGE_STATE?{storageState:process.env.TEST_STORAGE_STATE}:{})});const p=await c.newPage();const errors=[],logs=[];p.setDefaultTimeout(10000);p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error')logs.push(m.text())});
const state=()=>p.locator('canvas').getAttribute('data-game-state').then(JSON.parse);const shot=async n=>{await p.waitForTimeout(200);await p.screenshot({path:path.join(out,n+'.png'),timeout:process.argv.includes('--home-desk-review')?60000:10000});};const choose=async n=>{for(let i=0;i<n;i++)await p.keyboard.press('Tab');await p.keyboard.press('Enter');await p.waitForTimeout(300)};const walk=async(k,ms)=>{await p.keyboard.down(k);await p.waitForTimeout(ms);await p.keyboard.up(k);await p.waitForTimeout(100)};
async function go(axis,target){
 console.log('GO',axis,target);
 let previousDistance=Infinity,blocked=0;
 for(let i=0;i<100;i++){
  const current=await state();
  if(current.dialog==='QUINN / BANK CLOSURE')return;
  const distance=target-current.position[axis];
  if(Math.abs(distance)<.1)return;
  blocked=Math.abs(distance-previousDistance)<.005?blocked+1:0;previousDistance=distance;
  if(blocked>=6)throw Error(`Movement blocked toward ${axis}:${target} at ${current.position}; ${current.last_blocker}`);
  const yaw=current.yaw;
  const directions={w:[-Math.sin(yaw),-Math.cos(yaw)],s:[Math.sin(yaw),Math.cos(yaw)],d:[Math.cos(yaw),-Math.sin(yaw)],a:[-Math.cos(yaw),Math.sin(yaw)]};
  const component=axis===0?0:1;
  const key=Object.keys(directions).sort((left,right)=>(directions[right][component]-directions[left][component])*Math.sign(distance))[0];
  await walk(key,Math.min(500,Math.max(20,Math.abs(distance)*(current.crouched?500:220))));
  await p.waitForTimeout(150);
 }
 throw Error('Navigation failed '+axis+' -> '+target);
}
let mx=0,my=0;async function turn(yaw,pitch){for(let attempt=0;attempt<3;attempt++){await p.waitForTimeout(150);const v=await state();if(Math.abs(v.yaw-yaw)<0.025&&Math.abs(v.pitch-pitch)<0.025)return;mx+=(v.yaw-yaw)/0.002;my+=(v.pitch-pitch)/0.002;await Promise.race([p.mouse.move(mx,my),new Promise((_,reject)=>setTimeout(()=>reject(Error("Mouse event timed out")),5000))]);await p.waitForTimeout(200);}const got=await state();assert(Math.abs(got.yaw-yaw)<0.05,'Mouse yaw failed '+JSON.stringify(got));}
turn.pointerAt=(x,y)=>{mx=x;my=y;};
async function pick(label){await p.waitForFunction(label=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).choices.includes(label),label);const labels=(await state()).choices;const i=labels.indexOf(label);assert(i>=0,'Missing choice '+label+' '+JSON.stringify(labels));await choose(i);}
function assertFreshCase(s){
 assert.equal(s.location,'metro');assert.equal(s.stage,0);assert.equal(s.trust,2);
 assert.deepEqual(s.evidence,[]);assert.deepEqual(s.comparisons,[]);
 assert.equal(s.accused,false);assert.equal(s.corrected,false);
 assert.deepEqual(s.wetland,{version:1,evidence:[],compared:false,premature:false,finding:false,completed:false,escorted:false,seen:false,catches:0,location:'metro'});
 assert.deepEqual(s.story,{version:1,evidence:[],compared:false,reviewed:false,rash:false,misjudged:false,approach:'',beat:0,outcome:'',reactions:[],repaired:false,ended:false});
 assert.deepEqual(s.relationships,{version:1,rapport:{batista:0,debra:0,doakes:0,masuka:0},responses:[],offered:[],pending:''});
 assert.deepEqual(s.forensics,{version:1,findings:[],comparisons:[],rejected:false,submitted:false,corrected:false});
 if(s.finale)assert.deepEqual(s.finale,{version:1,started:false,evidence:[],compared:false,route:'',beat:0,cinematic:'',puzzle_step:0,mistakes:0,harbor_boarded:false,reflection:'',ending:''});
 assert.deepEqual(s.social,{version:1,suspicion:0,scrutiny:0,actions_recorded:0,question_pending:false,questions_answered:0,work_credits:[],allegation_noted:false,exercise_carried:false,exercise_seen:false,exercise_caught:false,exercise_completed:false,exercise_unobserved:false,exercise_catches:0,forensic_events:[]});
}
const controlsRecord=()=>p.evaluate(()=>localStorage.getItem('homicidal-tendencies-godot.controls.v1'));
async function waitDialog(dialog){await p.waitForFunction(d=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog===d,dialog);}
async function settings150(remap=false){
 await pick('Settings and controls');await waitDialog('SETTINGS');
 let current=Number((await state()).body.match(/Text: (\d+)%/)?.[1]);assert(current>=100&&current<=150);
 const textChoice='Text size: cycle 100-150%';
 let cycled=false;
 while(current!==150){
  const next=current+10; if(!cycled)await pick(textChoice);else await p.keyboard.press('Enter');
  await p.waitForFunction(percent=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).body.includes('Text: '+percent+'%'),next);
  current=next;cycled=true;
 }
 if(remap){
  if(cycled){await p.keyboard.press('Shift+Tab');await p.keyboard.press('Enter');}
  else await pick('Change keybindings');
  await waitDialog('KEYBINDINGS');
  await lookBindingsPage();
  const right=(await state()).choices.find(x=>x.startsWith('Turn right:'));
  assert(right,'Keyboard look settings must be accessible');
  if(!/^Turn right:\s*L$/i.test(right)){await pick(right);await waitDialog('PRESS A KEY');await p.keyboard.press('l');await waitDialog('KEYBINDINGS');await lookBindingsPage();}
  assert((await state()).choices.some(x=>/^Turn right:\s*L$/i.test(x)),'Remapped turn-right L must be shown');
  await p.keyboard.press('Escape');await waitDialog('SETTINGS');
 }
 await p.keyboard.press('Escape');await waitDialog('HOMICIDAL TENDENCIES');
}
async function lookBindingsPage(){
 for(let i=0;i<3;i++){
  const s=await state();if(s.choices.some(x=>x.startsWith('Turn right:')))return;
  const old=JSON.stringify(s.choices);await pick('More controls');
  await p.waitForFunction(previous=>{const next=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return next.dialog==='KEYBINDINGS'&&JSON.stringify(next.choices)!==previous;},old);
 }
 throw Error('Keyboard look bindings page unavailable');
}
async function assertSavedControls150(){
 await pick('Settings and controls');await waitDialog('SETTINGS');assert.match((await state()).body,/Text: 150%/);
 await pick('Change keybindings');await waitDialog('KEYBINDINGS');await lookBindingsPage();
 assert((await state()).choices.some(x=>/^Turn right:\s*L$/i.test(x)),'Remapped keyboard look must survive restart and reload');
 await p.keyboard.press('Escape');await waitDialog('SETTINGS');await p.keyboard.press('Escape');await waitDialog('HOMICIDAL TENDENCIES');
}
async function confirmFreshReset(){
 await pick('Start a fresh investigation');await waitDialog('REOPEN THE CASE?');
 await pick('Start fresh case');
 await p.waitForFunction(()=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.dialog==='HOMICIDAL TENDENCIES'&&s.location==='metro'});
 assertFreshCase(await state());
}
async function archiveRoundtrip(){
 const before=await state(),checkpointBytes=await fs.readFile(process.env.TEST_STORAGE_STATE);
 const storage=JSON.parse(checkpointBytes);
 assert(storage.origins.some(o=>o.origin===new URL(local.url).origin),'Checkpoint origin must match TEST_PORT');
 assert.equal(before.stage,5);assert.equal(before.location,'metro');
 assert(before.evidence.length>0&&before.wetland.completed&&before.forensics.corrected,'Require earned prior completed cases and optional laboratory record');
 const savedRecords=s=>({stage:s.stage,evidence:s.evidence,comparisons:s.comparisons,trust:s.trust,accused:s.accused,corrected:s.corrected,wetland:s.wetland,story:s.story,forensics:s.forensics,relationships:s.relationships,social:s.social,finale:s.finale});
 assert.equal(before.social.exercise_caught,false);assert.equal(before.social.exercise_completed,false);
 const prefs=await controlsRecord();
 // Only the existing title, exercise entry and pause/return UI are used.
 // This route tests separation and persistence, not exercise completion.
 await pick('Archive stealth exercise');await waitDialog('ARCHIVE STEALTH EXERCISE');await pick('Enter exercise');
 await p.waitForFunction(()=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.location==='archive'&&s.guard&&s.player_active},null,{timeout:30000});
 assert.deepEqual(savedRecords(await state()),savedRecords(before));
 await shot('archive-entry');
 await p.keyboard.press('Escape');await waitDialog('PAUSED');await pick('Return to Miami Metro');
 await p.waitForFunction(()=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.location==='metro'&&s.player_active&&!s.guard},null,{timeout:30000});
 assert.deepEqual(savedRecords(await state()),savedRecords(before));
 assert.equal(await controlsRecord(),prefs);
 await p.keyboard.press('Escape');await waitDialog('PAUSED');await pick('Main menu');await waitDialog('HOMICIDAL TENDENCIES');
 await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});await waitDialog('HOMICIDAL TENDENCIES');
 const reloaded=await state();assert.equal(reloaded.location,'metro');assert.deepEqual(savedRecords(reloaded),savedRecords(before));assert.equal(await controlsRecord(),prefs);
 await shot('archive-return-reloaded');
 await fs.writeFile(path.join(out,'archive-roundtrip-results.json'),JSON.stringify({entry:'local earned corrected-lab checkpoint, targeted archive entry and return; exercise not completed',checkpointFile:path.basename(process.env.TEST_STORAGE_STATE),checkpointSha256:require('node:crypto').createHash('sha256').update(checkpointBytes).digest('hex'),physicalInput:true,caseProgressInjectedByRoute:false,fullCampaign:false,allCaseRecordsPreserved:true,controlsPreserved:true,reloaded:true},null,2));
}
async function resetFromEarnedCheckpoint(){
 const before=await state(),checkpointBytes=await fs.readFile(process.env.TEST_STORAGE_STATE);
 const storage=JSON.parse(checkpointBytes);
 assert(storage.origins.some(o=>o.origin===new URL(local.url).origin),'Checkpoint origin must match TEST_PORT');
 assert.equal(before.stage,5,'Require a completed earned original case');
 assert(before.evidence.length>0&&before.social.work_credits.length>0,'Require prior real case work to distinguish a reset from an empty baseline');
 const provenance={entry:'targeted reset replay from supplied local campaign checkpoint, not fresh campaign',checkpointFile:path.basename(process.env.TEST_STORAGE_STATE),checkpointSha256:require('node:crypto').createHash('sha256').update(checkpointBytes).digest('hex'),caseProgressInjectedByRoute:false,before:{stage:before.stage,location:before.location,caseEvidenceCount:before.evidence.length,fieldCompleted:before.wetland.completed,storyEvidenceCount:before.story.evidence.length,storyOutcome:before.story.outcome,forensicFindingsCount:before.forensics.findings.length,workCreditsCount:before.social.work_credits.length}};
 await settings150(true);
 const prefs=await controlsRecord();assert(typeof prefs==='string'&&prefs.length>0,'Actual remap/scale must have been durably saved');
 const progressKeys=['case.v2','wetland.v1','social.v1','story.v1','relationships.v1','forensics.v1'];
 if(before.finale)progressKeys.push('finale.v1');
 const progressRecords=()=>p.evaluate(keys=>Object.fromEntries(keys.map(key=>[key,localStorage.getItem('homicidal-tendencies-godot.'+key)])),progressKeys);
 const originalRecords=await progressRecords();
 await pick('Start a fresh investigation');await waitDialog('REOPEN THE CASE?');await pick('Keep current case');await waitDialog('HOMICIDAL TENDENCIES');
 assert.equal((await state()).stage,before.stage);assert.deepEqual((await state()).evidence,before.evidence);
 assert.deepEqual(await progressRecords(),originalRecords,'Cancelling fresh reset preserves all supported progress records byte-for-byte');
 await confirmFreshReset();assert.equal(await controlsRecord(),prefs,'Reset must preserve the existing controls record');
 await shot('confirmed-fresh-title');
 await p.reload();await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});await waitDialog('HOMICIDAL TENDENCIES');
 assertFreshCase(await state());assert.equal(await controlsRecord(),prefs,'Fresh-case reload must preserve controls exactly');
 if(before.finale){const afterRecords=await progressRecords();assert.deepEqual(JSON.parse(afterRecords['finale.v1']),(await state()).finale,'Confirmed reset writes a durable fresh finale record');}
 await assertSavedControls150();
 await shot('reloaded-fresh-title');
 provenance.after={stage:0,location:'metro',allProgressSidecarsFresh:true,controlsPreserved:true,textScale:150,remappedTurnRight:'L',reloadVerified:true,cancelPreservedOriginalCase:true,cancelPreservedAllSupportedProgressBytes:true,progressRecordCount:progressKeys.length,finaleResetVerified:!!before.finale};
 await fs.writeFile(path.join(out,'fresh-reset-results.json'),JSON.stringify(provenance,null,2));
}
async function doc(id){
 await turn(0,-.1);
 await go(0,-5.3);await go(2,.0);
 if(id==='file'){await go(2,5.4);await go(0,-8.5);await turn(0,-.32);}
 else if(id==='sample'){await go(2,-2.3);await go(0,-7.35);await go(2,-4);await turn(0,-.4);}
 else if(id==='lab'||id==='field_lead'){await go(0,-10);await go(2,id==='lab'?-.5:-2.2);await turn(Math.PI/2,-.28);}
 else{await go(0,3.05);await go(2,5.2);await go(0,{transfer:-.6,access:3.9,duty:8.4}[id]);await turn(0,-.31);}
 await p.keyboard.press('e');await p.waitForTimeout(250);assert.match((await state()).dialog,/PAGE 1/);await shot('doc-'+id);
 while((await state()).choices.includes('Next page'))await pick('Next page');
 await pick('Record document and close');assert((id==='field_lead'?(await state()).wetland.evidence:(await state()).evidence).includes(id));
 // Leave desks along the same clear route used to approach.
 await turn(0,-.1);
 if(['transfer','access','duty'].includes(id)){await go(0,3.05);await go(2,0);}else if(id==='sample'){await go(2,-2.3);await go(0,-5.3);}else if(id==='file'){await go(0,-5.3);}else await go(0,-5.3);
}
async function npc(id,alternateDialog="",checkAssistedPrompt=false){
 // Current coworkers move and the central case table occupies the early
 // prototype's fixed approach. Use the clear aisle and read-only actor
 // position, with physical keyboard and mouse input for every interaction.
 await turn(0,-.1);const start=await state();
 if(start.position[2]>6){await go(0,3.05);await go(2,.75);}
 else if(start.position[0]<-3.8){await go(0,-5.3);await go(2,.75);}
 else await go(2,.75);
 await p.waitForFunction(id=>!!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).routines?.actors?.[id],id,{timeout:30000});
 for(let attempt=0;attempt<4;attempt++){
  await turn(0,-.1);const before=await state();
  if(before.position[0]<-3.8){await go(0,-5.3);await go(2,.75);}else await go(2,.75);
  const a=(await state()).routines.actors[id].position;
  const preferred=a[0]<-5?1.4:-1.4;
  await go(0,Math.max(-11,Math.min(11,a[0]+preferred*(attempt%2?-1:1))));
  const b=(await state()).routines.actors[id].position;
  await go(2,Math.max(-1.2,Math.min(.9,b[2]+1.1)));
  const s=await state(),target=s.routines.actors[id].position;
  const dx=target[0]-s.position[0],dz=target[2]-s.position[2];
  const exactYaw=Math.atan2(-dx,-dz),pitch=Math.atan2(1.15-s.camera_position[1],Math.hypot(dx,dz));
  await turn(exactYaw,pitch);
  if(checkAssistedPrompt){
   // A slight horizontal miss must still produce the ACTUAL visible interact prompt.
   // The native geometry checks establish that the center ray misses the target.
   await turn(exactYaw+(attempt%2?-.18:.18),pitch);
   try{await p.waitForFunction(id=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).interact_prompt?.toLowerCase().includes(id),id,{timeout:2000});}
   catch{continue}
   await shot('npc-'+id+'-assisted-prompt');
  }
  await p.keyboard.press('e');await p.waitForTimeout(300);
  const actual=(await state()).dialog;
  if(actual.toLowerCase().includes(id)||(alternateDialog&&actual===alternateDialog))return;
  if(actual && (await state()).choices.includes('End conversation'))await pick('End conversation');
  else if(actual)throw Error('Unexpected panel while approaching '+id+': '+actual);
 }
 throw Error('Could not reach exact coworker '+id);
}
const profiles=[];
const campaignStages=[];
async function campaignCheckpoint(label){
 if(!fullCampaign)return;
 const s=await state();
 const marker={label,location:s.location,stage:s.stage,wetlandComplete:s.wetland.completed,storyOutcome:s.story.outcome,storyEnded:s.story.ended};
 campaignStages.push(marker);
 await fs.writeFile(path.join(out,'campaign-progress.json'),JSON.stringify({complete:false,scope:"first-three-chapters",stages:campaignStages},null,2));
 console.log('CAMPAIGN CHECKPOINT',label);
}
async function profile(label,throttle=1){
 // Keep gameplay clocks untouched. Throttled profiles use a separate fresh context.
 await p.waitForTimeout(3000);
 const timing=await p.evaluate(()=>new Promise(resolve=>{const a=[];let previous=performance.now(),start=previous;function tick(t){a.push(t-previous);previous=t;if(t-start<5000)requestAnimationFrame(tick);else{a.shift();a.sort((x,y)=>x-y);resolve({medianMs:a[Math.floor(a.length*.5)],p95Ms:a[Math.floor(a.length*.95)],frames:a.length,jsHeap:performance.memory?.usedJSHeapSize||null})}}requestAnimationFrame(tick)}));
 profiles.push({label,throttle,browser:c.browser().version(),viewport:p.viewportSize(),timing,state:await state()});

}
let local;try{
 if(process.argv.includes('--serve-local'))local=await require('./test-server.cjs').start();
 if(process.argv.includes("--audio"))await require("./audio-browser-route.cjs").installProbe(p);
 if(process.argv.includes("--dialogue-continuity"))await require("./audio-browser-route.cjs").installContinuityProbe(p);
 await p.goto(local?.url||process.argv.slice(2).find(v=>/^https?:/.test(v))||'http://127.0.0.1:8910/');
 await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});
 if(resumeCalibration||resumeKnows||resumeEncounter){
   const bytes=await fs.readFile(process.env.TEST_STORAGE_STATE),storage=JSON.parse(bytes),companion=path.dirname(process.env.TEST_STORAGE_STATE);
   assert(storage.origins.some(o=>o.origin===new URL(local.url).origin),'Calibration checkpoint origin must match local TEST_PORT');
   if(resumeEncounter){
     assert.equal(path.basename(process.env.TEST_STORAGE_STATE),'after-hours-encounter-checkpoint.json');
     const provenance=JSON.parse(await fs.readFile(path.join(companion,'result.json'),'utf8'));
     assert(provenance.physicalInput&&provenance.caseProgressInjectedByRoute===false&&!provenance.errors.length&&!provenance.logs.length);
     await require('./after-hours-browser-route.cjs').direct({p,state,pick,npc,shot});
     assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);
     await fs.writeFile(path.join(out,'result.json'),JSON.stringify({physicalInput:true,caseProgressInjectedByRoute:false,checkpointSha256:require('node:crypto').createHash('sha256').update(bytes).digest('hex'),errors,logs,final:await state()},null,2));return;
   }
   assert.equal(path.basename(process.env.TEST_STORAGE_STATE),'story-entry-checkpoint.json');
   const evidence=JSON.parse(await fs.readFile(path.join(companion,'campaign-progress.json'),'utf8'));
   assert(evidence.complete&&evidence.stages.some(x=>x.label==='missing-sample-completed-reloaded'&&x.stage===5)&&evidence.stages.some(x=>x.label==='mile-nine-completed-reloaded'&&x.wetlandComplete));
   if(resumeKnows){
     const stance=process.env.TEST_KNOWS_STANCE;assert(['open','boundary'].includes(stance),'TEST_KNOWS_STANCE must be open or boundary');
     await require('./someone-knows-browser-route.cjs')({p,state,pick,npc,shot,settings150,stance});
     if(resumeAfterHours)await require('./after-hours-browser-route.cjs')({p,state,pick,npc,shot,out});
   }else await require('./calibration-browser-route.cjs')({p,state,pick,go,turn,shot,out,settings150});
   assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);
   await fs.writeFile(path.join(out,'result.json'),JSON.stringify({physicalInput:true,caseProgressInjectedByRoute:false,checkpointSha256:require('node:crypto').createHash('sha256').update(bytes).digest('hex'),errors,logs,final:await state()},null,2));return;
 }
 if(resumeApartmentVisual){
  const start=await state(),bytes=await fs.readFile(process.env.TEST_STORAGE_STATE),storage=JSON.parse(bytes),companion=path.dirname(process.env.TEST_STORAGE_STATE);
  assert(storage.origins.some(o=>o.origin===new URL(local.url).origin),'Apartment checkpoint origin must match TEST_PORT');
  assert.equal(path.basename(process.env.TEST_STORAGE_STATE),'chapter-three-completed-checkpoint.json');
  const result=JSON.parse(await fs.readFile(path.join(companion,'result.json'),'utf8')),campaign=JSON.parse(await fs.readFile(path.join(companion,'campaign-progress.json'),'utf8'));
  assert(result.physicalInput&&campaign.complete&&result.final.story.ended&&result.final.wetland.completed);
  assert.equal(start.stage,5);assert(start.story.ended&&!start.finale.started);
  await require('./apartment-lamp-browser-route.cjs')({p,c,state,pick,go,turn,shot,out});
  assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);
  await fs.writeFile(path.join(out,'result.json'),JSON.stringify({physicalInput:true,caseProgressInjectedByRoute:false,checkpointSha256:require('node:crypto').createHash('sha256').update(bytes).digest('hex'),errors,logs,final:await state()},null,2));
  console.log('EARNED APARTMENT LAMP VISUAL / INPUT / RELOAD PASS');return;
 }
 if(resumeCourtReview){
  const initial=await state(),bytes=await fs.readFile(process.env.TEST_STORAGE_STATE),storage=JSON.parse(bytes),companion=path.dirname(process.env.TEST_STORAGE_STATE);
  assert(storage.origins.some(o=>o.origin===new URL(local.url).origin),'Court review checkpoint origin must match TEST_PORT');
  assert.equal(path.basename(process.env.TEST_STORAGE_STATE),'finale-ending-checkpoint.json');
  const result=JSON.parse(await fs.readFile(path.join(companion,'result.json'),'utf8'));
  const earned=JSON.parse(await fs.readFile(path.join(companion,'finale-checkpoints.json'),'utf8'));
  assert(result.physicalInput&&result.caseProgressInjectedByRoute===false&&earned.physicalInput&&earned.endingReviewReadOnly&&earned.priorOutcomesPreserved);
  assert.equal(initial.finale.beat,5);assert.equal(initial.finale.ending,earned.route);assert.deepEqual(initial.finale,earned.finale);
  const readProgress=()=>p.evaluate(()=>Object.fromEntries(['case.v2','wetland.v1','social.v1','story.v1','relationships.v1','forensics.v1','finale.v1'].map(key=>[key,localStorage.getItem('homicidal-tendencies-godot.'+key)])));
  const before=await readProgress();await settings150();assert.deepEqual(await readProgress(),before);
  await require('./court-review-browser-route.cjs')({p,state,pick,shot,out,route:earned.route,readProgress,before});
  assert.deepEqual(await readProgress(),before);assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);
  await fs.writeFile(path.join(out,'result.json'),JSON.stringify({physicalInput:true,caseProgressInjectedByRoute:false,route:earned.route,checkpointSha256:require('node:crypto').createHash('sha256').update(bytes).digest('hex'),allSevenRecordsUnchanged:true,errors,logs,final:await state()},null,2));
  console.log('EARNED COMPLETED COURT REVIEW / DARK EXCLUSION PASS',earned.route);return;
 }
 if(resumeFinale){
  const start=await state(),bytes=await fs.readFile(process.env.TEST_STORAGE_STATE),storage=JSON.parse(bytes);
  assert(storage.origins.some(o=>o.origin===new URL(local.url).origin),'Finale checkpoint origin must match TEST_PORT');
  const companion=path.dirname(process.env.TEST_STORAGE_STATE);
  const result=JSON.parse(await fs.readFile(path.join(companion,'result.json'),'utf8'));
  assert(result.physicalInput&&result.final.story.ended&&result.final.wetland.completed&&result.final.stage===5,'Require companion actual-input completed chapter-three evidence');
  if(finaleOfficial){
   assert.equal(path.basename(process.env.TEST_STORAGE_STATE),'chapter-three-completed-checkpoint.json');
   const campaign=JSON.parse(await fs.readFile(path.join(companion,'campaign-progress.json'),'utf8'));
   assert(campaign.complete&&campaign.stages.some(x=>x.label==='fresh-title'&&x.stage===0)&&campaign.stages.some(x=>x.label==='second-signature-completed-reloaded'&&x.storyEnded));
   assert.equal(start.story.outcome,'record');
  }else{
   assert.equal(path.basename(process.env.TEST_STORAGE_STATE),'private-ending-checkpoint.json');
   const provenance=JSON.parse(await fs.readFile(path.join(companion,'private-entry.json'),'utf8'));
   assert(provenance.physicalInput&&provenance.caseProgressInjectedByRoute===false&&start.story.outcome==='leverage'&&start.story.repaired);
  }
  assert.equal(start.stage,5);assert(start.wetland.completed&&start.story.ended);
  assert(start.finale&&!start.finale.started&&!start.finale.route&&!start.finale.ending&&start.finale.evidence.length===0,'A legacy earned chapter-three ending must begin with a fresh finale');
  await fs.writeFile(path.join(out,'finale-entry.json'),JSON.stringify({route:finaleOfficial?'official':'dark',checkpointFile:path.basename(process.env.TEST_STORAGE_STATE),checkpointSha256:require('node:crypto').createHash('sha256').update(bytes).digest('hex'),origin:new URL(local.url).origin,physicalInput:true,caseProgressInjectedByRoute:false,previousOutcome:start.story.outcome},null,2));
  await require('./finale-browser-route.cjs')({p,c,state,pick,go,turn,npc,shot,out,route:finaleOfficial?'official':'dark'});
  assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);
  await fs.writeFile(path.join(out,'result.json'),JSON.stringify({physicalInput:true,caseProgressInjectedByRoute:false,route:finaleOfficial?'official':'dark',errors,logs,final:await state()},null,2));
  console.log('EARNED FINAL CHAPTER ROUTE AND DURABLE RELOAD PASS',finaleOfficial?'official':'dark');return;
 }
 if(resumeArchive){await archiveRoundtrip();assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);console.log('EARNED CHECKPOINT ARCHIVE ROUNDTRIP AND RELOAD PASS');return;}
 if(resumeFreshReset){await resetFromEarnedCheckpoint();assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);console.log('EARNED CHECKPOINT FRESH-RESET AND CONTROLS RELOAD PASS');return;}
 if(resumeForensics){
  const start=await state(),checkpointBytes=await fs.readFile(process.env.TEST_STORAGE_STATE),storage=JSON.parse(checkpointBytes);
  assert(storage.origins.some(o=>o.origin===new URL(local.url).origin),'Checkpoint origin must match TEST_PORT');
  assert.equal(start.stage,5,'Optional lab requires the previously earned completed original case');
  assert.equal(start.location,'metro');assert.equal(start.wetland.completed,true);
  if(resumeAftermath){assert(start.forensics.submitted&&start.forensics.corrected&&start.forensics.rejected);assert(start.forensics.findings.length>0,'Aftermath needs previously earned optional records');}
   else if(resumeForensicsRecovery){
    assert.equal(path.basename(process.env.TEST_STORAGE_STATE),'returned-checkpoint.json');
    assert(start.forensics.rejected&&!start.forensics.submitted&&!start.forensics.corrected&&start.forensics.findings.includes('r3_slide')&&start.forensics.findings.includes('obverse'),'Recovery requires the actual previously earned returned report');
   }else{assert.deepEqual(start.forensics.findings,[]);assert.equal(start.forensics.submitted,false);}
  const provenance={entry:resumeAftermath?'targeted aftermath replay from supplied earned corrected optional-lab checkpoint; no examination replay':'resumed saved local campaign checkpoint, not a fresh campaign',checkpointFile:path.basename(process.env.TEST_STORAGE_STATE),checkpointSha256:require('node:crypto').createHash('sha256').update(checkpointBytes).digest('hex'),origin:new URL(local.url).origin,stage:start.stage,wetlandComplete:start.wetland.completed,storyOutcome:start.story.outcome,caseProgressInjectedByRoute:false};
  // Companion campaign markers can independently document the checkpoint's origin;
  // the route never treats a storage snapshot by itself as proof of prior play.
  try{const companion=JSON.parse(await fs.readFile(path.join(path.dirname(process.env.TEST_STORAGE_STATE),'campaign-progress.json'),'utf8'));provenance.companionCampaignMarkers=(companion.stages||[]).map(x=>({label:x.label,location:x.location,stage:x.stage,wetlandComplete:x.wetlandComplete}));}catch(e){if(e.code!=='ENOENT')throw e;provenance.companionCampaignMarkers=[];}
  await fs.writeFile(path.join(out,'forensic-entry.json'),JSON.stringify(provenance,null,2));
  if(compactForensics)await settings150(false);
 }
 if(resumePrivateEnding){
  const start=await state(),checkpointBytes=await fs.readFile(process.env.TEST_STORAGE_STATE),storage=JSON.parse(checkpointBytes);
  assert(storage.origins.some(o=>o.origin===new URL(local.url).origin),'Preparation checkpoint origin must match TEST_PORT');
  const companion=path.dirname(process.env.TEST_STORAGE_STATE);
  assert.equal(path.basename(process.env.TEST_STORAGE_STATE),'preparation-checkpoint.json','Require the actual earned preparation checkpoint');
  const campaign=JSON.parse(await fs.readFile(path.join(companion,'campaign-progress.json'),'utf8'));
  const result=JSON.parse(await fs.readFile(path.join(companion,'result.json'),'utf8'));
  assert(campaign.complete&&result.physicalInput===true&&result.final.story.ended&&result.final.wetland.completed,'Require companion successful actual-input campaign evidence');
  assert(campaign.stages.some(x=>x.label==='fresh-title'&&x.stage===0)&&campaign.stages.some(x=>x.label==='mile-nine-completed-reloaded'&&x.wetlandComplete)&&campaign.stages.some(x=>x.label==='second-signature-completed-reloaded'&&x.storyEnded),'Companion campaign must record fresh origin and completed prior chapters');
  assert.equal(start.stage,5);assert.equal(start.wetland.location,'apartment','Saved return location must be the preparation desk area');assert.equal(start.wetland.completed,true);
  assert.deepEqual([...start.story.evidence].sort(),['callback','quinn_account','trace_review','voicemail']);
  assert(start.story.compared&&start.story.reviewed&&!start.story.approach&&!start.story.outcome&&!start.story.ended,'Require earned pre-decision preparation, not an assigned ending');
  await fs.writeFile(path.join(out,'private-entry.json'),JSON.stringify({entry:'actual earned preparation checkpoint from completed fresh campaign; independent continuation',checkpointFile:path.basename(process.env.TEST_STORAGE_STATE),checkpointSha256:require('node:crypto').createHash('sha256').update(checkpointBytes).digest('hex'),origin:new URL(local.url).origin,physicalInput:true,caseProgressInjectedByRoute:false,stage:start.stage,fieldCompleted:start.wetland.completed,storyReviewed:start.story.reviewed,companionCampaignMarkers:campaign.stages.map(x=>x.label)},null,2));
 }
 if(fullCampaign){
  const start=await state();
  assert.equal(start.stage,0,'Fresh campaign starts with Missing Sample');
  assert.deepEqual(start.evidence,[]);
  assert.deepEqual(start.wetland.evidence,[]);
  assert.deepEqual(start.story.evidence,[]);
  assert.equal(start.wetland.completed,false);
  assert.equal(start.story.ended,false);
  assert.equal(start.location,'metro');
  await campaignCheckpoint('fresh-title');
 }
 await choose(0);
 if(resumePrivateEnding)await p.waitForFunction(()=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.location==='apartment'&&s.player_active},null,{timeout:30000});
 if(process.argv.includes('--dialogue-continuity')){await require('./audio-browser-route.cjs').runContinuity({p,state,npc,pick,out});assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);console.log('DIALOGUE CONTINUITY PASS');return;}
 await shot('initial-gameplay');
 if(fullCampaign){
  // The optional retained material remains unavailable before the original
  // report; physically inspect the reference workstation and packet route.
  await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-10);await go(2,1);await turn(Math.PI/2,-.17);await p.keyboard.press('e');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.tab==='scope');
  const preLab=await state();assert.equal(preLab.stage,0);assert.equal(preLab.workstation.slide,'control');
  for(const id of ['object','photos','report','harry'])assert.equal(preLab.workstation.controls[id].enabled,false,`Retained ${id} is locked before report`);
  await shot('pre-report-reference-only');await p.keyboard.press('Escape');
  await p.waitForFunction(()=>!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.tab);
  await turn(0,-.1);await go(2,-6);await turn(Math.PI/2,-.2);await p.keyboard.press('e');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.tab==='object');
  const lockedPacket=await state();assert(!lockedPacket.workstation.controls.record_label,'Locked packet must not expose transcription');assert.deepEqual(lockedPacket.forensics.findings,[]);
  await shot('pre-report-packet-locked');await p.keyboard.press('Escape');
  await p.waitForFunction(()=>!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).workstation?.tab);
  await turn(0,-.1);await go(2,0);await go(0,-5.3);
 }
 const wrong=process.argv.includes('--wrong');const resume=resumeForensics||process.argv.includes('--resume-wetland')||process.argv.includes('--resume-story');if(!resume){
 for(const id of (wrong?['access','duty','transfer','lab','sample','file']:['lab','transfer','file','sample']))await doc(id);
 await npc('doakes');assert((await state()).choices.includes('Question the intact seal and route'));await pick('Ask what you personally observed');await pick('End conversation');
 if(wrong){await p.keyboard.press('j');await pick('File allegation: Voss deliberately diverted the sample');assert.equal((await state()).trust,0);await pick('Review notebook');await pick('Close notebook');}
 await p.keyboard.press('j');
 await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='CASE NOTEBOOK');
 assert((await state()).body.includes('Compare dispatch and intake / READY (2 of 2 records)'));
 assert((await state()).body.includes('Compare analysis and transport / READY (2 of 2 records)'));
 await pick('Compare dispatch and intake');
 assert((await state()).body.includes('Compare dispatch and intake / RECORDED (2 of 2 records)'));
 await pick('Compare analysis and transport');
 assert((await state()).body.includes('Compare analysis and transport / RECORDED (2 of 2 records)'));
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
 await campaignCheckpoint('missing-sample-completed-reloaded');
 if(process.argv.includes('--exercise-roundtrip')){
  const completed=await state();await pick('Archive stealth exercise');await pick('Enter exercise');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard,{},{timeout:30000});
  await p.keyboard.press('Escape');await p.waitForTimeout(200);await pick('Return to Miami Metro');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='metro');
  assert.equal((await state()).stage,5);assert.deepEqual((await state()).evidence,completed.evidence);assert.equal((await state()).trust,completed.trust);
  await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 }
 }
 if(process.argv.includes('--wetland')){
  if((await state()).dialog==='HOMICIDAL TENDENCIES')await choose(0);
  if(!resume){await doc('field_lead');
  assert((await state()).wetland.evidence.includes('field_lead'));
  await turn(0,-.1);await go(0,3.05);await go(2,9.5);await go(0,5.2);await turn(Math.PI,0);
  await p.keyboard.press('e');await p.waitForTimeout(300);await pick('Travel to Mile Nine');}
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='swamp'&&JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard,{},{timeout:30000});
  await shot('wetland-arrival');await p.keyboard.press('v');await p.waitForTimeout(300);assert((await state()).third_person);await shot('wetland-third-person');await p.keyboard.press('v');if(!fullCampaign)await profile('wetland-arrival');
  await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});await choose(0);
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='swamp'&&JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard,{},{timeout:30000});
  assert.equal((await state()).stage,5,'Original completed case survives outdoor reload');
  await turn(0,-.1);await go(2,6.3);await go(0,-4);await go(2,5.6);await turn(0,-.35);
  await p.keyboard.press('e');await p.waitForTimeout(300);assert.match((await state()).dialog,/SCREENING/);await pick('Record document and close');
  await turn(0,-.1);await go(0,-2);await go(2,-8.4);await turn(0,-.55);
  await p.keyboard.press('e');await p.waitForTimeout(300);assert.match((await state()).dialog,/COOLER/);await pick('Next page');await pick('Record document and close');await shot('wetland-cooler');
  await p.keyboard.press('j');await p.waitForTimeout(300);
  assert(!(await state()).choices.includes('Finding: unrelated survey container'),'Supported finding must not be previewed before comparing both sources');
  if(process.argv.includes('--wetland-caught')){await pick('Claim: missing evidence package (seal Q442) was dumped here');await pick('Review the field notebook');}
  await pick('Close notebook');
  await turn(0,-.1);await go(0,0);await go(2,-14.3);await go(0,7);
  if(process.argv.includes('--wetland-caught')){
   await go(2,-12.5);await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).wetland.escorted,{},{timeout:60000});
   await shot('wetland-challenge');await pick('Accept the supervised inspection');
   await p.waitForFunction(()=>{const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard;return Math.hypot(g.position[0]-7,g.position[2]+12.5)>3},{},{timeout:30000});
   await turn(Math.PI,-.35);
  }else{
   // Observe a real patrol moving south away from the log, then use its blind side.
   await p.waitForFunction(()=>{const g=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard;return g.mode==='Patrolling'&&g.position[0]<5.5&&g.position[2]>-8.4&&g.position[2]<-6.5},{},{timeout:90000});
   await p.keyboard.press('c');await go(2,-12.5);await turn(Math.PI,-.06);
  }
  await p.keyboard.press('e');await p.waitForTimeout(300);assert.match((await state()).dialog,/SURVEY RETRIEVAL/);await pick('Next page');await pick('Record document and close');
  await shot('wetland-survey-bank');await p.keyboard.press('j');await p.waitForTimeout(300);
  assert((await state()).body.includes('Compare cooler tag and survey log / READY (2 of 2 records)'));
  await pick('Compare cooler tag and survey log');
  assert((await state()).body.includes('Compare cooler tag and survey log / RECORDED (2 of 2 records)'));
  await pick('Finding: unrelated survey container');
  assert((await state()).wetland.finding);await shot('wetland-deduction');await pick('Close notebook');
  if(!(await state()).wetland.escorted){await turn(0,-.1);await go(2,-14.3);assert.equal((await state()).wetland.seen,false,'Timed cover approach must remain unobserved');await go(0,0);await p.keyboard.press('c');}
  else {await turn(0,-.1);await go(0,0);}
  await go(2,6.3);await go(0,0);await go(2,13.1);await turn(Math.PI,-.2);await p.keyboard.press('e');await p.waitForTimeout(300);await pick('Return to Miami Metro');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).location==='metro');
  await npc('batista');await pick('Submit Mile Nine follow-up finding');assert((await state()).wetland.completed);assert.equal((await state()).stage,5);await shot('wetland-complete');await pick('End conversation');
  await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert((await state()).wetland.completed);assert.equal((await state()).stage,5);
  await campaignCheckpoint('mile-nine-completed-reloaded');
 }
 if(process.argv.includes('--finish-wetland')){await npc('batista');await pick('Submit Mile Nine follow-up finding');assert((await state()).wetland.completed);await shot('wetland-complete');await pick('End conversation');await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assert((await state()).wetland.completed);assert.equal((await state()).stage,5);}
 if(process.argv.includes('--audio'))await require('./audio-browser-route.cjs').run({p,c,state,choose,pick,go,turn,shot,out,profile});
 if(process.argv.includes('--forensics'))await require('./forensic-browser-route.cjs')({p,c,state,choose,pick,go,turn,npc,shot,out});
 if(process.argv.includes('--interiors'))await require('./interior-browser-route.cjs')({p,c,state,pick,go,turn,shot,out});
 if(process.argv.includes('--layout'))await require('./layout-browser-route.cjs')({p,c,state,pick,go,turn,shot,out});
 if(process.argv.includes('--polish'))await require('./polish-browser-route.cjs')({p,c,state,pick,go,turn,shot,out,doc});
 if(process.argv.includes('--reactive'))await require('./reactive-browser-route.cjs')({p,c,state,choose,pick,go,turn,shot,out});
 if(process.argv.includes('--story'))await require('./story-browser-route.cjs')({p,c,state,choose,pick,go,turn,npc,doc,shot,out});
 if(fullCampaign){
  const final=await state();
  assert.equal(final.stage,5);
  assert(final.wetland.completed);
  assert.equal(final.story.outcome,'record');
  assert(final.story.ended);
  assert.equal(final.location,'apartment');
  await campaignCheckpoint('second-signature-completed-reloaded');
 }
 if(process.argv.includes('--settings-test')){
  await p.keyboard.press('Escape');await pick('Settings');
  const volume='Ambient volume: cycle mute / 25 / 50 / 75 / 100%';
  for(let i=0;i<6&&!/Ambient volume: 0%/.test((await state()).body);i++)await pick(volume);
  assert.match((await state()).body,/Ambient volume: 0%/);await pick('Back');await pick('Resume');await p.waitForTimeout(1000);
  await p.keyboard.press('Escape');await pick('Settings');await pick(volume);assert.match((await state()).body,/Ambient volume: 25%/);await pick('Back');await pick('Resume');await p.waitForTimeout(1000);
  await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});await pick('Settings and controls');assert.match((await state()).body,/Ambient volume: 25%/);await shot('audio-settings-reloaded');await pick('Back');
 }
 if(process.argv.includes('--restart-in-field')){
  await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,3.05);await go(2,9.5);await go(0,5.2);await turn(Math.PI,0);await p.keyboard.press('e');await pick('Travel to Mile Nine');
  await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard);
  const priorControls=await controlsRecord(),priorInteract=(await state()).interact;
  assert((await state()).social.work_credits.length>0,'Original play must have earned work credits before resetting');
  await p.keyboard.press('Escape');await pick('Main menu');await confirmFreshReset();
  await p.waitForFunction(()=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.dialog==='HOMICIDAL TENDENCIES'&&s.location==='metro'});
  assertFreshCase(await state());assert.equal((await state()).interact,priorInteract);assert.equal(await controlsRecord(),priorControls);
  await choose(0);await p.keyboard.press('e');await p.waitForTimeout(300);assert.match((await state()).dialog,/CHAIN OF CUSTODY/);await shot('fresh-case-at-desk');
  await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});assertFreshCase(await state());assert.equal((await state()).interact,priorInteract);assert.equal(await controlsRecord(),priorControls);
 }
 const travelCycles=[];
 if(process.argv.includes('--travel-cycles')){
  const memorySession=await c.newCDPSession(p);
  if((await state()).dialog==='HOMICIDAL TENDENCIES')await choose(0);
  for(let cycle=0;cycle<3;cycle++){
   await turn(0,-.1);
   if((await state()).position[0]<0){await go(0,-5.3);await go(2,0);}
   await go(0,3.05);await go(2,9.5);await go(0,5.2);await turn(Math.PI,0);await p.keyboard.press('e');await pick('Travel to Mile Nine');
   await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).guard);await p.waitForTimeout(2000);
   const outdoor=await state();await turn(Math.PI,-.2);await go(2,13.1);await p.keyboard.press('e');await pick('Return to Miami Metro');await p.waitForTimeout(2000);
   const metro=await state();await memorySession.send('HeapProfiler.collectGarbage');const gcHeap=await memorySession.send('Runtime.getHeapUsage');travelCycles.push({cycle,gcHeap,outdoor:{nodes:outdoor.live_nodes,videoBytes:outdoor.performance.video_bytes},metro:{nodes:metro.live_nodes,videoBytes:metro.performance.video_bytes},jsHeap:await p.evaluate(()=>performance.memory?.usedJSHeapSize||null)});
  }
  await memorySession.detach();
 }
 assert.deepEqual(errors,[]);assert.deepEqual(logs,[]);await fs.writeFile(path.join(out,'result.json'),JSON.stringify({wrong,final:await state(),errors,logs,profiles,travelCycles,physicalInput:true,fullCampaign,campaignStages},null,2));if(fullCampaign){await fs.writeFile(path.join(out,'campaign-progress.json'),JSON.stringify({complete:true,scope:"first-three-chapters",stages:campaignStages},null,2));console.log('FIRST THREE CHAPTERS INPUT PASS / all three chapter endings reloaded; finale routes separate');}console.log('NONLINEAR CASE PASS',wrong?'recovery':'clean');
}catch(e){await c.storageState({path:path.join(out,'failure-checkpoint.json')}).catch(()=>{});console.error({errors,logs,state:await state().catch(()=>null)});await shot('failure').catch(()=>{});throw e;}finally{await p.evaluate(()=>document.exitPointerLock?.()).catch(()=>{});await c.close();await b?.close();await local?.close();}})().catch(e=>{console.error(e);process.exitCode=1});
