const assert=require('node:assert/strict');
const fs=require('node:fs/promises');
const path=require('node:path');
exports.installProbe=async p=>p.addInitScript(()=>{
 const connect=AudioNode.prototype.connect;
 AudioNode.prototype.connect=function(destination,...args){
  const result=connect.call(this,destination,...args);
  if(destination===this.context.destination){
   // Godot connects a sample bus and a separate streaming worklet. Monitor
   // every destination feed in parallel without changing the audible graph.
   if(!window.__audioProbe||window.__audioProbe.context!==this.context){
    const analyser=this.context.createAnalyser(),silent=this.context.createGain();
    silent.gain.value=0;connect.call(analyser,silent);connect.call(silent,destination);
    window.__audioProbe={context:this.context,analyser,feeds:[]};
   }
   connect.call(this,window.__audioProbe.analyser);
   window.__audioProbe.feeds.push(this.constructor.name);
  }
  return result;
 };
});
exports.run=async({p,c,state,choose,pick,go,turn,shot,out,profile})=>{
 const before=await state(),measurements=[];
 const waitAudio=predicate=>p.waitForFunction(predicate,null,{timeout:9000});
 assert.equal(before.audio.lines,148,'Full library present in browser export');
 const energy=async()=>p.evaluate(async()=>{
  const probe=window.__audioProbe;if(!probe)return {missing:true};
  let peak=0;const values=new Float32Array(probe.analyser.fftSize);
  for(let i=0;i<15;i++){probe.analyser.getFloatTimeDomainData(values);peak=Math.max(peak,Math.sqrt(values.reduce((sum,x)=>sum+x*x,0)/values.length));await new Promise(r=>setTimeout(r,40));}
  return {state:probe.context.state,rms:peak,feeds:probe.feeds};
 });
 await p.waitForTimeout(1200);measurements.push({label:'metro ambience',...await energy()});
 console.log('Room mix',measurements[0]);assert.equal(measurements[0].state,'running');assert(measurements[0].rms>0,'Actual nonzero browser audio output');
 await p.keyboard.press('Escape');await pick('Settings');await pick('Audio: master / dialogue / music / environment / effects');
 await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.controls.length===5);
 await shot('audio-settings');
 async function level(index,value){
  const control=(await state()).audio.controls[index];assert(control);
  const [x,y,w,h]=control.rect;await p.mouse.click(x+8+(w-16)*value/100,y+h/2);turn.pointerAt(x+8+(w-16)*value/100,y+h/2);
  await p.keyboard.press('Home');for(let i=0;i<value/5;i++)await p.keyboard.press('ArrowRight');await p.waitForTimeout(180);
 }
 await level(0,0);measurements.push({label:'master mute',...await energy()});assert(measurements.at(-1).rms<.00001,'Master mute silences real output');
 for(const [i,value] of [[0,80],[1,75],[2,25],[3,50],[4,60]])await level(i,value);
 const levels=(await state()).audio.levels;console.log('Mix levels',levels);
 assert.deepEqual(levels,[.8,.75,.25,.5,.6],'Physical keys set all five levels');
 await p.reload();await p.waitForFunction(()=>document.querySelector('canvas')?.getAttribute('data-game-state'),null,{timeout:60000});
 assert.deepEqual((await state()).audio.levels,levels,'All five levels persist in the browser');await choose(0);
 await p.keyboard.press('h');
 await waitAudio(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.speaker==='harry');
 await p.waitForTimeout(500);
 const hint=await state();
 assert(hint.harry.visible && hint.audio.voice && hint.audio.caption.startsWith('Harry: '),'Physical Harry, caption and voice agree');
 measurements.push({label:'spoken guidance',...await energy()});
 assert(measurements.at(-1).rms>measurements[0].rms*1.6,'Speech is audible above room tone');
 await shot('harry-guidance');console.log('Guidance output',measurements.at(-1));
 await p.keyboard.press('Space');
 await waitAudio(()=>!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.voice);
 const skipped=await state();
 assert.equal(skipped.body,hint.body,'Skipping does not dismiss the written hint');
 assert.equal(skipped.audio.caption,'');
 assert.equal(skipped.dialog,hint.dialog);
 await pick('Thanks, Dad');await p.keyboard.press('v');await p.keyboard.press('c');await p.waitForTimeout(400);assert((await state()).crouched);await shot('crouch-presentation');
 await p.keyboard.press('c');await p.keyboard.press('v');
 await turn(0,-.1);await go(0,-5.3);await go(2,0);await go(0,-2.4);
 await turn(-Math.PI/2,-.1);
 await profile('m8-metro-audio');
 // Visit the existing apartment through normal exit controls.
 await turn(0,-.1);await go(0,3.05);
 const here=await state();
 await turn(Math.atan2(here.position[0]-4.5,here.position[2]+1.5),-.12);
 await p.keyboard.press('e');
 await waitAudio(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.speaker==='quinn');
 assert.match((await state()).audio.caption,/^Quinn:/);
 await shot('quinn-conversation');await pick('End conversation');
 assert.equal((await state()).audio.voice,false,'Closing a conversation cancels it');
 await turn(0,-.1);await go(2,9.5);await go(0,3.6);await turn(Math.PI,-.1);await p.keyboard.press('e');await p.waitForTimeout(200);
 const choices=(await state()).choices;
 if(choices.includes('Go home'))await pick('Go home');
 assert.equal((await state()).location,'apartment');await p.waitForTimeout(1000);assert.equal((await state()).audio.room,'apartment');
 measurements.push({label:'apartment ambience',...await energy()});await shot('apartment-audio');
 assert.equal((await state()).audio.players,12,'Room change preserves bounded player count');
 assert.equal((await state()).stage,before.stage);assert.deepEqual((await state()).story,before.story);assert.deepEqual((await state()).forensics,before.forensics);
 await p.keyboard.press('Escape');await p.waitForFunction(()=>!document.pointerLockElement);
 await fs.writeFile(path.join(out,'audio-results.json'),JSON.stringify({physicalInput:true,measurements,levels,final:await state()},null,2));
 console.log('AUDIO OUTPUT, FIVE-CHANNEL PERSISTENCE, HARRY, CROUCH AND ROOM AUDIO PASS');
};

