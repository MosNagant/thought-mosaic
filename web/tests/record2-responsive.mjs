// Browser regression: essential actions fit, photo review is deliberate, and the keyboard cannot bury editor controls.
import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
const {chromium}=await import(process.env.PLAYWRIGHT_MODULE||'playwright');
const browser=await chromium.launch({channel:'chrome',headless:true});
const context=await browser.newContext(),page=await context.newPage(),errors=[];
const output=process.env.MOSAIC_SCREENSHOTS;
if(output)await mkdir(output,{recursive:true});
page.on('pageerror',e=>errors.push(e.message));page.on('response',r=>{if(r.status()>=400)errors.push(`${r.status()} ${r.url()}`);});
const button=name=>page.getByRole('button',{name,exact:true});
const ready=async()=>{await page.evaluate(()=>document.fonts.ready);await page.locator('img').evaluateAll(images=>Promise.all(images.map(i=>i.decode().catch(()=>{}))));await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))));};
const shot=async name=>{await ready();await page.locator('#toast.visible').waitFor({state:'hidden'});if(output)await page.screenshot({path:`${output}/${name}.png`});};
const archive=()=>page.evaluate(async()=>{const m=await import('./model.js');const a=await m.readArchive();return{notes:a.notes.map(n=>({id:n.id,title:n.titleText,tags:n.tags})),drafts:a.drafts};});
const measurements=[];
try{
 await page.goto(process.env.MOSAIC_URL||'http://127.0.0.1:4198/');await button('Add record').waitFor();
 for(const [width,height] of [[402,874],[360,780],[360,640],[768,1024],[1280,800]]){
  await page.setViewportSize({width,height});await ready();
  const layout=await page.evaluate(()=>{
   const rect=e=>{const r=e.getBoundingClientRect();return {top:r.top,bottom:r.bottom,left:r.left,right:r.right,width:r.width,height:r.height};};
   return{viewport:[innerWidth,innerHeight],document:[document.documentElement.scrollWidth,document.documentElement.scrollHeight],nav:rect(document.querySelector('.workspace-tabs')),controls:[...document.querySelectorAll('.category-bubble,.home-tag-actions button,.home-settings,.drafts-trigger,.home-identity')].map(e=>({name:e.getAttribute('aria-label')||e.textContent,...rect(e)})),quote:rect(document.querySelector('.home-memory>span')),panel:rect(document.querySelector('.home-category-panel')),categories:[...document.querySelectorAll('.pixel-category')].map(e=>({count:rect(e.querySelector('.category-copy>span')),arrow:rect(e.querySelector('.category-arrow'))}))};
  });
  assert.ok(layout.document[0]<=width&&layout.document[1]<=height+1,JSON.stringify(layout));
  for(const r of layout.controls){assert.ok(r.top>=0&&r.bottom<=layout.nav.top+1&&r.left>=0&&r.right<=width,`Unreachable ${r.name} at ${width}x${height}`);assert.ok(r.width>=44&&r.height>=44,`Small target ${r.name}`);}
  assert.ok(layout.quote.bottom<=layout.panel.top-4,'Quote must clear the white panel');
  for(const {count,arrow} of layout.categories)assert.ok(count.bottom<=arrow.top+1||count.left>=arrow.right||count.right<=arrow.left,`Record count must not overlap category arrow: ${JSON.stringify({width,height,count,arrow})}`);
  measurements.push(layout);await shot(`home-${width}-${height}`);
 }
 await page.setViewportSize({width:360,height:640});const before=await archive();
 await button('Add record').click();await page.getByLabel('Record title',{exact:true}).fill('Photo review retains my work');await page.getByLabel('Record text',{exact:true}).fill('A real attachment, reviewed before saving.');
 await page.locator('#image-picker').setInputFiles({name:'reference.png',mimeType:'image/png',buffer:Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aD1sAAAAASUVORK5CYII=','base64')});
 await page.locator('.attachment').waitFor();await page.locator('#save-note').click();await button('Confirm and save').waitFor();assert.equal((await archive()).notes.length,before.notes.length);await shot('image-review');
 await button('Back to editing').click();assert.equal(await page.getByLabel('Record title',{exact:true}).inputValue(),'Photo review retains my work');assert.equal(await page.locator('.attachment').count(),1);
 await page.locator('#save-note').click();await button('Tags').click();await page.locator('[data-tag-option="Poster"]').click();await button('Done').click();await button('Poster').click();assert.equal(await button('Poster').getAttribute('aria-pressed'),'false');await button('Poster').click();await button('+ New tag').click();await page.getByLabel('New tag name',{exact:true}).fill('Reviewed image');await button('Create tag').click();await button('Reviewed image').waitFor();
 const extraTags=Array.from({length:8},(_,i)=>`Long review tag number ${i+1}`);
 for(const tag of extraTags){await button('+ New tag').click();await page.getByLabel('New tag name',{exact:true}).fill(tag);await button('Create tag').click();}
 await page.locator('.review-tags').evaluate(e=>e.scrollTop=e.scrollHeight);const crowded=await page.locator('.review-tags').evaluate(e=>({newTag:e.querySelector('.review-new-tag').getBoundingClientRect().toJSON(),height:e.clientHeight,scroll:e.scrollHeight,save:document.querySelector('#save-note').getBoundingClientRect().toJSON(),card:document.querySelector('.review-card').getBoundingClientRect().height}));assert.ok(crowded.height<=320&&crowded.scroll>crowded.height&&crowded.card>=100&&crowded.newTag.height>=44&&crowded.newTag.bottom<=640&&crowded.save.top>=0&&crowded.save.bottom<640,`Many tags must scroll inside the panel while Save and preview remain visible: ${JSON.stringify(crowded)}`);await shot('image-review-ten-tags');assert.equal((await archive()).notes.length,before.notes.length);await button('Confirm and save').click();await button('Done').click();await button('Add record').waitFor();
 const saved=await archive();assert.equal(saved.notes.length,before.notes.length+1);assert.deepEqual(saved.notes.find(n=>n.title==='Photo review retains my work').tags,['Poster','Reviewed image',...extraTags]);
 const poster=page.locator('[data-action="home-tag"][data-tag="Poster"]');assert.equal(await poster.getAttribute('aria-label'),`Poster, ${saved.notes.filter(n=>n.tags.includes('Poster')).length} records`);await poster.click();await button('Open record: Photo review retains my work').click();await button('Edit record').click();await page.getByLabel('Record title',{exact:true}).fill('Edited photo returns correctly');await page.locator('#save-note').click();await button('Confirm and save').click();await page.locator('.record-detail').waitFor();await button('Back').click();await page.getByRole('navigation').getByRole('button',{name:'Record',exact:true}).click();
 await button('Add record').click();await page.getByLabel('Record text',{exact:true}).fill('Long entry\n'.repeat(60));await page.setViewportSize({width:360,height:370});await ready();
 const keyboard=await page.evaluate(()=>{const toolbar=document.querySelector('.main-editor-toolbar').getBoundingClientRect(),save=document.querySelector('#save-note').getBoundingClientRect(),body=document.querySelector('.editor-body');return{toolbar:{top:toolbar.top,bottom:toolbar.bottom},save:{top:save.top,bottom:save.bottom},bodyHeight:body.clientHeight,bodyScroll:body.scrollHeight,documentHeight:document.documentElement.scrollHeight};});
 assert.ok(keyboard.toolbar.top>=0&&keyboard.toolbar.bottom<=370);assert.ok(keyboard.save.top>=0&&keyboard.save.bottom<=370);assert.ok(keyboard.bodyScroll>keyboard.bodyHeight);assert.ok(keyboard.documentHeight<=370);await shot('editor-keyboard-sized');
 await button('Back').click();await button('Keep draft').click();await page.setViewportSize({width:360,height:640});await button('Drafts').click();await page.locator('.draft-row').waitFor();await shot('drafts');await page.locator('.draft-row').first().click();assert.equal(await page.getByLabel('Record text',{exact:true}).inputValue(),'Long entry\n'.repeat(60));
 assert.deepEqual(errors,[]);if(output)await writeFile(`${output}/verification.json`,JSON.stringify({measurements,keyboard,errors},null,2));console.log('PASS: five viewport fits, touch targets, quote clearance, category counts, explicit image review/back/save, source return, drafts and keyboard-sized editor');
}catch(e){if(output)await page.screenshot({path:`${output}/failure.png`});throw e;}finally{await context.close();await browser.close();}
