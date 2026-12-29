// Uses the existing harness's real keyboard/mouse navigation. Checkpoints are
// captured from the browser after actual play; no mission variables are injected.
const assert=require('node:assert/strict');const path=require('node:path');
module.exports=async function({p,c,state,choose,pick,go,turn,npc,doc,shot,out}){
 const wait=async()=>{await p.waitForFunction(()=>!!document.querySelector('canvas')?.getAttribute('data-game-state'),{},{timeout:60000});};
 const read=async()=>{while((await state()).choices.includes('Next page'))await pick('Next page');await pick('Record document and close');};
 const use=async()=>{await p.keyboard.press('e');await p.waitForTimeout(300);};
 const location=async name=>{await p.waitForFunction(name=>{const s=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state'));return s.location===name&&s.player_active},name);};
 async function home(){
  await turn(0,-.1);await go(2,.75);await go(0,3.05);await go(2,9.5);await go(0,3.6);await turn(Math.PI,-.1);await use();await pick('Go home');await location('apartment');
 }
 async function metro(){
  await turn(0,-.1);await go(2,5.4);await go(0,-7);await turn(Math.PI,-.1);await use();await location('metro');
 }
 async function notes(){await turn(0,-.1);await go(0,-7);await go(2,3.1);await turn(-Math.PI/2,-.43);await use();}
 async function rita(){await turn(0,-.1);await go(0,-7);await go(2,0);await go(0,-1.6);await go(2,-1.5);await turn(0,0);await use();assert.match((await state()).dialog,/RITA/);await pick('End conversation');await go(2,0);await go(0,-5.5);}
 async function interview(){
  await turn(0,-.1);if((await state()).position[2]>6){await go(0,3.05);await go(2,0);}else if((await state()).position[0]<0){await go(0,-5.3);await go(2,0);}
  await go(0,3.05);await go(2,5.2);await go(0,11.5);await turn(Math.PI,0);await use();
  await go(2,7.7);await turn(Math.PI/2,0);await use();assert.match((await state()).dialog,/INTERVIEW/);
 }
 const privateRoute=process.argv.includes('--private-story');
 await c.storageState({path:path.join(out,"story-entry-checkpoint.json")});
 let current=await state();
 if(current.dialog==='HOMICIDAL TENDENCIES')await choose(0);
 if(!process.argv.includes('--decision-checkpoint')){
  if(!process.argv.includes('--preparation-checkpoint')){
  assert.equal((await state()).stage,5);assert((await state()).wetland.completed);
  await npc('batista');await pick('Read the sealed callback');await read();assert((await state()).story.evidence.includes('callback'));
  // The account can be collected before either the lab copy or home message.
  // Batista's current conversation position can be beside the round case
  // table. Cross the office only along the shared clear aisle.
  await turn(0,0);await go(2,.75);await go(0,4.5);await go(2,-.4);await use();assert.match((await state()).dialog,/QUINN/);await pick('Ask Quinn to explain the missing signature');await read();
  await turn(0,-.1);await go(2,.75);await go(0,-5.3);await go(2,0);await go(0,-10);await go(2,-.5);await turn(Math.PI/2,-.28);await use();await pick('Read the retained duplicate review');await read();await go(0,-5.3);await go(2,0);
  await home();await turn(0,-.1);await go(0,-4.8);await go(2,4.9);await turn(0,-.32);await use();await pick('Listen to Cruz\'s message');await read();
  await p.keyboard.press('j');await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='THE SECOND SIGNATURE / NOTEBOOK');
  assert((await state()).body.includes('Compare signature, timings and accounts / READY (4 of 4 records)'));
  await pick('Compare signature, timings and accounts');assert((await state()).story.compared);
  assert((await state()).body.includes('Compare signature, timings and accounts / RECORDED (4 of 4 records)'));await shot('story-notebook');await pick('Close notebook');
  await c.storageState({path:path.join(out,'evidence-checkpoint.json')});
  await notes();await pick('Assessment: concealment proves he fits the Code');assert((await state()).story.misjudged);await pick('Reconsider the evidence');await pick('Assessment: this warrants an interview, not a verdict');
  await c.storageState({path:path.join(out,'preparation-checkpoint.json')});
  }else{await notes();}
  await pick(privateRoute?'Prepare a private meeting with Quinn':'Prepare a witnessed interview with Lundy');await pick('Leave personal notes');
  // Immediate reload proves preparation and location survive, not just a late save.
  await p.reload();await wait();assert((await state()).story.reviewed);await choose(0);await location('apartment');
  await metro();await interview();await shot('story-interview');await pick('Place the duplicate and callback beside the envelope');if(privateRoute){await pick('Accuse Quinn of silencing her permanently');await pick('Withdraw the accusation and hear the message');assert((await state()).story.rash);}else await pick('Play Cruz\'s request for a witnessed interview');
  assert.equal((await state()).story.beat,2);
  await c.storageState({path:path.join(out,'decision-checkpoint.json')});
 }
 current=await state();assert.equal(current.story.beat,2);
 if(process.argv.includes('--decision-checkpoint')){
  // Reloaded checkpoints reopen at the safe Metro arrival, with the meeting staged.
  await interview();
 }
 await pick(privateRoute?'Keep the copy as private leverage':'Put the signed statement on the record');
 if(privateRoute)await pick('Keep the copy and accept the cost');
 const outcome=privateRoute?'leverage':'record';
 await p.reload();await wait();assert.equal((await state()).story.outcome,outcome);await choose(0);
 await npc('batista');assert.match((await state()).body,privateRoute?/damaging my trust/:/protected interview/);
 await pick('End conversation');
 if(process.argv.includes('--check-scrutiny')){await npc('doakes');await pick('Discuss Doakes\'s concerns');await pick('Explain the recorded case work');assert(!(await state()).social.question_pending);assert((await state()).social.questions_answered>0);await pick('End conversation');}
 if(!process.argv.includes('--ending-only')){await npc('debra');await pick('End conversation');await npc('doakes');assert.match((await state()).body,privateRoute?/keep asking/:/receipt has witnesses/);await pick('End conversation');}
 if(privateRoute){assert((await state()).social.scrutiny>=2);await npc('batista');await pick('Hand over the retained copy and acknowledge the omission');await pick('End conversation');assert((await state()).story.repaired);}
 await home();await rita();await notes();
 assert.match((await state()).dialog,/EPILOGUE/);assert((await state()).story.ended);await shot('story-ending');await pick('Close the notebook for tonight');
 await p.reload();await wait();const final=await state();assert.equal(final.story.outcome,outcome);assert(final.story.ended);assert.equal(final.story.repaired,privateRoute);assert.equal(final.stage,5);assert(final.wetland.completed);
 if(process.argv.includes('--resume-private-ending')){
  assert.equal(final.story.approach,'private');assert(final.story.rash&&final.story.repaired&&final.story.ended&&final.story.outcome==='leverage');
  assert(final.story.reactions.includes('batista')&&final.story.reactions.includes('rita'));
  await c.storageState({path:path.join(out,'private-ending-checkpoint.json')});
 }
 // Chapter three is not the final game once The Last Ledger exists. Record
 // its genuine completed checkpoint, and revisit rather than starting the
 // next chapter inadvertently through a changed title primary action.
 if(process.argv.includes('--full-campaign'))await c.storageState({path:path.join(out,'chapter-three-completed-checkpoint.json')});
 if((await state()).choices.includes('Revisit prior investigation'))await pick('Revisit prior investigation');
 else await choose(0);
 await location('apartment');
 if(process.argv.includes('--profile-story')){
  await p.waitForTimeout(3000);const timing=await p.evaluate(()=>new Promise(resolve=>{let previous=performance.now(),start=previous;const frames=[];function tick(t){frames.push(t-previous);previous=t;if(t-start<5000)requestAnimationFrame(tick);else{frames.shift();frames.sort((a,b)=>a-b);resolve({medianMs:frames[Math.floor(frames.length*.5)],p95Ms:frames[Math.floor(frames.length*.95)],frames:frames.length})}}requestAnimationFrame(tick)}));
  await require('node:fs/promises').writeFile(path.join(out,'performance.json'),JSON.stringify({timing,state:await state(),browser:c.browser().version(),viewport:p.viewportSize()},null,2));
 }
 await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 console.log('STORY INPUT PASS',outcome);
};
