// Earned fourth-chapter continuation, actual input only. No state injection.
const assert=require('node:assert/strict'),fs=require('node:fs/promises'),path=require('node:path');
module.exports=async({p,c,state,pick,go,turn,npc,shot,out,route})=>{
 const waitDialog=title=>p.waitForFunction(title=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog===title,title,{timeout:20000});
 const waitLocation=location=>p.waitForFunction(location=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.location===location&&s.player_active},location,{timeout:30000});
 const use=async()=>{await p.keyboard.press('e');await p.waitForTimeout(350)};
 const title='HOMICIDAL TENDENCIES';
 const before=await state();
 const stablePrior=s=>({stage:s.stage,trust:s.trust,accused:s.accused,corrected:s.corrected,evidence:s.evidence,comparisons:s.comparisons,story:s.story,forensics:s.forensics,wetland:{...s.wetland,location:undefined}});
 const prior=stablePrior(before);
 const legacyBytes=()=>p.evaluate(()=>Object.fromEntries(['case.v2','wetland.v1','social.v1','story.v1','relationships.v1','forensics.v1'].map(key=>[key,localStorage.getItem('homicidal-tendencies-godot.'+key)])));
 const durableFinale=()=>p.evaluate(()=>localStorage.getItem('homicidal-tendencies-godot.finale.v1'));
 const checkpoints=[],waterMotionChecks=[];
 // Fixed-camera scenes do not move the player or NPCs. Compare actual rendered
 // water pixels over time, keeping the modal and saved record unchanged.
 async function assertWaterMotion(label,clip){
  const snapshot=(await state()).finale;
  await p.waitForTimeout(250);
  const first=await p.screenshot({clip,path:path.join(out,label+'-water-before.png')});
  await p.waitForTimeout(900);
  const second=await p.screenshot({clip,path:path.join(out,label+'-water-after.png')});
  const digest=b=>require('node:crypto').createHash('sha256').update(b).digest('hex');
  assert.notEqual(digest(first),digest(second),label+': rendered water region must visibly change');
  // Pixel change must be perceptible, not merely different compressed PNG
  // bytes when only a few very dark pixels vary. Decode via browser canvas.
  const stats=await p.evaluate(async ([a,b])=>{
   async function pixels(data){
    const img=new Image();img.src='data:image/png;base64,'+data;
    await img.decode();
    const c=document.createElement('canvas');c.width=img.width;c.height=img.height;
    const x=c.getContext('2d');x.drawImage(img,0,0);
    return x.getImageData(0,0,c.width,c.height).data;
   }
   const x=await pixels(a),y=await pixels(b),count=x.length/4;
   let delta=0,changed=0,luma=0;
   for(let i=0;i<x.length;i+=4){
    const u=.299*x[i]+.587*x[i+1]+.114*x[i+2];
    const v=.299*y[i]+.587*y[i+1]+.114*y[i+2];
    const d=Math.abs(u-v);delta+=d;changed+=d>2?1:0;luma+=u;
   }
   return {meanDelta:delta/count,meaningfulFraction:changed/count,meanLuma:luma/count};
  },[first.toString('base64'),second.toString('base64')]);
  assert(stats.meanDelta>1.0 && stats.meaningfulFraction>.07,label+': ripple motion should be visible: '+JSON.stringify(stats));
  if(label==='harbor-arrival'){
   const dock=await p.screenshot({clip:{x:610,y:790,width:280,height:90},path:path.join(out,'harbor-dock-visibility.png')});
   const dockLuma=await p.evaluate(async data=>{
    const img=new Image();img.src='data:image/png;base64,'+data;await img.decode();
    const c=document.createElement('canvas');c.width=img.width;c.height=img.height;
    const x=c.getContext('2d');x.drawImage(img,0,0);
    const d=x.getImageData(0,0,c.width,c.height).data;let sum=0;
    for(let i=0;i<d.length;i+=4)sum+=.299*d[i]+.587*d[i+1]+.114*d[i+2];
    return sum/(d.length/4);
   },dock.toString('base64'));
   assert(dockLuma>48,'Dock must remain readable in the nighttime arrival: '+dockLuma);
   stats.dockLuma=dockLuma;
  }
  assert.deepEqual((await state()).finale,snapshot);
  waterMotionChecks.push({label,clip,before:digest(first),after:digest(second),checkpointUnchanged:true,stats});
 }
 async function assertScene(kind,camera){const s=await state();assert.equal(s.finale_scene,kind);if(camera)assert.equal(s.finale_camera,camera);if(kind)assert.equal(s.player_active,false);}
 async function reloadResume(label,dialog,scene='',camera=''){
  const before=await state(),saved=await durableFinale();assert(saved,'Finale transition must be durably checkpointed');
  await p.reload({waitUntil:'domcontentloaded'});await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:75000});await waitDialog(title);
  assert.deepEqual((await state()).finale,before.finale,`${label} restored exact finale record`);assert.equal(await durableFinale(),saved);
  await pick('Continue The Last Ledger');await waitDialog(dialog);await assertScene(scene,camera);
  assert.deepEqual(stablePrior(await state()),prior);checkpoints.push(label);
 }
 async function toMetro(){
  if((await state()).location==='metro')return;
  assert.equal((await state()).location,'apartment');
  await turn(0,-.1);await go(2,5.4);await go(0,-7);await turn(Math.PI,-.1);await use();await waitLocation('metro');
 }
 async function toApartment(){
  if((await state()).location==='apartment')return;
  assert.equal((await state()).location,'metro');await turn(0,-.1);await go(2,.75);await go(0,3.05);await go(2,9.5);await go(0,3.6);await turn(Math.PI,-.1);await use();await pick('Go home');await waitLocation('apartment');
 }
 await pick('Begin The Last Ledger');await waitDialog('THE LAST LEDGER / INVESTIGATION');
 assert((await state()).finale.started);assert.deepEqual((await state()).finale.evidence,[]);
 await pick('Open Last Ledger notebook');await waitDialog('THE LAST LEDGER / NOTEBOOK');
 assert((await state()).body.includes('No Last Ledger records collected'));
 assert(!(await state()).body.includes('Elias Mercer'),'Uncollected facts unavailable in notebook');
 await pick('Compare the three recorded sources');await waitDialog('THE LAST LEDGER / COMPARISON NEEDS RECORDS');
 assert(!(await state()).finale.compared&&!(await state()).finale.route);
 await pick('Back to Last Ledger notebook');await pick('Close notebook');await waitDialog('');
 await toMetro();
 await npc('batista','THE LAST LEDGER / REFERRAL');await waitDialog('THE LAST LEDGER / REFERRAL');
 assert.deepEqual((await state()).finale.evidence,[]);await pick('Record the referral');await waitDialog('');
 assert.deepEqual((await state()).finale.evidence,['referral']);
 await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-10);await go(2,-.5);await turn(Math.PI/2,-.28);await use();await waitDialog('THE LAST LEDGER / LEDGER');
 assert.deepEqual((await state()).finale.evidence,['referral']);await pick('Record the ledger');await waitDialog('');
 assert.deepEqual((await state()).finale.evidence,['referral','ledger']);
 await turn(0,-.1);await go(0,-5.3);await go(2,0);
 await toApartment();await turn(0,-.1);await go(0,-4.8);await go(2,4.9);await turn(0,-.32);
 const phoneBefore=(await state()).finale,phoneBytes=await durableFinale(),phonePrior=await legacyBytes();
 await use();await waitDialog('THE LAST LEDGER / ANSWERING MACHINE');
 assert.deepEqual((await state()).choices,["Read Cruz's message transcript","Put down receiver"]);
 assert.match((await state()).body,/Transcript available.*Voice playback is unavailable/s);await shot('phone-message-menu');
 assert.deepEqual((await state()).finale,phoneBefore);
 await pick("Read Cruz's message transcript");await waitDialog('THE LAST LEDGER / ACCOUNT');
 assert.match((await state()).body,/RECORDED MESSAGE \/ TRANSCRIPT/);
 assert.match((await state()).body,/Elena Cruz.*Mercer/s);await shot('phone-witness-transcript');
 assert.deepEqual((await state()).finale,phoneBefore,'Reading the actual transcript does not record the account');
 assert.equal(await durableFinale(),phoneBytes);
 await pick('Return to answering machine');await waitDialog('THE LAST LEDGER / ANSWERING MACHINE');
 await pick('Put down receiver');await waitDialog('');
 assert.deepEqual((await state()).finale,phoneBefore);assert.equal(await durableFinale(),phoneBytes);
 await use();await waitDialog('THE LAST LEDGER / ANSWERING MACHINE');
 await pick("Read Cruz's message transcript");await waitDialog('THE LAST LEDGER / ACCOUNT');
 await pick('Record the account');await waitDialog('');
 assert.deepEqual((await state()).finale.evidence,['referral','ledger','account']);
 assert.equal((await state()).finale.puzzle_step,3);assert.equal((await state()).finale.mistakes,phoneBefore.mistakes);assert.equal((await state()).finale.beat,0);
 assert.deepEqual(await legacyBytes(),phonePrior,'Account record cannot modify any earlier case');
 const afterPhone=(await state()).finale,afterPhoneBytes=await durableFinale();
 await use();await waitDialog('THE LAST LEDGER / ANSWERING MACHINE');
 await pick("Read Cruz's message transcript");await waitDialog('THE LAST LEDGER / ACCOUNT');
 assert((await state()).body.includes('RECORDED COPY'));assert(!(await state()).choices.includes('Record the account'));
 await pick('Put down receiver');await waitDialog('');
 assert.deepEqual((await state()).finale,afterPhone);assert.equal(await durableFinale(),afterPhoneBytes);

 await p.keyboard.press('j');await waitDialog('THE LAST LEDGER / NOTEBOOK');
 await pick('Compare the three recorded sources');assert((await state()).finale.compared);
 await pick('Continue The Last Ledger');await waitDialog('THE LAST LEDGER / YOUR DECISION');
 const previousBytes=await legacyBytes();assert.deepEqual(stablePrior(await state()),prior);
 if(route==='official'){
  await pick('Refer the corroborated record');await waitDialog('THE LAST LEDGER / OFFICIAL REFERRAL');await assertScene('');
  await reloadResume('official-decision','THE LAST LEDGER / OFFICIAL REFERRAL');
  await pick('File the corroborated referral');await waitDialog('THE LAST LEDGER / EXPERT TESTIMONY');await assertScene('courtroom','CourtroomCamera');assert.equal((await state()).finale.beat,2);await shot('courtroom-testimony');
  await reloadResume('official-testimony-pending','THE LAST LEDGER / EXPERT TESTIMONY','courtroom','CourtroomCamera');
  await pick('Give the expert testimony');await waitDialog('THE LAST LEDGER / COURT OUTCOME');await assertScene('courtroom_outcome','WitnessCamera');assert.equal((await state()).finale.beat,3);await shot('courtroom-outcome');
  await reloadResume('official-court-outcome','THE LAST LEDGER / COURT OUTCOME','courtroom_outcome','WitnessCamera');
  await pick('Acknowledge the court outcome');await waitDialog('THE LAST LEDGER / AFTERMATH');await assertScene('');
  await reloadResume('official-referral-filed','THE LAST LEDGER / AFTERMATH');
 }else{
  await pick('Choose private reckoning');await waitDialog('THE LAST LEDGER / PERSONAL CHOICE');
  assert.equal((await state()).finale.route,'');await pick('Return to the decision');await waitDialog('THE LAST LEDGER / YOUR DECISION');
  await pick('Choose private reckoning');await pick('Proceed with the private choice');await waitDialog('THE LAST LEDGER / THE ROOM');await assertScene('dark_room','FinaleCamera');await shot('dark-room');
  await reloadResume('dark-commit','THE LAST LEDGER / THE ROOM','dark_room','FinaleCamera');
  await pick('Fade before the encounter');await waitDialog('THE LAST LEDGER / HARBOR ARRIVAL');await assertScene('harbor','HarborCamera');await shot('harbor-arrival');await assertWaterMotion('harbor-arrival',{x:1135,y:425,width:255,height:100});
  await reloadResume('harbor-arrival','THE LAST LEDGER / HARBOR ARRIVAL','harbor','HarborCamera');
  await pick('Board the boat');await waitDialog('THE LAST LEDGER / REFLECTION');await assertScene('boat','BoatCamera');await shot('aboard-boat');await assertWaterMotion('aboard-boat',{x:640,y:470,width:220,height:100});
  await reloadResume('ordinary-boat-boarding','THE LAST LEDGER / REFLECTION','boat','BoatCamera');
  await pick('Accept responsibility for your choice');await waitDialog('THE LAST LEDGER / AFTERMATH');await assertScene('boat','BoatCamera');await shot('harbor-aftermath');
  await reloadResume('dark-reflection','THE LAST LEDGER / AFTERMATH','boat','BoatCamera');
 }
 await pick('Close The Last Ledger');
 await waitDialog(route==='official'?'THE LAST LEDGER / ON THE RECORD':'THE LAST LEDGER / A PRIVATE RECKONING');
 assert.equal((await state()).finale.ending,route);await assertScene(route==='dark'?'boat':'',route==='dark'?'BoatCamera':undefined);await shot('fourth-ending');
 const finalRecord=await durableFinale();const finalState=(await state()).finale;
 assert.deepEqual(stablePrior(await state()),prior);assert.deepEqual(await legacyBytes(),previousBytes,'Finale modal decisions do not write prior records');
 await pick('Return to title');await waitDialog(title);assert((await state()).body.includes('INVESTIGATION COMPLETE'));await assertScene('');await shot('completed-title');
 await p.reload({waitUntil:'domcontentloaded'});await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:75000});await waitDialog(title);
 assert.deepEqual((await state()).finale,finalState);assert.equal(await durableFinale(),finalRecord);
 await c.storageState({path:path.join(out,'finale-ending-checkpoint.json')});
 const completedBytes=await legacyBytes();await pick('Review ending');await waitDialog(route==='official'?'THE LAST LEDGER / ON THE RECORD':'THE LAST LEDGER / A PRIVATE RECKONING');
 assert.equal(await durableFinale(),finalRecord);assert.deepEqual(await legacyBytes(),completedBytes);await assertScene('');
 await pick('Return to title');await waitDialog(title);
 await fs.writeFile(path.join(out,'finale-checkpoints.json'),JSON.stringify({physicalInput:true,route,checkpointLabels:checkpoints,waterMotionChecks,priorOutcomesPreserved:true,endingReviewReadOnly:true,finale:finalState},null,2));
};
