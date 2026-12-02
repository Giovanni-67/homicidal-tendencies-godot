const {chromium}=require(process.env.PLAYWRIGHT_MODULE_PATH||'playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs/promises');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
(async()=>{
 const output=path.resolve(process.env.TEST_OUTPUT||'../../work/m8-character-gallery-check');await fs.mkdir(output,{recursive:true});
 const browser=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
 const context=await browser.newContext({viewport:{width:1440,height:1000}}),page=await context.newPage();
 const errors=[];page.on('pageerror',e=>errors.push(e.message));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
 try{
  await page.goto(pathToFileURL(path.resolve(process.env.TEST_VOICE_GALLERY||'voice-audition/character-review-v1/index.html')).href);
  const configuration=await page.locator('#review-data').textContent().then(JSON.parse);
  const initialApproved=configuration.characters.filter(c=>c.initialReview?.decision==='approved').length;
  const revisedIds=configuration.characters.filter(c=>c.initialReview?.decision!=='approved').map(c=>c.id);
  assert.equal(await page.locator('article').count(),10);assert.equal(await page.locator('audio').count(),30);
  assert((await page.locator('#progress').innerText()).startsWith(initialApproved+' / 10 approved'));
  await page.screenshot({path:path.join(output,'desktop.png'),fullPage:false});
  const clips=page.locator('article:visible audio');
  const count=await clips.count();assert.equal(count,revisedIds.length*3);
  for(let i=0;i<count;i++){
   const audio=clips.nth(i);const sample=await audio.getAttribute('data-sample');await audio.scrollIntoViewIfNeeded();await audio.focus();await page.keyboard.press('Space');
   await page.waitForFunction(sample=>{const a=document.querySelector('audio[data-sample="'+sample+'"]');return !a.paused&&a.currentTime>.12&&a.readyState>=2},sample,{timeout:12000});
   assert.equal(await page.locator('audio').evaluateAll(nodes=>nodes.filter(a=>!a.paused).length),1,'Unrelated auditions never overlap');
   assert((await audio.locator('xpath=ancestor::article').locator('.caption').innerText()).length>15,'Playing clip has its subtitle');
  }
  await clips.last().focus();await page.keyboard.press('Space');
  const revisionId=initialApproved?'batista':'debra';
  const dexter=page.locator('#character-dexter'),debra=page.locator('#character-'+revisionId);
  await dexter.getByRole('button',{name:configuration.characters.find(c=>c.id==='dexter').approvalLabel||'Approve voice',exact:true}).focus();await page.keyboard.press('Enter');
  await debra.getByRole('button',{name:'Needs changes',exact:true}).click();
  const note='<script>window.previewInjected=true</script> More urgency, please.';
  await debra.getByLabel('What should change?').fill(note);
  await page.reload();assert((await page.locator('#progress').innerText()).startsWith((initialApproved+1)+' / 10 approved'));
  await page.getByLabel('Show',{exact:true}).selectOption('all');
  assert.equal(await page.locator('#note-'+revisionId).inputValue(),note);assert.equal(await page.evaluate(()=>window.previewInjected),undefined);
  assert.equal(await page.locator('#character-dexter').getAttribute('data-decision'),'approved');
  await page.getByLabel('Show',{exact:true}).selectOption('revise');assert.equal(await page.locator('article:visible').count(),1);
  const downloadWait=page.waitForEvent('download');await page.getByRole('button',{name:'Download review choices'}).click();const download=await downloadWait;
  const file=path.join(output,'review-test-export.json');await download.saveAs(file);const exported=JSON.parse(await fs.readFile(file,'utf8'));
  assert.equal(exported.choices.length,10);assert.equal(exported.choices.find(x=>x.character==='dexter').decision,'approved');assert.equal(exported.choices.find(x=>x.character===revisionId).note,note);
  await page.getByLabel('Show',{exact:true}).selectOption('all');
  for(const id of ['dexter',revisionId])await page.locator('#character-'+id).getByRole('button',{name:'Clear choice'}).click();
  await page.setViewportSize({width:390,height:844});
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'Mobile layout fits width');
  await page.locator('h1').scrollIntoViewIfNeeded();await page.screenshot({path:path.join(output,'mobile.png'),fullPage:false});
  assert.equal(await page.locator('.transcript').count(),30);assert.deepEqual(errors,[]);
  await fs.writeFile(path.join(output,'result.json'),JSON.stringify({passed:true,physicalInput:true,clipsPlayed:count,priorApprovalsPreserved:initialApproved,exclusivePlayback:true,persistentIndividualDecisions:true,exportVerified:true,mobileWidth:390,errors},null,2));
  console.log('PASS: '+count+' revised audio controls; '+initialApproved+' prior approvals; captions, keyboard, reload, export and mobile layout');
 }finally{await context.close();await browser.close()}
})().catch(error=>{console.error(error);process.exitCode=1});
