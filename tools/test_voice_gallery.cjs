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
  await page.goto(pathToFileURL(path.resolve('voice-audition/character-review-v1/index.html')).href);
  assert.equal(await page.locator('article').count(),10);assert.equal(await page.locator('audio').count(),30);
  assert.match(await page.locator('#progress').innerText(),/^0 \/ 10 approved/);
  await page.screenshot({path:path.join(output,'desktop.png'),fullPage:false});
  const clips=page.locator('audio');
  for(let i=0;i<30;i++){
   const audio=clips.nth(i);await audio.scrollIntoViewIfNeeded();await audio.focus();await page.keyboard.press('Space');
   await page.waitForFunction(index=>{const a=document.querySelectorAll('audio')[index];return !a.paused&&a.currentTime>.12&&a.readyState>=2},i,{timeout:12000});
   assert.equal(await page.locator('audio').evaluateAll(nodes=>nodes.filter(a=>!a.paused).length),1,'Unrelated auditions never overlap');
   assert((await audio.locator('xpath=ancestor::article').locator('.caption').innerText()).length>15,'Playing clip has its subtitle');
  }
  await clips.last().focus();await page.keyboard.press('Space');
  const dexter=page.locator('#character-dexter'),debra=page.locator('#character-debra');
  await dexter.getByRole('button',{name:'Approve voice',exact:true}).focus();await page.keyboard.press('Enter');
  await debra.getByRole('button',{name:'Needs changes',exact:true}).click();
  const note='<script>window.previewInjected=true</script> More urgency, please.';
  await debra.getByLabel('What should change?').fill(note);
  await page.reload();assert.match(await page.locator('#progress').innerText(),/^1 \/ 10 approved/);
  assert.equal(await page.locator('#note-debra').inputValue(),note);assert.equal(await page.evaluate(()=>window.previewInjected),undefined);
  assert.equal(await page.locator('#character-dexter').getAttribute('data-decision'),'approved');
  await page.getByLabel('Show',{exact:true}).selectOption('revise');assert.equal(await page.locator('article:visible').count(),1);
  const downloadWait=page.waitForEvent('download');await page.getByRole('button',{name:'Download review choices'}).click();const download=await downloadWait;
  const file=path.join(output,'review-test-export.json');await download.saveAs(file);const exported=JSON.parse(await fs.readFile(file,'utf8'));
  assert.equal(exported.choices.length,10);assert.equal(exported.choices.find(x=>x.character==='dexter').decision,'approved');assert.equal(exported.choices.find(x=>x.character==='debra').note,note);
  await page.getByLabel('Show',{exact:true}).selectOption('all');
  for(const id of ['dexter','debra'])await page.locator('#character-'+id).getByRole('button',{name:'Clear choice'}).click();
  await page.setViewportSize({width:390,height:844});
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'Mobile layout fits width');
  await page.locator('h1').scrollIntoViewIfNeeded();await page.screenshot({path:path.join(output,'mobile.png'),fullPage:false});
  assert.equal(await page.locator('.transcript').count(),30);assert.deepEqual(errors,[]);
  await fs.writeFile(path.join(output,'result.json'),JSON.stringify({passed:true,physicalInput:true,clipsPlayed:30,exclusivePlayback:true,persistentIndividualDecisions:true,exportVerified:true,mobileWidth:390,errors},null,2));
  console.log('PASS: 30 native audio controls, captions, exclusive playback, keyboard decisions, reload, safe notes, export and mobile layout');
 }finally{await context.close();await browser.close()}
})().catch(error=>{console.error(error);process.exitCode=1});