// Targeted test: the imported dialogue itself must play as one WebAudio
// sample, not intermittent stream-worklet chunks. Tap the sample source
// without changing the audible destination graph.
exports.installContinuityProbe=async p=>p.addInitScript(()=>{
 const start=AudioBufferSourceNode.prototype.start,connect=AudioNode.prototype.connect;
 window.__dialogueSamples=[];
 AudioBufferSourceNode.prototype.start=function(...args){
  if(this.buffer){
   const analyser=this.context.createAnalyser(),silent=this.context.createGain();
   analyser.fftSize=2048;silent.gain.value=0;
   connect.call(this,analyser);connect.call(analyser,silent);connect.call(silent,this.context.destination);
   const record={duration:this.buffer.duration,started:this.context.currentTime,ended:null,analyser,context:this.context};
   this.addEventListener('ended',()=>{record.ended=this.context.currentTime},{once:true});
   window.__dialogueSamples.push(record);
  }
  return start.apply(this,args);
 };
});
exports.runContinuity=async({p,state,npc,pick,out})=>{
 const waitVoice=()=>p.waitForFunction(()=>{const raw=document.querySelector('canvas')?.getAttribute('data-game-state');return raw&&JSON.parse(raw).audio.voice;},null,{timeout:12000});
 const collect=async label=>{
  await waitVoice();
  const initial=(await state()).audio;
  assert.equal(initial.voice_playback,'sample');assert.equal(initial.chatter_playback,'sample');
  assert(initial.voice_length>1.0,'Existing recorded dialogue duration');
  const result=await p.evaluate(async expected=>{
   const until=performance.now()+3000;
   let source;
   while(!source && performance.now()<until){
    source=window.__dialogueSamples.slice().reverse().find(x=>Math.abs(x.duration-expected)<.25&&x.ended==null);
    if(!source)await new Promise(r=>setTimeout(r,40));
   }
   if(!source)return {missing:true,starts:window.__dialogueSamples.map(x=>({duration:x.duration,ended:x.ended}))};
   const values=new Float32Array(source.analyser.fftSize),samples=[];
   let position=0,previousCaption='',captionChanges=0;
   const finishBy=performance.now()+Math.ceil(expected*1000)+3000;
   while(source.ended==null && performance.now()<finishBy){
    source.analyser.getFloatTimeDomainData(values);
    const audio=JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio;
    if(audio.caption!==previousCaption){captionChanges++;previousCaption=audio.caption}
    position=Math.max(position,audio.voice_position);
    samples.push({elapsed:source.context.currentTime-source.started,rms:Math.sqrt(values.reduce((sum,x)=>sum+x*x,0)/values.length)});
    await new Promise(r=>setTimeout(r,35));
   }
   return {duration:source.duration,played:source.ended==null?null:source.ended-source.started,samples,position,captionChanges};
  },initial.voice_length);
  assert(!result.missing,JSON.stringify(result));
  assert(result.played!=null&&result.played>=result.duration-.2,'Sample played its full recorded duration');
  assert(result.position>Math.min(1.0,result.duration*.4),'Playback position advances for captions');
  const audible=result.samples.filter(x=>x.rms>.001);
  assert(audible.length>8,'Actual dialogue signal observed across repeated windows');
  assert(audible.at(-1).elapsed-audible[0].elapsed>Math.min(1,result.duration*.4),'Speech not confined to one short burst');
  await p.waitForFunction(()=>!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.voice,null,{timeout:12000});
  console.log('DIALOGUE CONTINUITY',label,JSON.stringify({duration:result.duration,played:result.played,position:result.position,captionChanges:result.captionChanges,audible:audible.length,windows:result.samples.length}));
  return {label,initial,...result};
 };
 await p.keyboard.press('h');
 const hint=await collect('Harry');
 const completedHint=await state();
 assert.equal(completedHint.audio.caption,'','Completed sample clears captions');
 // A second skip press after natural playback has finished must not activate
 // the focused dialogue action. Enter still selects it normally.
 for(let i=0;i<2;i++){
  await p.keyboard.press('Space');
  await p.waitForTimeout(180);
  const after=await state();
  assert.equal(after.dialog,completedHint.dialog,'Space after completed speech must not choose an action');
  assert.deepEqual(after.choices,completedHint.choices);
 }
 const replayLabel='Replay recorded dialogue';
 const savedRecords=()=>p.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.startsWith('homicidal-tendencies-godot.')).map(k=>[k,localStorage.getItem(k)])));
 const assertSamePanel=async before=>{
  const after=await state();
  assert.equal(after.dialog,before.dialog);assert.equal(after.body,before.body);
  assert.deepEqual(after.choices,before.choices);
  for(const key of ['stage','evidence','comparisons','trust','social','relationships','story','wetland','forensics'])assert.deepEqual(after[key],before[key],`Replay changes ${key}`);
 };
 const leaveReplay=async label=>{
  const choices=(await state()).choices;
  const replayIndex=choices.indexOf(replayLabel),target=choices.indexOf(label);
  assert(replayIndex>=0&&target>=0&&replayIndex>target);
  // Replay intentionally retains its actual keyboard focus, unlike a modal redraw.
  for(let i=replayIndex;i>target;i--)await p.keyboard.press('Shift+Tab');
  await p.keyboard.press('Enter');
  await p.waitForFunction(()=>!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog);
 };
 const stopReplay=async before=>{
  await p.keyboard.press('Space');
  await p.waitForFunction(()=>!JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).audio.voice);
  assert.equal((await state()).audio.caption,'');await assertSamePanel(before);
 };
 assert(completedHint.choices.includes(replayLabel),'Completed recorded guidance offers replay');
 const hintSave=await savedRecords();
 await pick(replayLabel);
 const hintReplay=await collect('Harry replay');
 assert.equal(hintReplay.initial.speaker,hint.initial.speaker);
 assert.equal(hintReplay.initial.caption,hint.initial.caption);
 await assertSamePanel(completedHint);
 // The replay button keeps focus. Restart by Enter, skip with Space, then
 // replay once more after skip. It must never choose an adjacent action.
 await p.keyboard.press('Enter');await waitVoice();await stopReplay(completedHint);
 await p.keyboard.press('Enter');await waitVoice();await stopReplay(completedHint);
 assert.deepEqual(await savedRecords(),hintSave,'Replay must not write any progress record');
 await leaveReplay('Thanks, Dad');
 await npc('batista');
 const coworker=await collect('Batista');
 assert.equal(coworker.initial.speaker,'batista');
 const completedCoworker=await state();
 await p.keyboard.press('Space');await p.waitForTimeout(180);
 assert.equal((await state()).dialog,completedCoworker.dialog,'Finished NPC dialogue keeps its action selection on Space');
 assert(completedCoworker.choices.includes(replayLabel),'Completed NPC dialogue offers replay');
 const coworkerSave=await savedRecords();
 await pick(replayLabel);await waitVoice();
 const replayedCoworker=await state();
 assert.equal(replayedCoworker.audio.speaker,coworker.initial.speaker);
 assert.equal(replayedCoworker.audio.caption,coworker.initial.caption);
 await stopReplay(completedCoworker);
 assert.deepEqual(await savedRecords(),coworkerSave,'Replaying a coworker cannot change durable investigation data');
 await leaveReplay('End conversation');
 await p.keyboard.press('Escape');
 try{await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='PAUSED',null,{timeout:2000});}
 catch{await p.keyboard.press('Escape');await p.waitForFunction(()=>JSON.parse(document.querySelector('canvas').getAttribute('data-game-state')).dialog==='PAUSED');}
 assert(!(await state()).choices.includes(replayLabel),'Unvoiced Pause must not offer replay');
 await fs.writeFile(path.join(out,'dialogue-continuity.json'),JSON.stringify({hint,coworker,hintReplay,replayAfterSkip:true,coworkerReplay:true,unvoicedPanelExcluded:true},null,2));
};
